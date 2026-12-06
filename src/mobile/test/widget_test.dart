import 'package:controle_pc/main.dart';
import 'package:controle_pc/servicos/armazem_seguro.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:controle_pc/servicos/autenticacao.dart';

void main() {
  testWidgets('app recém-instalado abre o assistente de primeira configuração', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(ControlePcApp(armazem: ArmazemSeguro(), autenticador: _AprovaTudo()));
    await tester.pumpAndSettle();

    expect(find.text('Primeira configuração'), findsOneWidget);
    expect(find.text('Vamos configurar o app'), findsOneWidget);
  });

  testWidgets('assistente já concluído e sem QR (Parear de novo) abre só a tela Parear', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'assistente_concluido': '1'});
    await tester.pumpWidget(ControlePcApp(armazem: ArmazemSeguro(), autenticador: _AprovaTudo()));
    await tester.pumpAndSettle();

    expect(find.text('Parear com o PC'), findsOneWidget);
  });
}

class _AprovaTudo implements Autenticador {
  @override
  Future<bool> temBloqueio() async => true;

  @override
  Future<bool> autenticar(String motivo) async => true;
}
