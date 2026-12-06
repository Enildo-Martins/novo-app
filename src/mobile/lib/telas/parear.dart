import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../servicos/mqtt/config_conexao.dart';
import '../tema.dart';

typedef ConstruirLeitor = Widget Function(void Function(String texto) aoLer);

Widget _leitorCamera(void Function(String) aoLer) => MobileScanner(
      onDetect: (captura) {
        for (final b in captura.barcodes) {
          final v = b.rawValue;
          if (v != null) {
            aoLer(v);
            return;
          }
        }
      },
    );

/// Pareamento: lê o QR mostrado pelo agente (`--mostrar-qr`).
class TelaParear extends StatefulWidget {
  const TelaParear({
    super.key,
    required this.aoPareado,
    this.construirLeitor = _leitorCamera,
  });

  /// Chamado com a configuração válida; quem chama salva e troca de tela.
  final Future<void> Function(ConfigConexao config) aoPareado;
  final ConstruirLeitor construirLeitor;

  @override
  State<TelaParear> createState() => _TelaPararState();
}

class _TelaPararState extends State<TelaParear> {
  bool _invalido = false;
  bool _salvando = false;

  Future<void> _aoLer(String texto) async {
    if (_salvando) return;
    final config = ConfigConexao.fromJsonDoQr(texto);
    if (config == null) {
      if (!_invalido) setState(() => _invalido = true);
      return;
    }
    _salvando = true;
    await widget.aoPareado(config);
  }

  @override
  Widget build(BuildContext context) {
    final sec = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Parear com o PC')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Text(
              'No PC, rode o agente com --mostrar-qr e aponte a câmera.',
              style: TextStyle(fontSize: 16, color: sec),
            ),
          ),
          Expanded(child: widget.construirLeitor(_aoLer)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              height: 24,
              child: _invalido
                  ? const Text(
                      'QR inválido',
                      key: Key('qrInvalido'),
                      style: TextStyle(fontSize: 16, color: CoresEstado.travado),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
