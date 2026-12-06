import 'package:material_ui/material_ui.dart';

import '../servicos/tomada/tomada_simulada.dart';
import '../tema.dart';

/// Tela de depuração da tomada simulada. Só para builds debug.
class TelaDepuracao extends StatelessWidget {
  const TelaDepuracao({super.key, required this.tomada});

  final TomadaSimulada tomada;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Depuração da tomada')),
      body: ListenableBuilder(
        listenable: tomada,
        builder: (context, _) {
          final manual = tomada.consumoManual;
          final secundario = Theme.of(context).colorScheme.onSurfaceVariant;
          return ListView(
            children: [
              SwitchListTile(
                title: const Text('Online'),
                value: tomada.online,
                onChanged: tomada.definirOnline,
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('Ligada'),
                value: tomada.ligada,
                onChanged: tomada.definirLigada,
              ),
              const Divider(),
              ListTile(
                title: const Text('Consumo atual'),
                trailing: Text(
                  '${tomada.consumoW.toStringAsFixed(1)} W',
                  style: estiloNumero,
                ),
              ),
              const Divider(),
              SwitchListTile(
                title: const Text('Consumo manual'),
                value: manual != null,
                onChanged: (v) => tomada.definirConsumoManual(v ? 85 : null),
              ),
              if (manual != null)
                ListTile(
                  title: Slider(
                    min: 0,
                    max: 200,
                    value: manual.clamp(0, 200).toDouble(),
                    onChanged: tomada.definirConsumoManual,
                  ),
                  trailing: Text(
                    '${manual.toStringAsFixed(0)} W',
                    style: estiloNumero.copyWith(color: secundario),
                  ),
                ),
              const Divider(),
              ListTile(
                title: const Text('PC desligou sozinho'),
                subtitle: const Text('Consumo cai para ~0,5 W com a tomada ligada'),
                onTap: tomada.simularPcDesligandoSozinho,
              ),
            ],
          );
        },
      ),
    );
  }
}
