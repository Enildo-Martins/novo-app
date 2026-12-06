import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../nucleo/energia/controle_de_energia.dart';
import '../../nucleo/protocolo/envelope.dart';
import '../../nucleo/protocolo/modelos.dart';
import '../../nucleo/protocolo/validador_respostas.dart';
import '../conectividade.dart';
import 'config_conexao.dart';
import 'transporte_mqtt.dart';

class SemInternetException implements Exception {
  @override
  String toString() => 'Sem internet no celular.';
}

class DesconectadoException implements Exception {
  @override
  String toString() => 'Sem conexão com o broker.';
}

/// Espera antes da n-ésima tentativa de reconexão (0, 1, 2…): 2, 4, 8… até 30 s.
Duration esperaReconexaoPadrao(int tentativa) {
  final s = 2 * (1 << tentativa.clamp(0, 10));
  return Duration(seconds: s > 30 ? 30 : s);
}

/// O que a tela precisa do cliente do PC (permite trocar por um falso nos testes).
abstract interface class FontePc implements Listenable, CanalDeComandos {
  StatusPc? get ultimoStatus;
  bool get agenteOnline;
  bool get temInternet;
  Future<Resposta?> aguardarResposta(String id, Duration limite);
}

/// Cliente MQTT do app para um PC. Só deve ficar conectado com o app em
/// primeiro plano (ver [ConexaoPorPrimeiroPlano]).
class ClientePc extends ChangeNotifier implements FontePc {
  ClientePc({
    required this.config,
    required this._transporte,
    required this._conectividade,
    DateTime Function()? agora,
    Random? aleatorio,
    Duration Function(int tentativa)? esperaReconexao,
  })  : _agora = agora ?? DateTime.now,
        _esperaReconexao = esperaReconexao ?? esperaReconexaoPadrao,
        _rnd = aleatorio ?? Random.secure(),
        _validador = ValidadorRespostas(
          config.chave,
          topicoResp: '${config.prefixo}/resp',
          topicoStatus: '${config.prefixo}/status',
          agora: agora,
        ) {
    _subInternet = _conectividade.alteracoes.listen((tem) {
      if (tem && _desejaConectar && !_conectado) conectar();
    });
    _subQuedas = _transporte.desconexoes.listen((_) => _aoCair());
  }

  final ConfigConexao config;
  final TransporteMqtt _transporte;
  final Conectividade _conectividade;
  final DateTime Function() _agora;
  final Random _rnd;
  final Duration Function(int tentativa) _esperaReconexao;
  final ValidadorRespostas _validador;
  final Map<String, Completer<Resposta?>> _pendentes = {};
  StreamSubscription<MensagemMqtt>? _subMsgs;
  StreamSubscription<bool>? _subInternet;
  StreamSubscription<void>? _subQuedas;
  Timer? _timerReconexao;
  int _tentativas = 0;
  bool _desejaConectar = false;
  bool _conectado = false;
  bool _agenteOnline = false;
  bool _ocupado = false;
  bool _descartado = false;

  String get topicoOnline => '${config.prefixo}/online';
  String get topicoStatus => '${config.prefixo}/status';
  String get topicoCmd => '${config.prefixo}/cmd';
  String get topicoResp => '${config.prefixo}/resp';

  bool get conectado => _conectado;

  /// Dica do tópico `online`; falso quando desconectado.
  @override
  bool get agenteOnline => _agenteOnline;
  @override
  StatusPc? get ultimoStatus => _validador.ultimoStatus;
  @override
  bool get temInternet => _conectividade.temInternet;

  String _clientId() {
    const alfa = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final sufixo = List.generate(6, (_) => alfa[_rnd.nextInt(alfa.length)]).join();
    return 'celular-${config.pcId}-$sufixo';
  }

