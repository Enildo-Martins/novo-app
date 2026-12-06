import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Estado da internet do celular (R9).
abstract interface class Conectividade {
  bool get temInternet;
  Stream<bool> get alteracoes;
}

class ConectividadePlus implements Conectividade {
  ConectividadePlus([Connectivity? plugin]) : _plugin = plugin ?? Connectivity() {
    _plugin.checkConnectivity().then(_atualizar);
    _sub = _plugin.onConnectivityChanged.listen(_atualizar);
  }

  final Connectivity _plugin;
  final _controle = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _tem = true;

  void _atualizar(List<ConnectivityResult> r) {
    final tem = r.any((e) => e != ConnectivityResult.none);
    if (tem == _tem) return;
    _tem = tem;
    _controle.add(tem);
  }

  @override
  bool get temInternet => _tem;

  @override
  Stream<bool> get alteracoes => _controle.stream;

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controle.close();
  }
}
