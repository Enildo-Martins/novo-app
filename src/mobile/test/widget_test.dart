import 'package:controle_pc/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('abre a tela Início com o título', (tester) async {
    await tester.pumpWidget(const ControlePcApp());
    await tester.pumpAndSettle();

    expect(find.text('Controle do PC'), findsOneWidget);
    expect(find.text('Desligado'), findsOneWidget);
  });
}
