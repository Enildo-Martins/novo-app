import 'package:controle_pc/main.dart';
import 'package:controle_pc/servicos/armazem_seguro.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sem pareamento salvo, abre a tela Parear', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(ControlePcApp(armazem: ArmazemSeguro()));
    await tester.pumpAndSettle();

    expect(find.text('Parear com o PC'), findsOneWidget);
  });
}
