import 'package:flutter/widgets.dart';

import 'cliente_pc.dart';

/// Mantém o [ClientePc] conectado só com o app em primeiro plano: nada fica
/// aberto em segundo plano (requisito de bateria).
class ConexaoPorPrimeiroPlano {
  ConexaoPorPrimeiroPlano(
    this.cliente, {
    AppLifecycleState? estadoInicial,
    this.manterConectado,
  }) {
    _listener = AppLifecycleListener(
      onResume: cliente.conectar,
      onHide: _sair,
      onPause: _sair,
      onDetach: cliente.desconectar,
    );
    final inicial = estadoInicial ?? WidgetsBinding.instance.lifecycleState;
    if (inicial == null || inicial == AppLifecycleState.resumed) cliente.conectar();
  }

  final ClientePc cliente;

  /// Durante um acompanhamento (T21) a conexão fica aberta em segundo plano;
  /// quem acompanha desconecta ao terminar.
  final bool Function()? manterConectado;
  late final AppLifecycleListener _listener;

  void _sair() {
    if (manterConectado?.call() ?? false) return;
    cliente.desconectar();
  }

  void dispose() {
    _listener.dispose();
    cliente.desconectar();
  }
}
