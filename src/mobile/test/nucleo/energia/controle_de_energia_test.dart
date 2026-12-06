import 'package:controle_pc/nucleo/energia/controle_de_energia.dart';
import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

class Registro {
  final List<String> chamadas = [];
}

class TomadaFalsa implements Tomada {
  TomadaFalsa(this.r, {this.ligada = false});
  final Registro r;
  bool ligada;
  bool falha = false;

  @override
  Future<void> ligar() async {
    r.chamadas.add('tomada.ligar');
    if (falha) throw Exception('sem rede');
    ligada = true;
  }

  @override
  Future<void> desligar() async {
    r.chamadas.add('tomada.desligar');
    if (falha) throw Exception('sem rede');
    ligada = false;
  }

  @override
  Future<bool> estaLigada() async => ligada;
}

class CanalFalso implements CanalDeComandos {
  CanalFalso(this.r);
  final Registro r;
  bool falha = false;

  @override
  Future<String> enviar(Acao acao) async {
    r.chamadas.add('canal.${acao.texto}');
    if (falha) throw Exception('mqtt');
    return 'id1';
  }
}

class RelogioFalso implements Relogio {
  RelogioFalso(this.r, this.hora);
  final Registro r;
  DateTime hora;

  @override
  DateTime agora() => hora;

  @override
  Future<void> esperar(Duration d) async {
    r.chamadas.add('esperar.${d.inSeconds}s');
    hora = hora.add(d);
  }
}

class ArmazemFalso implements ArmazemDeMarcas {
  DateTime? marca;

  @override
  Future<DateTime?> lerDesligamentoPendente() async => marca;
  @override
  Future<void> gravarDesligamentoPendente(DateTime t) async => marca = t;
  @override
  Future<void> apagarDesligamentoPendente() async => marca = null;
}

const ligado = ResultadoEstado(
  estado: EstadoPc.ligado,
  texto: 'Ligado',
  podeDesligarOuReiniciar: true,
);
const desligado = ResultadoEstado(
  estado: EstadoPc.desligado,
  texto: 'Desligado',
  podeLigar: true,
);
const travado = ResultadoEstado(
  estado: EstadoPc.travado,
  texto: 'Travado?',
  podeForcarReinicio: true,
);
const naoRespondeu = ResultadoEstado(
  estado: EstadoPc.naoRespondeu,
  texto: 'Não respondeu',
  podeForcarReinicio: true,
);
const semInternet = ResultadoEstado(
  estado: EstadoPc.semInternet,
  texto: 'Sem internet',
  podeEnviarComandos: false,
);

