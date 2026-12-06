import 'package:flutter/widgets.dart';

import 'cliente_pc.dart';

/// Mantém o [ClientePc] conectado só com o app em primeiro plano: nada fica
/// aberto em segundo plano (requisito de bateria).
class ConexaoPorPrimeiroPlano {
  ConexaoPorPrimeiroPlano(this.cliente, {AppLifecycleState? estadoInicial}) {
    _listener = AppLifecycleListener(
      onResume: cliente.conectar,
      onHide: cliente.desconectar,
      onPause: cliente.desconectar,
      onDetach: cliente.desconectar,
    );
    final inicial = estadoInicial ?? WidgetsBinding.instance.lifecycleState;
    if (inicial == null || inicial == AppLifecycleState.resumed) cliente.conectar();
  }

  final ClientePc cliente;
  late final AppLifecycleListener _listener;

  void dispose() {
    _listener.dispose();
    cliente.desconectar();
  }
}
