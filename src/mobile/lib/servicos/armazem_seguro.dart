import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../nucleo/energia/controle_de_energia.dart';
import 'mqtt/config_conexao.dart';

/// Limite padrão do "desligado" até a calibração (T22).
const double limiteDesligadoPadraoW = 5;

/// Guarda no armazenamento seguro do Android (Keystore): configuração do
/// pareamento, limite "desligado" e a marca de desligamento pendente (R11).
class ArmazemSeguro implements ArmazemDeMarcas {
  ArmazemSeguro([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;

  static const _kConfig = 'config_conexao';
  static const _kLimite = 'limite_desligado_w';
  static const _kPendente = 'desligamento_pendente';

  Future<ConfigConexao?> lerConfig() async {
    final t = await _s.read(key: _kConfig);
    return t == null ? null : ConfigConexao.fromJsonDoQr(t);
  }

  Future<void> gravarConfig(ConfigConexao c) => _s.write(
        key: _kConfig,
        value: jsonEncode({
          'v': 1,
          'host': c.host,
          'porta': c.porta,
          'usuario': c.usuario,
          'senha': c.senha,
          'pcId': c.pcId,
          'chave': base64.encode(c.chave),
        }),
      );

  Future<void> apagarConfig() => _s.delete(key: _kConfig);

  Future<double> lerLimiteDesligadoW() async {
    final v = double.tryParse(await _s.read(key: _kLimite) ?? '');
    return (v == null || v <= 0) ? limiteDesligadoPadraoW : v;
  }

  Future<void> gravarLimiteDesligadoW(double w) =>
      _s.write(key: _kLimite, value: w.toString());

  @override
  Future<DateTime?> lerDesligamentoPendente() async {
    final ms = int.tryParse(await _s.read(key: _kPendente) ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  @override
  Future<void> gravarDesligamentoPendente(DateTime quando) =>
      _s.write(key: _kPendente, value: quando.millisecondsSinceEpoch.toString());

  @override
  Future<void> apagarDesligamentoPendente() => _s.delete(key: _kPendente);
}
