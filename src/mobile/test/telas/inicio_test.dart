import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:controle_pc/nucleo/modos/orquestrador_de_modo.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:controle_pc/tema.dart';
import 'package:controle_pc/telas/inicio.dart';
import 'package:controle_pc/telas/inicio_controlador.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Falso extends ChangeNotifier implements InicioVisao {
  _Falso(this.estado, {this.status, this.consumoW = 85});
  @override
  final ResultadoEstado estado;
  @override
  final StatusPc? status;
  @override
  final double? consumoW;
  @override
  DateTime? get atualizadoEm => DateTime(2026, 1, 1, 14, 5, 9);
  @override
  DateTime? get ligarPedidoEm => null;
  @override
  DateTime get agora => DateTime(2026, 1, 1, 14, 6);
  @override
  EtapaModo? get etapaModo => null;
  @override
  bool get ocupado => false;

  final chamadas = <String>[];
  Future<MensagemAcao> _r(String n) async {
    chamadas.add(n);
    return MensagemAcao(n);
  }

  @override
  Future<MensagemAcao> ligar() => _r('ligar');
  @override
  Future<MensagemAcao> desligar({required bool confirmado}) => _r('desligar');
  @override
  Future<MensagemAcao> reiniciar({required bool confirmado}) => _r('reiniciar');
  @override
  Future<MensagemAcao> forcarReinicio({required bool confirmado}) => _r('forcar');
  @override
  Future<MensagemAcao> modoJogo() => _r('jogo');
  @override
  Future<MensagemAcao> modoTrabalho() => _r('trabalho');
}

const _desligado = ResultadoEstado(estado: EstadoPc.desligado, texto: 'Desligado', podeLigar: true);
const _ligado = ResultadoEstado(
  estado: EstadoPc.ligado,
  texto: 'Ligado',
  podeDesligarOuReiniciar: true,
  mostrarMetricas: true,
);
const _travado = ResultadoEstado(
  estado: EstadoPc.travado,
  texto: 'Travado?',
  podeForcarReinicio: true,
);

final _status = StatusPc(
  id: 'x',
  ts: 0,
  cpuTempC: 55,
  gpuTempC: 61,
  cpuUsoPct: 12,
  memUsoPct: 40,
  discos: const [Disco(nome: 'C:', livreGB: 100, totalGB: 400)],
);

Future<void> _abrir(WidgetTester t, _Falso f) async {
  t.view.physicalSize = const Size(800, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: temaEscuro, home: TelaInicio(controlador: f)));
}

bool? _habilitado(WidgetTester t, String chave) {
  final b = t.widget(find.byKey(Key(chave)));
  if (b is FilledButton) return b.onPressed != null;
  if (b is OutlinedButton) return b.onPressed != null;
  return null;
}

void main() {
  testWidgets('desligado: Ligar habilitado, Desligar desabilitado', (t) async {
    await _abrir(t, _Falso(_desligado, consumoW: 0.5));
    expect(find.text('Desligado'), findsWidgets);
    expect(find.text('0,5 W'), findsOneWidget);
    expect(find.text('atualizado às 14:05:09'), findsOneWidget);
    expect(_habilitado(t, 'ligar'), isTrue);
    expect(_habilitado(t, 'desligar'), isFalse);
    expect(find.byKey(const Key('forcarReinicio')), findsNothing);
  });

  testWidgets('ligado: métricas visíveis e Ligar desabilitado', (t) async {
    await _abrir(t, _Falso(_ligado, status: _status));
    expect(find.byKey(const Key('metricas')), findsOneWidget);
    expect(find.text('55 °C'), findsOneWidget);
    expect(find.text('100 GB livres · 25 %'), findsOneWidget);
    expect(_habilitado(t, 'ligar'), isFalse);
    expect(_habilitado(t, 'desligar'), isTrue);
  });

  testWidgets('desligar pede confirmação', (t) async {
    final f = _Falso(_ligado, status: _status);
    await _abrir(t, f);
    await t.tap(find.byKey(const Key('desligar')));
    await t.pumpAndSettle();
    expect(find.text('Desligar o PC agora?'), findsOneWidget);
    await t.tap(find.text('Desligar').last);
    await t.pumpAndSettle();
    expect(f.chamadas, ['desligar']);
  });

  testWidgets('travado: Forçar reinício visível e confirmação avisa', (t) async {
    final f = _Falso(_travado);
    await _abrir(t, f);
    expect(find.byKey(const Key('forcarReinicio')), findsOneWidget);
    await t.tap(find.byKey(const Key('forcarReinicio')));
    await t.pumpAndSettle();
    expect(
      find.text('Isso corta a energia por 10 s. Trabalho não salvo será perdido.'),
      findsOneWidget,
    );
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(f.chamadas, isEmpty);
  });
}
