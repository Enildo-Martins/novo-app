import 'package:controle_pc/servicos/armazem_seguro.dart';
import 'package:controle_pc/servicos/mqtt/config_conexao.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
