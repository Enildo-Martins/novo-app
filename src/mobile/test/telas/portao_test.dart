import 'package:controle_pc/nucleo/energia/controle_de_energia.dart';
import 'package:controle_pc/servicos/autenticacao.dart';
import 'package:controle_pc/telas/portao.dart';
import 'package:controle_pc/tema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _AutenticadorFalso implements Autenticador {
  bool aprova = true;
  bool bloqueio = true;
  int chamadas = 0;

  @override
  Future<bool> temBloqueio() async => bloqueio;

  @override
  Future<bool> autenticar(String motivo) async {
    chamadas++;
    return aprova;
  }
}

class _RelogioFalso implements Relogio {
  DateTime agoraFalso = DateTime(2026, 1, 1, 12);

  @override
  DateTime agora() => agoraFalso;

  @override
  Future<void> esperar(Duration duracao) async {}
}

int _construcoes = 0;

class _Filho extends StatelessWidget {
  const _Filho();

  @override
  Widget build(BuildContext context) {
    _construcoes++;
    return const Text('controles');
  }
}

Future<void> _montar(WidgetTester t, _AutenticadorFalso aut, _RelogioFalso rel) async {
  _construcoes = 0;
  await t.pumpWidget(MaterialApp(
    theme: temaEscuro,
    home: Portao(autenticador: aut, relogio: rel, child: const _Filho()),
  ));
  await t.pumpAndSettle();
}

Future<void> _segundoPlano(WidgetTester t, _RelogioFalso rel, Duration tempo) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  rel.agoraFalso = rel.agoraFalso.add(tempo);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpAndSettle();
}

class _Contador extends StatefulWidget {
  const _Contador();
  @override
  State<_Contador> createState() => _ContadorState();
}

int _iniciosDoContador = 0;

class _ContadorState extends State<_Contador> {
  int toques = 0;
  @override
  void initState() {
    super.initState();
    _iniciosDoContador++;
  }

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => setState(() => toques++),
        child: Text('toques $toques'),
      );
}

void main() {
  testWidgets('abre bloqueado, pede autenticação e mostra o filho no sucesso', (t) async {
    final aut = _AutenticadorFalso();
    await _montar(t, aut, _RelogioFalso());
    expect(aut.chamadas, 1);
    expect(find.text('controles'), findsOneWidget);
  });

  testWidgets('falha mantém bloqueado e o botão tenta de novo', (t) async {
    final aut = _AutenticadorFalso()..aprova = false;
    await _montar(t, aut, _RelogioFalso());
    expect(find.text('controles'), findsNothing); // montado, mas fora da tela
    expect(find.text('controles', skipOffstage: false), findsOneWidget);
    expect(find.byType(_Contador), findsNothing);
    expect(_construcoes, greaterThan(0)); // o filho segue montado
    expect(find.text('Controle do PC'), findsOneWidget);
    expect(find.text('Desbloqueie para continuar'), findsOneWidget);

    aut.aprova = true;
    await t.tap(find.text('Desbloquear'));
    await t.pumpAndSettle();
    expect(aut.chamadas, 2);
    expect(find.text('controles'), findsOneWidget);
  });

  testWidgets('sem bloqueio no aparelho, explica o que fazer', (t) async {
    final aut = _AutenticadorFalso()
      ..aprova = false
      ..bloqueio = false;
    await _montar(t, aut, _RelogioFalso());
    expect(find.text('Configure um bloqueio de tela no celular para usar o app'), findsOneWidget);
    expect(find.text('controles'), findsNothing);
  });

  testWidgets('voltar após 4 min não pede de novo', (t) async {
    final aut = _AutenticadorFalso();
    final rel = _RelogioFalso();
    await _montar(t, aut, rel);
    await _segundoPlano(t, rel, const Duration(minutes: 4));
    expect(aut.chamadas, 1);
    expect(find.text('controles'), findsOneWidget);
  });

  testWidgets('voltar após 5 min esconde o filho e pede de novo', (t) async {
    final aut = _AutenticadorFalso();
    final rel = _RelogioFalso();
    await _montar(t, aut, rel);
    aut.aprova = false;
    await _segundoPlano(t, rel, const Duration(minutes: 5));
    expect(aut.chamadas, 2);
    expect(find.text('controles'), findsNothing);

    aut.aprova = true;
    await t.tap(find.text('Desbloquear'));
    await t.pumpAndSettle();
    expect(find.text('controles'), findsOneWidget);
  });

  testWidgets('bloqueado: nada do conteúdo aparece nem recebe toque; o estado do filho se mantém',
      (t) async {
    _iniciosDoContador = 0;
    final aut = _AutenticadorFalso();
    final rel = _RelogioFalso();
    await t.pumpWidget(MaterialApp(
      theme: temaEscuro,
      home: Portao(autenticador: aut, relogio: rel, child: const _Contador()),
    ));
    await t.pumpAndSettle();
    await t.tap(find.text('toques 0'));
    await t.pump();
    expect(find.text('toques 1'), findsOneWidget);

    aut.aprova = false;
    await _segundoPlano(t, rel, const Duration(minutes: 5));
    expect(find.byType(_Contador), findsNothing); // fora da tela
    expect(find.byType(_Contador, skipOffstage: false), findsOneWidget); // mas montado
    expect(find.text('Desbloqueie para continuar'), findsOneWidget);
    // O botão do filho não aceita toque enquanto bloqueado.
    await t.tap(find.text('toques 1', skipOffstage: false), warnIfMissed: false);
    await t.pump();
    expect(find.text('toques 1', skipOffstage: false), findsOneWidget);

    aut.aprova = true;
    await t.tap(find.text('Desbloquear'));
    await t.pumpAndSettle();
    expect(find.text('toques 1'), findsOneWidget); // mesmo estado
    expect(_iniciosDoContador, 1); // nunca remontou
  });
}
