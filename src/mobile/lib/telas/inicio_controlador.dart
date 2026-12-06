import 'dart:async';

import 'package:flutter/widgets.dart';

import '../nucleo/configuracao/configuracao.dart';
import '../nucleo/energia/controle_de_energia.dart';
import '../nucleo/estado/estado_pc.dart';
import '../nucleo/modos/orquestrador_de_modo.dart';
import '../nucleo/protocolo/modelos.dart';
import '../nucleo/tomada/leitura_tomada.dart';
import '../servicos/conectividade.dart';
import '../servicos/mqtt/cliente_pc.dart';
import '../servicos/segundo_plano.dart';

/// Intervalo de leitura da tomada (só em primeiro plano).
const Duration intervaloLeituraTomada = Duration(seconds: 10);

/// Mensagem curta para o SnackBar depois de uma ação.
class MensagemAcao {
  const MensagemAcao(this.texto, {this.erro = false});
  final String texto;
  final bool erro;
}

/// O que a tela Início enxerga (permite um controlador falso nos testes).
abstract interface class InicioVisao implements Listenable {
  ResultadoEstado get estado;
  double? get consumoW;
  DateTime? get atualizadoEm;
  StatusPc? get status;
  DateTime? get ligarPedidoEm;
  DateTime get agora;

  /// Etapa atual do modo em andamento; null quando não há modo rodando.
  EtapaModo? get etapaModo;

  /// Alguma ação em andamento: desabilita os botões.
  bool get ocupado;

  Future<MensagemAcao> ligar();
  Future<MensagemAcao> desligar({required bool confirmado});
  Future<MensagemAcao> reiniciar({required bool confirmado});
  Future<MensagemAcao> forcarReinicio({required bool confirmado});
  Future<MensagemAcao> modoJogo();
  Future<MensagemAcao> modoTrabalho();
}

class InicioControlador extends ChangeNotifier implements InicioVisao {
  InicioControlador({
    required this.cliente,
    required this.tomada,
    required this.conectividade,
    required this.controle,
    required this.relogio,
    required this.limiteDesligadoW,
    this.tempos = const Tempos(),
    this.acompanhamento,
  }) {
    _agora = relogio.agora();
    _orquestrador = OrquestradorDeModo(
      controle: controle,
      canal: cliente,
      relogio: relogio,
      estadoAtual: () => _estado,
      aguardarResposta: cliente.aguardarResposta,
      respostaLigar: tempos.respostaLigar,
    );
    _estado = _calcular();
    cliente.addListener(_aoMudarCliente);
    _subInternet = conectividade.alteracoes.listen((_) => _recalcular());
  }

  final FontePc cliente;
  final FonteDeTomada tomada;
  final Conectividade conectividade;
  final ControleDeEnergia controle;
  final Relogio relogio;
  final double limiteDesligadoW;
  final Tempos tempos;

  /// Acompanhamento em segundo plano (T21); null nos testes que não o usam.
  final SegundoPlano? acompanhamento;

  late final OrquestradorDeModo _orquestrador;
  StreamSubscription<bool>? _subInternet;
  AppLifecycleListener? _ciclo;
  Timer? _timerTomada;
  Timer? _timerRelogio;
  Timer? _timerR3; // R3 em segundo plano (os timers de primeiro plano estão parados)
  DateTime? _r3Agendado; // ligarPedidoEm para o qual o _timerR3 foi armado
  LeituraTomada? _leitura;
  late ResultadoEstado _estado;
  late DateTime _agora;
  DateTime? _ligarPedidoEm;
  EtapaModo? _etapa;
  bool _ocupado = false;
  bool _descartado = false;
  bool _emModo = false; // o modo avisa sozinho quando termina

  /// Há timers rodando (app em primeiro plano).
  bool get ativo => _timerTomada != null;

  @override
  ResultadoEstado get estado => _estado;
  @override
  double? get consumoW => _leitura?.consumoW;
  @override
  DateTime? get atualizadoEm {
    final lida = _leitura?.lidaEm;
    final st = cliente.ultimoStatus;
    final doStatus = st == null ? null : DateTime.fromMillisecondsSinceEpoch(st.ts);
    if (lida == null) return doStatus;
    if (doStatus == null) return lida;
    return doStatus.isAfter(lida) ? doStatus : lida;
  }

