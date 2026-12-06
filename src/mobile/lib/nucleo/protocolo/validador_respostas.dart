import 'dart:convert';

import 'envelope.dart';
import 'modelos.dart';

/// Valida no app o que chega em `resp` e `status` (R19, R21).
class ValidadorRespostas {
  ValidadorRespostas(
    this._chave, {
    required this.topicoResp,
    required this.topicoStatus,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  static const tolerancia = Duration(seconds: 60);
  static const janelaIds = Duration(minutes: 5);

  final List<int> _chave;
  final String topicoResp;
  final String topicoStatus;
  final DateTime Function() _agora;
  final Map<String, DateTime> _enviados = {};
  StatusPc? _ultimoStatus;

  StatusPc? get ultimoStatus => _ultimoStatus;

  /// Guarda o id de um comando enviado, para aceitar a resposta a ele.
  void registrarEnvio(String id) {
    _limpar();
    _enviados[id] = _agora();
  }

  void _limpar() {
    final agora = _agora();
    _enviados.removeWhere((_, t) => agora.difference(t) > janelaIds);
  }

  Future<Resposta?> validarResposta(String envelopeJson) async {
    final texto = await abrir(_chave, topicoResp, envelopeJson);
    if (texto == null) return null;
    final Resposta? r;
    try {
      r = Resposta.tryParse(jsonDecode(texto));
    } catch (_) {
      return null;
    }
    if (r == null) return null;
    final dif = _agora().millisecondsSinceEpoch - r.ts;
    if (dif.abs() > tolerancia.inMilliseconds) return null;
    _limpar();
    // Cada comando aceita uma única resposta: remover impede reaproveitar uma resposta capturada.
    if (_enviados.remove(r.ref) == null) return null;
    return r;
  }

  /// Aceita status de qualquer idade, mas ignora um mais antigo que o último aceito.
  Future<StatusPc?> validarStatus(String envelopeJson) async {
    final texto = await abrir(_chave, topicoStatus, envelopeJson);
    if (texto == null) return null;
    final StatusPc? s;
    try {
      s = StatusPc.tryParse(jsonDecode(texto));
    } catch (_) {
      return null;
    }
    if (s == null) return null;
    final ultimo = _ultimoStatus;
    if (ultimo != null && s.ts < ultimo.ts) return null;
    return _ultimoStatus = s;
  }
}
