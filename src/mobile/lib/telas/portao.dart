import 'package:material_ui/material_ui.dart';

import '../nucleo/energia/controle_de_energia.dart';
import '../servicos/autenticacao.dart';
import '../servicos/relogio_real.dart';

/// Tempo em segundo plano a partir do qual o app volta a pedir autenticação.
const tempoParaBloquear = Duration(minutes: 5);

/// Esconde o app inteiro até o usuário se autenticar (R20).
/// Enquanto bloqueado, [child] continua montado (estado, serviços e telas
/// empilhadas se mantêm), mas fora da tela, sem toque, foco nem semântica;
/// a tela de bloqueio fica por cima.
class Portao extends StatefulWidget {
  const Portao({
    super.key,
    required this.autenticador,
    required this.child,
    this.relogio = const RelogioReal(),
  });

  final Autenticador autenticador;
  final Widget child;
  final Relogio relogio;

  @override
  State<Portao> createState() => _PortaoState();
}

class _PortaoState extends State<Portao> with WidgetsBindingObserver {
  bool _bloqueado = true;
  bool _semBloqueioNoAparelho = false;
  bool _autenticando = false;
  DateTime? _foiParaSegundoPlano;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _pedir());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _pedir() async {
    if (_autenticando || !mounted) return;
    _autenticando = true;
    bool ok;
    try {
      ok = await widget.autenticador.autenticar('Desbloqueie para controlar o PC');
    } catch (_) {
      ok = false;
    }
    var semBloqueio = false;
    if (!ok) {
      try {
        semBloqueio = !await widget.autenticador.temBloqueio();
      } catch (_) {
        semBloqueio = false;
      }
    }
    _autenticando = false;
    if (!mounted) return;
    setState(() {
      _bloqueado = !ok;
      _semBloqueioNoAparelho = semBloqueio;
    });
  }

  void _bloquear() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _bloqueado = true);
    _pedir();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // O próprio pedido do sistema pode alternar o ciclo de vida; ignora enquanto ele está aberto.
    if (_autenticando) return;
    switch (estado) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _foiParaSegundoPlano ??= widget.relogio.agora();
      case AppLifecycleState.resumed:
        final saiu = _foiParaSegundoPlano;
        _foiParaSegundoPlano = null;
        if (saiu == null) return;
        if (widget.relogio.agora().difference(saiu) >= tempoParaBloquear) {
          _bloquear();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: _bloqueado,
          child: TickerMode(
            enabled: !_bloqueado,
            child: ExcludeFocus(
              excluding: _bloqueado,
              child: ExcludeSemantics(
                excluding: _bloqueado,
                child: IgnorePointer(ignoring: _bloqueado, child: widget.child),
              ),
            ),
          ),
        ),
        if (_bloqueado)
          _TelaBloqueio(semBloqueio: _semBloqueioNoAparelho, aoDesbloquear: _pedir),
      ],
    );
  }
}

class _TelaBloqueio extends StatelessWidget {
  const _TelaBloqueio({required this.semBloqueio, required this.aoDesbloquear});

  final bool semBloqueio;
  final VoidCallback aoDesbloquear;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 48, color: tema.colorScheme.primary),
                const SizedBox(height: 24),
                Text(
                  'Controle do PC',
                  style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(
                  semBloqueio
                      ? 'Configure um bloqueio de tela no celular para usar o app'
                      : 'Desbloqueie para continuar',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyLarge?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: tema.colorScheme.primary,
                    foregroundColor: tema.colorScheme.onPrimary,
                    minimumSize: const Size(200, 52),
                  ),
                  onPressed: aoDesbloquear,
                  child: const Text('Desbloquear'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