  @override
  StatusPc? get status => cliente.ultimoStatus;
  @override
  DateTime? get ligarPedidoEm => _ligarPedidoEm;
  @override
  DateTime get agora => _agora;
  @override
  EtapaModo? get etapaModo => _etapa;
  @override
  bool get ocupado => _ocupado;

  /// Liga o ciclo de vida do app: timers só em primeiro plano.
  void vincularCicloDeVida() {
    _ciclo = AppLifecycleListener(
      onResume: primeiroPlano,
      onHide: segundoPlano,
      onPause: segundoPlano,
      onDetach: segundoPlano,
    );
    final inicial = WidgetsBinding.instance.lifecycleState;
    if (inicial == null || inicial == AppLifecycleState.resumed) primeiroPlano();
  }

  void primeiroPlano() {
    _cancelarR3();
    acompanhamento?.voltouAoPrimeiroPlano();
    if (_descartado || ativo) return;
    _timerTomada = Timer.periodic(intervaloLeituraTomada, (_) => _lerTomada());
    _timerRelogio = Timer.periodic(const Duration(seconds: 1), (_) => _recalcular());
    _lerTomada(); // R11: ao abrir/voltar, também confere o corte pendente
  }

  void segundoPlano() {
    _pararTimers();
    acompanhamento?.foiParaSegundoPlano();
    _ajustarR3();
  }

  void _cancelarR3() {
    _timerR3?.cancel();
    _timerR3 = null;
    _r3Agendado = null;
  }

  /// Com o app fora da tela, os timers de 1 s não rodam; então o "O PC não
  /// respondeu" (R3) de um Ligar/Forçar reinício acompanhado é agendado aqui,
  /// contado a partir de [_ligarPedidoEm]. O modo não entra: o orquestrador
  /// já detecta isso sozinho.
  void _ajustarR3() {
    final pedido = _ligarPedidoEm;
    final precisa = !_descartado &&
        !ativo &&
        !_emModo &&
        pedido != null &&
        acompanhamento?.acompanhando == true;
    if (!precisa) {
      _cancelarR3();
      return;
    }
    if (_r3Agendado == pedido) return; // já armado (ou já disparou) para este pedido
    _cancelarR3();
    _r3Agendado = pedido;
    // +1 s: o estado só vira "não respondeu" quando passa de respostaLigar.
    final restante =
        tempos.respostaLigar - relogio.agora().difference(pedido) + const Duration(seconds: 1);
    _timerR3 = Timer(restante.isNegative ? Duration.zero : restante, _aoVencerR3);
  }

  Future<void> _aoVencerR3() async {
    _timerR3 = null; // _r3Agendado fica: não rearma para o mesmo pedido
    if (_descartado || ativo || _emModo || acompanhamento?.acompanhando != true) return;
    await _lerTomada(verificarCorte: false); // consumo atual para o texto
    if (_descartado || ativo || _emModo) return;
    if (_estado.estado == EstadoPc.naoRespondeu) acompanhamento?.falhar(_estado.texto);
  }

  void _pararTimers() {
    _timerTomada?.cancel();
    _timerRelogio?.cancel();
    _timerTomada = null;
    _timerRelogio = null;
  }

  ResultadoEstado _calcular() {
    final st = cliente.ultimoStatus;
    return calcularEstado(EntradasDoEstado(
      internetNoCelular: cliente.temInternet,
      tomadaOnline: _leitura?.online,
      consumoW: _leitura?.consumoW,
      limiteDesligadoW: limiteDesligadoW,
      semContato: tempos.semContato,
      respostaLigar: tempos.respostaLigar,
      ultimoStatusEm: st == null ? null : DateTime.fromMillisecondsSinceEpoch(st.ts),
      agenteOnline: cliente.agenteOnline,
      ligarPedidoEm: _ligarPedidoEm,
      agora: _agora,
    ));
  }

  void _recalcular({bool verificarCorte = false}) {
    if (_descartado) return;
    _agora = relogio.agora();
    var e = _calcular();
    if (e.estado == EstadoPc.ligado && _ligarPedidoEm != null) {
      _ligarPedidoEm = null;
      e = _calcular();
      if (!_emModo) acompanhamento?.concluir(); // R17: PC ligou
    }
    _estado = e;
    notifyListeners();
    _ajustarR3();
    if (verificarCorte) {
      unawaited(controle.verificarCortePendente(e).then((cortou) {
        if (cortou) return _lerTomada(verificarCorte: false);
      }));
    }
  }

