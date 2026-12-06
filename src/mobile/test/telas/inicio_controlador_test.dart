import 'package:controle_pc/nucleo/energia/controle_de_energia.dart';
import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:controle_pc/nucleo/tomada/leitura_tomada.dart';
import 'package:controle_pc/nucleo/configuracao/configuracao.dart';
import 'package:controle_pc/servicos/conectividade.dart';
import 'package:controle_pc/servicos/mqtt/cliente_pc.dart';
import 'package:controle_pc/servicos/segundo_plano.dart';
import 'package:controle_pc/servicos/tomada/tomada_simulada.dart';
import 'package:controle_pc/telas/inicio_controlador.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Cliente extends ChangeNotifier implements FontePc {
  StatusPc? status;
  @override
  StatusPc? get ultimoStatus => status;
  @override
  bool get agenteOnline => status != null;
  @override
  bool get temInternet => true;
  @override
  Future<String> enviar(Acao acao) async => 'id';
  @override
  Future<Resposta?> aguardarResposta(String id, Duration limite) async => null;
  void novoStatus(DateTime t) {
    status = StatusPc(
      id: 'x', ts: t.millisecondsSinceEpoch, cpuTempC: 50, gpuTempC: 50,
      cpuUsoPct: 1, memUsoPct: 1, discos: const [],
    );
    notifyListeners();
  }
}

class _Conn implements Conectividade {
  @override
  bool get temInternet => true;
  @override
  Stream<bool> get alteracoes => const Stream.empty();
}

class _Relogio implements Relogio {
  DateTime t = DateTime(2026, 1, 1, 12);
  @override
  DateTime agora() => t;
  @override
  Future<void> esperar(Duration d) async => t = t.add(d);
}

class _Marcas implements ArmazemDeMarcas {
  DateTime? marca;
  @override
  Future<DateTime?> lerDesligamentoPendente() async => marca;
  @override
  Future<void> gravarDesligamentoPendente(DateTime q) async => marca = q;
  @override
  Future<void> apagarDesligamentoPendente() async => marca = null;
}

class _Servico implements ServicoPrimeiroPlano {
  @override
  Future<bool> iniciar({required String titulo, required String texto}) async => true;
  @override
  Future<void> parar() async {}
}

class _Notificador implements NotificadorFinal {
  final List<(String, String?)> mostradas = [];
  @override
  Future<void> mostrar({required String titulo, String? texto}) async =>
      mostradas.add((titulo, texto));
}

