import 'package:material_ui/material_ui.dart';

import '../../nucleo/energia/controle_de_energia.dart';
import '../../nucleo/tomada/leitura_tomada.dart';

/// Tomada falsa para desenvolver sem hardware (T17). O consumo é calculado
/// sob demanda a partir do relógio injetado, sem timers.
class TomadaSimulada extends ChangeNotifier implements Tomada, FonteDeTomada {
  TomadaSimulada({
    this.atrasoBoot = const Duration(seconds: 3),
    this.consumoLigadoW = 85,
    this.consumoDesligadoW = 0.5,
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now;

  final Duration atrasoBoot;
  final double consumoLigadoW;
  final double consumoDesligadoW;
  final DateTime Function() _agora;

  bool _online = true;
  bool _ligada = false;
  DateTime? _ligadaEm;
  double? _consumoManual;
  bool _pcDesligouSozinho = false;

  bool get online => _online;
  bool get ligada => _ligada;
  double? get consumoManual => _consumoManual;

  /// Consumo atual simulado (ignora a conexão).
  double get consumoW {
    final manual = _consumoManual;
    if (manual != null) return manual;
    if (!_ligada || _pcDesligouSozinho) return consumoDesligadoW;
    final desde = _ligadaEm;
    if (desde != null && _agora().difference(desde) >= atrasoBoot) {
      return consumoLigadoW;
    }
    return consumoDesligadoW;
  }

  void _exigirOnline() {
    if (!_online) throw const TomadaSemConexao();
  }

  void definirOnline(bool valor) {
    if (_online == valor) return;
    _online = valor;
    notifyListeners();
  }

  void definirConsumoManual(double? watts) {
    _consumoManual = watts;
    notifyListeners();
  }

  /// Consumo cai para o nível de espera mesmo com a tomada ligada.
  void simularPcDesligandoSozinho() {
    _pcDesligouSozinho = true;
    notifyListeners();
  }

  /// Muda o estado da tomada direto (como um toque físico), sem exigir
  /// conexão. Usado pela tela de depuração.
  void definirLigada(bool valor) => _aplicarLigada(valor);

  void _aplicarLigada(bool valor) {
    if (_ligada != valor) {
      _ligada = valor;
      _ligadaEm = valor ? _agora() : null;
      _pcDesligouSozinho = false;
      notifyListeners();
    }
  }

  @override
  Future<void> ligar() async {
    _exigirOnline();
    _aplicarLigada(true);
  }

  @override
  Future<void> desligar() async {
    _exigirOnline();
    _aplicarLigada(false);
  }

  @override
  Future<bool> estaLigada() async {
    _exigirOnline();
    return _ligada;
  }

  @override
  Future<LeituraTomada> ler() async {
    final agora = _agora();
    if (!_online) return LeituraTomada(online: false, lidaEm: agora);
    return LeituraTomada(
      online: true,
      ligada: _ligada,
      consumoW: consumoW,
      lidaEm: agora,
    );
  }
}