  void _aoMudarCliente() => _recalcular(verificarCorte: true);

  Future<void> _lerTomada({bool verificarCorte = true}) async {
    LeituraTomada leitura;
    try {
      leitura = await tomada.ler();
    } catch (_) {
      leitura = LeituraTomada(online: false, lidaEm: relogio.agora());
    }
    if (_descartado) return;
    _leitura = leitura;
    _recalcular(verificarCorte: verificarCorte);
  }

  Future<MensagemAcao> _executar(Future<MensagemAcao> Function() acao) async {
    if (_ocupado) return const MensagemAcao('Aguarde a ação em andamento.', erro: true);
    _ocupado = true;
    notifyListeners();
    try {
      return await acao();
    } finally {
      _ocupado = false;
      _etapa = null;
      if (!_descartado) {
        notifyListeners();
        unawaited(_lerTomada());
      }
    }
  }

  MensagemAcao _de(ResultadoAcao r, String ok) =>
      r.ok ? MensagemAcao(ok) : MensagemAcao(r.mensagem, erro: true);

  @override
  Future<MensagemAcao> ligar() => _executar(() async {
        acompanhamento?.iniciarAcao();
        final antes = _ligarPedidoEm;
        _ligarPedidoEm = relogio.agora();
        final r = await controle.ligar(_estado);
        if (!r.ok) {
          _ligarPedidoEm = antes;
          acompanhamento?.falhar(r.mensagem);
        }
        _recalcular();
        return _de(r, 'Ligando o PC…');
      });

  @override
  Future<MensagemAcao> desligar({required bool confirmado}) => _executar(
        () async => _de(
          await controle.desligar(_estado, confirmado: confirmado),
          'Desligando o PC…',
        ),
      );

  @override
  Future<MensagemAcao> reiniciar({required bool confirmado}) => _executar(
        () async => _de(
          await controle.reiniciar(_estado, confirmado: confirmado),
          'Reiniciando o PC…',
        ),
      );

  @override
  Future<MensagemAcao> forcarReinicio({required bool confirmado}) => _executar(() async {
        acompanhamento?.iniciarAcao();
        final r = await controle.forcarReinicio(_estado, confirmado: confirmado);
        if (r.ok) {
          _ligarPedidoEm = relogio.agora(); // religou: espera o PC voltar
          _recalcular();
        } else {
          acompanhamento?.falhar(r.mensagem);
        }
        return _de(r, 'Tomada religada. Aguardando o PC…');
      });

  @override
  Future<MensagemAcao> modoJogo() => _modo(Modo.jogo);

  @override
  Future<MensagemAcao> modoTrabalho() => _modo(Modo.trabalho);

  Future<MensagemAcao> _modo(Modo modo) => _executar(() async {
        acompanhamento?.iniciarAcao(textoPronto: 'PC pronto — ${modo.textoConcluido}');
        _emModo = true;
        try {
          return await _rodarModo(modo);
        } catch (e) {
          acompanhamento?.falhar('Erro inesperado.');
          rethrow;
        } finally {
          _emModo = false;
        }
      });

  Future<MensagemAcao> _rodarModo(Modo modo) async {
        if (_estado.estado == EstadoPc.desligado) {
          _ligarPedidoEm = relogio.agora();
        }
        EtapaModo? ultima;
        await for (final etapa in _orquestrador.executar(modo)) {
          ultima = etapa;
          _etapa = etapa;
          if (etapa.tipo == TipoEtapa.erro) _ligarPedidoEm = null;
          _recalcular();
        }
        if (ultima == null) {
          acompanhamento?.concluir();
          return const MensagemAcao('Nada a fazer.');
        }
        if (ultima.tipo == TipoEtapa.erro) {
          acompanhamento?.falhar(ultima.texto);
        } else {
          acompanhamento?.concluir();
        }
        return MensagemAcao(ultima.texto, erro: ultima.tipo == TipoEtapa.erro);
  }

  @override
  void dispose() {
    _descartado = true;
    _pararTimers();
    _cancelarR3();
    _ciclo?.dispose();
    _subInternet?.cancel();
    cliente.removeListener(_aoMudarCliente);
    super.dispose();
  }
}