void main() {
  late Registro r;
  late TomadaFalsa tomada;
  late CanalFalso canal;
  late RelogioFalso relogio;
  late ArmazemFalso armazem;
  late ControleDeEnergia c;
  final t0 = DateTime(2026, 1, 1, 12);

  setUp(() {
    r = Registro();
    tomada = TomadaFalsa(r);
    canal = CanalFalso(r);
    relogio = RelogioFalso(r, t0);
    armazem = ArmazemFalso();
    c = ControleDeEnergia(
      tomada: tomada,
      canal: canal,
      relogio: relogio,
      armazem: armazem,
    );
  });

  group('ligar (R1, N2)', () {
    test('tomada desligada: só liga', () async {
      final res = await c.ligar(desligado);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['tomada.ligar']);
    });

    test('tomada ligada: desliga, espera 5 s, liga', () async {
      tomada.ligada = true;
      final res = await c.ligar(desligado);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['tomada.desligar', 'esperar.5s', 'tomada.ligar']);
    });

    test('recusado quando o PC está ligado (R4)', () async {
      tomada.ligada = true;
      final res = await c.ligar(ligado);
      expect(res.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
    });

    test('erro da tomada vira erro, sem exceção', () async {
      tomada.falha = true;
      final res = await c.ligar(desligado);
      expect(res.tipo, TipoResultado.erro);
      expect(res.mensagem, isNotEmpty);
    });
  });

  group('desligar / reiniciar (R10)', () {
    test('sem confirmação: recusado e nada enviado', () async {
      final d = await c.desligar(ligado, confirmado: false);
      final re = await c.reiniciar(ligado, confirmado: false);
      expect(d.tipo, TipoResultado.recusado);
      expect(re.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
      expect(armazem.marca, isNull);
    });

    test('desligar confirmado: envia e grava marca', () async {
      final res = await c.desligar(ligado, confirmado: true);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['canal.desligar']);
      expect(armazem.marca, t0);
    });

    test('reiniciar confirmado: envia, sem marca', () async {
      final res = await c.reiniciar(ligado, confirmado: true);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['canal.reiniciar']);
      expect(armazem.marca, isNull);
    });

    test('sem internet: recusado', () async {
      final res = await c.desligar(semInternet, confirmado: true);
      expect(res.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
    });

    test('PC desligado: recusado', () async {
      final res = await c.reiniciar(desligado, confirmado: true);
      expect(res.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
    });

    test('erro do canal vira erro e não grava marca', () async {
      canal.falha = true;
      final res = await c.desligar(ligado, confirmado: true);
      expect(res.tipo, TipoResultado.erro);
      expect(armazem.marca, isNull);
    });
  });

  group('forçar reinício (R12)', () {
    test('sem confirmação: recusado', () async {
      final res = await c.forcarReinicio(travado, confirmado: false);
      expect(res.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
    });

    test('travado confirmado: desliga, espera 10 s, liga', () async {
      final res = await c.forcarReinicio(travado, confirmado: true);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['tomada.desligar', 'esperar.10s', 'tomada.ligar']);
    });

    test('não respondeu confirmado: também corta e religa', () async {
      final res = await c.forcarReinicio(naoRespondeu, confirmado: true);
      expect(res.tipo, TipoResultado.ok);
      expect(r.chamadas, ['tomada.desligar', 'esperar.10s', 'tomada.ligar']);
    });

    test('em ligado: recusado', () async {
      final res = await c.forcarReinicio(ligado, confirmado: true);
      expect(res.tipo, TipoResultado.recusado);
      expect(r.chamadas, isEmpty);
    });

    test('erro da tomada vira erro', () async {
      tomada.falha = true;
      final res = await c.forcarReinicio(travado, confirmado: true);
      expect(res.tipo, TipoResultado.erro);
    });
  });

  group('verificarCortePendente (R11)', () {
    test('marca recente + desligado + tomada ligada: corta e apaga', () async {
      tomada.ligada = true;
      armazem.marca = t0.subtract(const Duration(minutes: 5));
      expect(await c.verificarCortePendente(desligado), isTrue);
      expect(r.chamadas, ['tomada.desligar']);
      expect(armazem.marca, isNull);
    });

    test('tomada já desligada: não corta, apaga a marca', () async {
      armazem.marca = t0;
      expect(await c.verificarCortePendente(desligado), isFalse);
      expect(r.chamadas, isEmpty);
      expect(armazem.marca, isNull);
    });

    test('estado ligado: não corta e mantém a marca', () async {
      tomada.ligada = true;
      armazem.marca = t0;
      expect(await c.verificarCortePendente(ligado), isFalse);
      expect(r.chamadas, isEmpty);
      expect(armazem.marca, t0);
    });

    test('ainda desligando (travado): não corta', () async {
      tomada.ligada = true;
      armazem.marca = t0;
      expect(await c.verificarCortePendente(travado), isFalse);
      expect(r.chamadas, isEmpty);
    });

    test('marca com mais de 30 min: descarta sem cortar', () async {
      tomada.ligada = true;
      armazem.marca = t0.subtract(const Duration(minutes: 31));
      expect(await c.verificarCortePendente(desligado), isFalse);
      expect(r.chamadas, isEmpty);
      expect(armazem.marca, isNull);
    });

    test('sem marca: nada acontece', () async {
      tomada.ligada = true;
      expect(await c.verificarCortePendente(desligado), isFalse);
      expect(r.chamadas, isEmpty);
    });

    test('tomada lança: retorna false e mantém a marca', () async {
      tomada.ligada = true;
      tomada.falha = true;
      armazem.marca = t0;
      expect(await c.verificarCortePendente(desligado), isFalse);
      expect(armazem.marca, t0);
    });
  });

  group('R13/N1: nunca corta com o agente respondendo', () {
    test('nenhuma combinação corta em estado ligado', () async {
      tomada.ligada = true;
      armazem.marca = t0;
      // Mesmo com flags forjadas, estado == ligado nunca corta.
      const ligadoForjado = ResultadoEstado(
        estado: EstadoPc.ligado,
        texto: 'x',
        podeLigar: true,
        podeDesligarOuReiniciar: true,
        podeForcarReinicio: true,
      );
      for (final e in [ligado, ligadoForjado]) {
        await c.ligar(e);
        await c.forcarReinicio(e, confirmado: true);
        await c.forcarReinicio(e, confirmado: false);
        await c.verificarCortePendente(e);
        await c.desligar(e, confirmado: true);
        await c.reiniciar(e, confirmado: true);
      }
      expect(r.chamadas.where((x) => x == 'tomada.desligar'), isEmpty);
      expect(r.chamadas.where((x) => x == 'tomada.ligar'), isEmpty);
    });
  });
}
