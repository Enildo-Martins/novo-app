import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../nucleo/configuracao/configuracao.dart';
import '../nucleo/energia/controle_de_energia.dart';
import 'mqtt/config_conexao.dart';

/// Limite padrão do "desligado" até a calibração (T22).
const double limiteDesligadoPadraoW = 5;

/// Data centers da Tuya (a região decide o endereço da API; usado na T23).
const Map<String, String> regioesTuya = {
  'us': 'Américas (oeste)',
  'ue': 'Américas (leste)',
  'eu': 'Europa',
  'in': 'Índia',
  'cn': 'China',
};
const String regiaoTuyaPadrao = 'us';

/// Credencial da Tuya IoT Platform e id da tomada. Nunca vai para log.
class CredencialTuya {
  const CredencialTuya({
    this.regiao = regiaoTuyaPadrao,
    required this.accessId,
    required this.accessSecret,
    required this.deviceId,
  });

  final String regiao;
  final String accessId;
  final String accessSecret;
  final String deviceId;

  bool get completa =>
      accessId.trim().isNotEmpty && accessSecret.trim().isNotEmpty && deviceId.trim().isNotEmpty;

  @override
  String toString() => 'CredencialTuya(regiao: $regiao, ***)';
}

/// Guarda no armazenamento seguro do Android (Keystore): configuração do
/// pareamento, limite "desligado" e a marca de desligamento pendente (R11).
class ArmazemSeguro implements ArmazemDeMarcas {
  ArmazemSeguro([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;

  static const _kConfig = 'config_conexao';
  static const _kLimite = 'limite_desligado_w';
  static const _kPendente = 'desligamento_pendente';
  static const _kTuya = 'tuya';
  static const _kTempos = 'tempos';
  static const _kConcluido = 'assistente_concluido';

  Future<CredencialTuya?> lerTuya() async {
    final t = await _s.read(key: _kTuya);
    if (t == null) return null;
    try {
      final j = jsonDecode(t) as Map<String, dynamic>;
      final c = CredencialTuya(
        regiao: regioesTuya.containsKey(j['regiao']) ? j['regiao'] as String : regiaoTuyaPadrao,
        accessId: j['accessId'] as String,
        accessSecret: j['accessSecret'] as String,
        deviceId: j['deviceId'] as String,
      );
      return c.completa ? c : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> gravarTuya(CredencialTuya c) => _s.write(
        key: _kTuya,
        value: jsonEncode({
          'regiao': c.regiao,
          'accessId': c.accessId.trim(),
          'accessSecret': c.accessSecret.trim(),
          'deviceId': c.deviceId.trim(),
        }),
      );

  Future<void> apagarTuya() => _s.delete(key: _kTuya);

  /// Tempos configurados; sem valor guardado (ou inválido) usa os padrões.
  Future<Tempos> lerTempos() async {
    final t = await _s.read(key: _kTempos);
    if (t == null) return const Tempos();
    try {
      final j = jsonDecode(t) as Map<String, dynamic>;
      return tempoDeTextos('${j['respostaLigarMin']}', '${j['semContatoS']}') ?? const Tempos();
    } catch (_) {
      return const Tempos();
    }
  }

  Future<void> gravarTempos(Tempos t) => _s.write(
        key: _kTempos,
        value: jsonEncode({
          'respostaLigarMin': t.respostaLigar.inMinutes,
          'semContatoS': t.semContato.inSeconds,
        }),
      );

  /// O assistente de primeira configuração terminou (R22).
  Future<bool> assistenteConcluido() async => await _s.read(key: _kConcluido) == '1';

  Future<void> marcarAssistenteConcluido() => _s.write(key: _kConcluido, value: '1');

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
