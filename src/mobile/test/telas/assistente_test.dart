import 'dart:convert';

import 'package:controle_pc/nucleo/tomada/leitura_tomada.dart';
import 'package:controle_pc/servicos/armazem_seguro.dart';
import 'package:controle_pc/telas/assistente.dart';
import 'package:controle_pc/telas/parear.dart';
import 'package:controle_pc/tema.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Tomada implements FonteDeTomada {
  _Tomada(this.consumos);
  final List<double?> consumos; // null = offline
  int n = 0;

  @override
  Future<LeituraTomada> ler() async {
    final c = consumos[n++ % consumos.length];
    return LeituraTomada(
        online: c != null, consumoW: c, ligada: c == null ? null : true, lidaEm: DateTime(2026));
  }
}

Future<void> _abrir(
  WidgetTester t, {
  required ArmazemSeguro armazem,
  FonteDeTomada? tomada,
  bool edicao = false,
  VoidCallback? aoConcluir,
  ConstruirLeitor? leitor,
}) async {
  await t.pumpWidget(MaterialApp(
    theme: temaEscuro,
    home: TelaAssistente(
      armazem: armazem,
      tomada: tomada ?? _Tomada([0.5]),
      edicao: edicao,
      aoConcluir: aoConcluir ?? () {},
      amostras: 3,
      intervalo: Duration.zero,
      construirLeitor: leitor,
    ),
  ));
  await t.pumpAndSettle();
}

Future<void> _toque(WidgetTester t, String chave) async {
  await t.ensureVisible(find.byKey(Key(chave)));
  await t.tap(find.byKey(Key(chave)));
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('fluxo completo: QR, Tuya depois, calibração, tempos, concluir', (t) async {
    final armazem = ArmazemSeguro();
    var concluiu = false;
    void Function(String)? ler;
    await _abrir(t, armazem: armazem, tomada: _Tomada([1, 2, 3]), aoConcluir: () => concluiu = true,
        leitor: (aoLer) {
      ler = aoLer;
      return const SizedBox();
    });

    expect(find.text('Passo 1 de 5'), findsOneWidget);
    await _toque(t, 'assistenteContinuar'); // boas-vindas

    // Conectar: só avança depois de ler o QR.
    expect(find.text('Passo 2 de 5'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const Key('assistenteContinuar'))).onPressed, isNull);
    await _toque(t, 'assistenteLerQr');
    ler!(jsonEncode({
      'v': 1, 'host': 'x.emqxsl.com', 'porta': 8883, 'usuario': 'celular', 'senha': 's',
      'pcId': '0123456789abcdef', 'chave': base64.encode(List.filled(32, 7)),
    }));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pcConectado')), findsOneWidget);
    expect(await armazem.lerConfig(), isNotNull);
    await _toque(t, 'assistenteContinuar');

    // Tuya: "Configurar depois" não grava nada.
    expect(find.text('Tomada inteligente'), findsOneWidget);
    await _toque(t, 'assistenteDepois');
    expect(await armazem.lerTuya(), isNull);

    // Calibração: média 2 W -> limite max(3, 5) = 5,0.
    await _toque(t, 'assistenteMedir');
    expect(find.text('Média medida: 2,0 W'), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('limiteDesligado'))).controller!.text, '5,0');
    await _toque(t, 'assistenteContinuar');
    expect(await armazem.lerLimiteDesligadoW(), 5);

    // Tempos: concluir grava e avisa.
    expect(find.text('Passo 5 de 5'), findsOneWidget);
    await t.enterText(find.byKey(const Key('tempoLigar')), '5');
    await t.pumpAndSettle();
    await _toque(t, 'assistenteContinuar');
    expect(concluiu, isTrue);
    expect(await armazem.assistenteConcluido(), isTrue);
    expect((await armazem.lerTempos()).respostaLigar, const Duration(minutes: 5));
  });

  testWidgets('Tuya incompleta é recusada; completa é guardada', (t) async {
    final armazem = ArmazemSeguro();
    await _abrir(t, armazem: armazem, edicao: true);
    expect(find.text('Passo 1 de 3'), findsOneWidget);

    await t.enterText(find.byKey(const Key('tuyaAccessId')), 'abc');
    await _toque(t, 'assistenteContinuar');
    expect(find.byKey(const Key('tuyaIncompleta')), findsOneWidget);
    expect(await armazem.lerTuya(), isNull);

    await t.enterText(find.byKey(const Key('tuyaAccessSecret')), 'segredo');
    await t.enterText(find.byKey(const Key('tuyaDeviceId')), 'dev');
    await _toque(t, 'assistenteContinuar');
    expect((await armazem.lerTuya())!.accessId, 'abc');
    expect(find.text('Calibrar o "desligado"'), findsOneWidget);
  });

  testWidgets('segredo da Tuya fica oculto no campo', (t) async {
    await _abrir(t, armazem: ArmazemSeguro(), edicao: true);
    expect(t.widget<TextField>(find.byKey(const Key('tuyaAccessSecret'))).obscureText, isTrue);
  });

  testWidgets('pular a calibração mantém o limite atual; tempos inválidos bloqueiam Concluir',
      (t) async {
    FlutterSecureStorage.setMockInitialValues({'limite_desligado_w': '8.0'});
    final armazem = ArmazemSeguro();
    await _abrir(t, armazem: armazem, edicao: true);
    await _toque(t, 'assistenteDepois');
    await _toque(t, 'assistentePular');
    expect(await armazem.lerLimiteDesligadoW(), 8);

    await t.enterText(find.byKey(const Key('tempoSemContato')), '5');
    await t.pumpAndSettle();
    expect(find.text('Use de 15 a 600 segundos'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const Key('assistenteContinuar'))).onPressed, isNull);
  });

  testWidgets('calibração com a tomada offline mostra erro e não troca o limite', (t) async {
    await _abrir(t, armazem: ArmazemSeguro(), edicao: true, tomada: _Tomada([null]));
    await _toque(t, 'assistenteDepois');
    await _toque(t, 'assistenteMedir');
    expect(find.byKey(const Key('erroCalibracao')), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('limiteDesligado'))).controller!.text, '5,0');
  });
}
