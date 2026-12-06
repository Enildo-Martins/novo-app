import 'package:material_ui/material_ui.dart';

import 'tema.dart';
import 'telas/inicio.dart';

void main() {
  runApp(const ControlePcApp());
}

class ControlePcApp extends StatelessWidget {
  const ControlePcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controle do PC',
      theme: temaClaro,
      darkTheme: temaEscuro,
      themeMode: ThemeMode.system,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const TelaInicio(),
    );
  }
}
