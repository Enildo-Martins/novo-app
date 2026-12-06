import 'package:controle_pc/servicos/tomada/tomada_simulada.dart';
import 'package:controle_pc/telas/depuracao.dart';
import 'package:controle_pc/tema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('abre a tela de depuração', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: temaEscuro,
      home: TelaDepuracao(tomada: TomadaSimulada()),
    ));
    expect(find.text('Depuração da tomada'), findsOneWidget);
    expect(find.text('0.5 W'), findsOneWidget);
  });
}