void main() {
  late _Cliente cliente;
  late _Relogio relogio;
  late TomadaSimulada tomada;
  late InicioControlador c;

  setUp(() {
    cliente = _Cliente();
    relogio = _Relogio();
    tomada = TomadaSimulada(agora: relogio.agora);
    c = InicioControlador(
      cliente: cliente,
      tomada: tomada,
      conectividade: _Conn(),
      controle: ControleDeEnergia(
        tomada: tomada, canal: cliente, relogio: relogio, armazem: _Marcas(),
      ),
      relogio: relogio,
      limiteDesligadoW: 5,
    );
  });

  testWidgets('ligar grava ligarPedidoEm e o estado ligado zera', (t) async {
    c.primeiroPlano();
    await t.pump();
    expect(c.estado.estado, EstadoPc.desligado);

    final pedido = relogio.agora();
    final r = await c.ligar();
    expect(r.erro, isFalse);
    expect(c.ligarPedidoEm, pedido);
    expect(tomada.ligada, isTrue);

    tomada.definirConsumoManual(85);
    relogio.t = relogio.t.add(const Duration(seconds: 10));
    await t.pump(intervaloLeituraTomada);
    expect(c.estado.estado, EstadoPc.ligando);
    expect(c.ligarPedidoEm, isNotNull);

    cliente.novoStatus(relogio.agora());
    expect(c.estado.estado, EstadoPc.ligado);
    expect(c.ligarPedidoEm, isNull);
    c.dispose();
  });

  testWidgets('em segundo plano os timers param', (t) async {
    var leituras = 0;
    final cont = _Contador(tomada, () => leituras++);
    final c2 = InicioControlador(
      cliente: cliente,
      tomada: cont,
      conectividade: _Conn(),
      controle: ControleDeEnergia(
        tomada: tomada, canal: cliente, relogio: relogio, armazem: _Marcas(),
      ),
      relogio: relogio,
      limiteDesligadoW: 5,
    );
    c2.primeiroPlano();
    await t.pump();
    expect(leituras, 1);
    await t.pump(intervaloLeituraTomada);
    expect(leituras, 2);

    var avisos = 0;
    c2.addListener(() => avisos++);
    c2.segundoPlano();
    expect(c2.ativo, isFalse);
    await t.pump(const Duration(minutes: 1));
    expect(leituras, 2);
    expect(avisos, 0);

    c2.primeiroPlano();
    await t.pump();
    expect(leituras, 3);
    c2.dispose();
    c.dispose();
  });

  group('R3 em segundo plano (acompanhamento)', () {
    late _Notificador notif;
    late SegundoPlano sp;
    late InicioControlador cs;
    const resposta = Duration(minutes: 2);

    setUp(() {
      notif = _Notificador();
      sp = SegundoPlano(servico: _Servico(), notificador: notif, agora: relogio.agora);
      cs = InicioControlador(
        cliente: cliente,
        tomada: tomada,
        conectividade: _Conn(),
        controle: ControleDeEnergia(
          tomada: tomada, canal: cliente, relogio: relogio, armazem: _Marcas(),
        ),
        relogio: relogio,
        limiteDesligadoW: 5,
        tempos: const Tempos(respostaLigar: resposta),
        acompanhamento: sp,
      );
    });

    testWidgets('Ligar e sair da tela: sem resposta, avisa "O PC não respondeu" com o consumo',
        (t) async {
      cs.primeiroPlano();
      await t.pump();
      await cs.ligar();
      tomada.definirConsumoManual(85);
      cs.segundoPlano();
      expect(notif.mostradas, isEmpty);

      relogio.t = relogio.t.add(resposta + const Duration(seconds: 2));
      await t.pump(resposta + const Duration(seconds: 2));
      await t.pump();

      expect(notif.mostradas, hasLength(1));
      expect(notif.mostradas.single.$1, 'Erro ao ligar o PC');
      expect(notif.mostradas.single.$2, contains('não respondeu'));
      expect(notif.mostradas.single.$2, contains('85 W'));
      expect(sp.acompanhando, isFalse);
      cs.dispose();
    });

    testWidgets('voltar à tela antes do prazo cancela o aviso de segundo plano', (t) async {
      cs.primeiroPlano();
      await t.pump();
      await cs.ligar();
      tomada.definirConsumoManual(85);
      cs.segundoPlano();
      cs.primeiroPlano();
      relogio.t = relogio.t.add(resposta + const Duration(seconds: 2));
      await t.pump(resposta + const Duration(seconds: 2));
      expect(notif.mostradas, isEmpty);
      cs.dispose();
    });

    testWidgets('o PC responde antes do prazo: sem aviso de erro', (t) async {
      cs.primeiroPlano();
      await t.pump();
      await cs.ligar();
      tomada.definirConsumoManual(85);
      cs.segundoPlano();
      relogio.t = relogio.t.add(const Duration(seconds: 30));
      cliente.novoStatus(relogio.agora()); // PC ligou; concluir() notifica "PC pronto"
      await t.pump(resposta + const Duration(seconds: 5));
      expect(notif.mostradas.where((m) => m.$1 == 'Erro ao ligar o PC'), isEmpty);
      cs.dispose();
    });
  });
}

class _Contador implements FonteDeTomada {
  _Contador(this._t, this._aoLer);
  final TomadaSimulada _t;
  final void Function() _aoLer;
  @override
  Future<LeituraTomada> ler() {
    _aoLer();
    return _t.ler();
  }
}
