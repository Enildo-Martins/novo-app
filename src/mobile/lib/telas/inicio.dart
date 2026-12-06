import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Tela Início (esqueleto, sem lógica).
class TelaInicio extends StatelessWidget {
  const TelaInicio({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Controle do PC'),
              const SizedBox(height: 8),
              Text(
                'Desligado',
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w600,
                  color: CoresEstado.desligado,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