  Future<void> conectar() async {
    _desejaConectar = true;
    if (_conectado || _ocupado || !_conectividade.temInternet) return;
    _ocupado = true;
    try {
      await _subMsgs?.cancel();
      _subMsgs = _transporte.mensagens.listen(_aoReceber);
      await _transporte.conectar(ParametrosTransporte(
        host: config.host,
        porta: config.porta,
        usuario: config.usuario,
        senha: config.senha,
        clientId: _clientId(),
        tls: true,
        keepAlive: 30,
      ));
      if (!_desejaConectar) {
        await _transporte.desconectar();
        return;
      }
      _transporte.assinar(topicoOnline);
      _transporte.assinar(topicoStatus);
      _transporte.assinar(topicoResp);
      _conectado = true;
      _tentativas = 0;
    } catch (_) {
      _conectado = false;
    } finally {
      _ocupado = false;
      notifyListeners();
    }
  }

  /// A conexão caiu sem pedirmos (ex.: troca de Wi-Fi para 4G): marca como
  /// desconectado e, se ainda queremos ficar conectados, tenta de novo com
  /// espera crescente (inclusive durante o acompanhamento em segundo plano).
  void _aoCair() {
    if (!_conectado) return;
    _conectado = false;
    _agenteOnline = false;
    notifyListeners();
    if (_desejaConectar) _agendarReconexao();
  }

  void _agendarReconexao() {
    _timerReconexao?.cancel();
    _timerReconexao = Timer(_esperaReconexao(_tentativas), () async {
      _timerReconexao = null;
      if (!_desejaConectar || _conectado) return;
      _tentativas++;
      await conectar();
      if (_desejaConectar && !_conectado && _timerReconexao == null) _agendarReconexao();
    });
  }

  Future<void> desconectar() async {
    _desejaConectar = false;
    _timerReconexao?.cancel();
    _timerReconexao = null;
    _tentativas = 0;
    await _subMsgs?.cancel();
    _subMsgs = null;
    try {
      await _transporte.desconectar();
    } catch (_) {}
    _conectado = false;
    _agenteOnline = false;
    for (final c in _pendentes.values) {
      if (!c.isCompleted) c.complete(null);
    }
    _pendentes.clear();
    notifyListeners();
  }

  Future<void> _aoReceber(MensagemMqtt m) async {
    if (m.topico == topicoOnline) {
      final on = m.texto.trim() == 'on';
      if (on != _agenteOnline) {
        _agenteOnline = on;
        notifyListeners();
      }
    } else if (m.topico == topicoStatus) {
      final antes = ultimoStatus;
      final s = await _validador.validarStatus(m.texto);
      if (s != null && s != antes) notifyListeners();
    } else if (m.topico == topicoResp) {
      final r = await _validador.validarResposta(m.texto);
      if (r == null) return;
      final c = _pendentes[r.ref];
      if (c != null && !c.isCompleted) c.complete(r);
    }
  }

  String _novoId() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((e) => e.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  Future<String> enviar(Acao acao) async {
    if (!_conectividade.temInternet) throw SemInternetException();
    if (!_conectado) throw DesconectadoException();
    final cmd = Comando(id: _novoId(), ts: _agora().millisecondsSinceEpoch, acao: acao);
    final envelope = await selar(config.chave, topicoCmd, cmd.toJsonTexto());
    _validador.registrarEnvio(cmd.id);
    _pendentes[cmd.id] = Completer<Resposta?>();
    try {
      await _transporte.publicar(topicoCmd, envelope, qos: 1);
    } catch (_) {
      _pendentes.remove(cmd.id);
      rethrow;
    }
    return cmd.id;
  }

  /// Espera a resposta ao comando [id]; devolve null se expirar.
  @override
  Future<Resposta?> aguardarResposta(String id, Duration limite) async {
    final c = _pendentes[id];
    if (c == null) return null;
    try {
      return await c.future.timeout(limite, onTimeout: () => null);
    } finally {
      _pendentes.remove(id);
    }
  }

  @override
  void notifyListeners() {
    // desconectar()/conectar() ainda podem terminar depois do dispose.
    if (!_descartado) super.notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    _subInternet?.cancel();
    _subQuedas?.cancel();
    _timerReconexao?.cancel();
    _subMsgs?.cancel();
    super.dispose();
  }
}
