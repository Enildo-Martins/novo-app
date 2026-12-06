import 'package:controle_pc/nucleo/configuracao/configuracao.dart';
import 'package:controle_pc/servicos/armazem_seguro.dart';
import 'package:controle_pc/servicos/mqtt/config_conexao.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _configuracoes();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('guarda e lê a configuração, o limite e a marca de desligamento', () async {
    final a = ArmazemSeguro();
    expect(await a.lerConfig(), isNull);
    expect(await a.lerLimiteDesligadoW(), limiteDesligadoPadraoW);

    await a.gravarConfig(ConfigConexao(
      host: 'h', porta: 8883, usuario: 'u', senha: 's',
      pcId: '0123456789abcdef', chave: [for (var i = 0; i < 32; i++) i],
    ));
    final c = (await a.lerConfig())!;
    expect(c.host, 'h');
    expect(c.chave.length, 32);

    await a.gravarLimiteDesligadoW(12.5);
    expect(await a.lerLimiteDesligadoW(), 12.5);

    final t = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    await a.gravarDesligamentoPendente(t);
    expect(await a.lerDesligamentoPendente(), t);
    await a.apagarDesligamentoPendente();
    expect(await a.lerDesligamentoPendente(), isNull);
  });
}

void _configuracoes() {
  group('configurações do assistente', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('padrões quando nada foi gravado', () async {
      final a = ArmazemSeguro();
      expect(await a.lerTuya(), isNull);
      expect(await a.lerTempos(), const Tempos());
      expect(await a.assistenteConcluido(), isFalse);
    });

    test('guarda e lê a credencial da Tuya, os tempos e a marca de concluído', () async {
      final a = ArmazemSeguro();
      await a.gravarTuya(const CredencialTuya(
        regiao: 'eu', accessId: ' id ', accessSecret: 'segredo', deviceId: 'dev1',
      ));
      final t = (await a.lerTuya())!;
      expect(t.regiao, 'eu');
      expect(t.accessId, 'id');
      expect(t.accessSecret, 'segredo');
      expect(t.deviceId, 'dev1');
      expect(t.toString(), isNot(contains('segredo')));

      await a.gravarTempos(const Tempos(
        respostaLigar: Duration(minutes: 5), semContato: Duration(seconds: 90),
      ));
      final tempos = await a.lerTempos();
      expect(tempos.respostaLigar, const Duration(minutes: 5));
      expect(tempos.semContato, const Duration(seconds: 90));

      await a.marcarAssistenteConcluido();
      expect(await a.assistenteConcluido(), isTrue);

      await a.apagarTuya();
      expect(await a.lerTuya(), isNull);
    });

    test('valores inválidos guardados caem nos padrões', () async {
      FlutterSecureStorage.setMockInitialValues({
        'tempos': '{"respostaLigarMin":0,"semContatoS":9999}',
        'tuya': 'lixo',
      });
      final a = ArmazemSeguro();
      expect(await a.lerTempos(), const Tempos());
      expect(await a.lerTuya(), isNull);
    });
  });
}
