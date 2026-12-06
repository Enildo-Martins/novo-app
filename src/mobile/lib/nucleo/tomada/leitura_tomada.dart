/// Leitura da tomada inteligente (T17). Dart puro, sem Flutter.
library;

/// A tomada não respondeu (sem Wi-Fi ou nuvem fora do ar) — R8.
class TomadaSemConexao implements Exception {
  const TomadaSemConexao([this.mensagem = 'Tomada sem conexão']);
  final String mensagem;

  @override
  String toString() => 'TomadaSemConexao: $mensagem';
}

class LeituraTomada {
  const LeituraTomada({
    required this.online,
    required this.lidaEm,
    this.ligada,
    this.consumoW,
  });

  final bool online;

  /// null quando offline.
  final bool? ligada;

  /// Potência em watts; null quando offline.
  final double? consumoW;
  final DateTime lidaEm;
}

abstract interface class FonteDeTomada {
  /// Nunca lança por falta de conexão: devolve `online: false`.
  Future<LeituraTomada> ler();
}
