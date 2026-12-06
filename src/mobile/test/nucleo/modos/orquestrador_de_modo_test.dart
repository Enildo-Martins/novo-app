import 'package:controle_pc/nucleo/energia/controle_de_energia.dart';
import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:controle_pc/nucleo/modos/orquestrador_de_modo.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

const desligado = ResultadoEstado(estado: EstadoPc.desligado, texto: 'Desligado', podeLigar: true);
const ligado = ResultadoEstado(estado: EstadoPc.ligado, texto: 'Ligado', podeDesligarOuReiniciar: true);
const travado = ResultadoEstado(estado: EstadoPc.travado, texto: 'Travado?', podeForcarReinicio: true);
const semNet = ResultadoEstado(estado: EstadoPc.semInternet, texto: 'Sem internet no celular', podeEnviarComandos: false);
const tomadaOff = ResultadoEstado(estado: EstadoPc.tomadaSemConexao, texto: 'Tomada sem conexão');

class Reg {
  final chamadas = <String>[];
}

class Tomada1 implements Tomada {
  Tomada1(this.r);
  final Reg r;
  @override
  Future<void> ligar() async => r.chamadas.add('tomada.ligar');
  @override
  Future<void> desligar() async => r.chamadas.add('tomada.desligar');
  @override
  Future<bool> estaLigada() async => false;
}

class Canal1 implements CanalDeComandos {
  Canal1(this.r);
  final Reg r;
  @override
  Future<String> enviar(Acao acao) async {
    r.chamadas.add('canal.${acao.texto}');
    return 'id1';
  }
}

class Relogio1 implements Relogio {
  Relogio1(this.r, this.hora, this.aoEsperar);
  final Reg r;
  DateTime hora;
  void Function(DateTime)? aoEsperar;
  @override
  DateTime agora() => hora;
  @override
  Future<void> esperar(Duration d) async {
    r.chamadas.add('esperar');
    hora = hora.add(d);
    aoEsperar?.call(hora);
  }
}

class Armazem1 implements ArmazemDeMarcas {
  @override
  Future<DateTime?> lerDesligamentoPendente() async => null;
  @override
  Future<void> gravarDesligamentoPendente(DateTime q) async {}
  @override
  Future<void> apagarDesligamentoPendente() async {}
}

class Cenario {
  Cenario(this.inicial, {this.resposta, this.ligaApos}) {
    estado = inicial;
    relogio = Relogio1(r, DateTime(2026, 1, 1, 12), (h) {
      if (ligaApos != null && h.difference(DateTime(2026, 1, 1, 12)) >= ligaApos!) {
        estado = ligado;
      }
    });
    final canal = Canal1(r);
    orq = OrquestradorDeModo(
      controle: ControleDeEnergia(tomada: Tomada1(r), canal: canal, relogio: relogio, armazem: Armazem1()),
      canal: canal,
      relogio: relogio,
      estadoAtual: () => estado,
      aguardarResposta: (id, limite) async {
        r.chamadas.add('aguardar.${limite.inSeconds}');
        return resposta;
      },
    );
  }
  final ResultadoEstado inicial;
  final Resposta? resposta;
  final Duration? ligaApos;
  final r = Reg();
  late ResultadoEstado estado;
  late Relogio1 relogio;
  late OrquestradorDeModo orq;

  Future<List<EtapaModo>> rodar(Modo m) => orq.executar(m).toList();
}

Resposta resp(String resultado, {Acao acao = Acao.abrirSteam, String? msg}) =>
    Resposta(id: 'r', ts: 1, ref: 'id1', acao: acao, resultado: resultado, mensagem: msg);

void semCorte(Cenario c) {
  expect(c.r.chamadas.where((x) => x.contains('desligar') || x.contains('reiniciar') || x == 'tomada.desligar'), isEmpty);
}

void main() {
  test('desligado: liga, espera, abre e conclui', () async {
    final c = Cenario(desligado, resposta: resp('ok'), ligaApos: const Duration(seconds: 30));
    final e = await c.rodar(Modo.jogo);
    expect(e.map((x) => x.tipo), [TipoEtapa.ligando, TipoEtapa.aguardandoAgente, TipoEtapa.abrindoApp, TipoEtapa.concluido]);
    expect(e.last.texto, 'Steam aberta');
    expect(c.r.chamadas, containsAllInOrder(['tomada.ligar', 'esperar', 'canal.abrir_steam', 'aguardar.70']));
    semCorte(c);
  });

  test('já ligado: não liga, abre direto', () async {
    final c = Cenario(ligado, resposta: resp('ok'));
    final e = await c.rodar(Modo.jogo);
    expect(e.map((x) => x.tipo), [TipoEtapa.abrindoApp, TipoEtapa.concluido]);
    expect(c.r.chamadas, ['canal.abrir_steam', 'aguardar.70']);
  });

  test('ja_aberto conclui', () async {
    final c = Cenario(ligado, resposta: resp('ja_aberto'));
    expect((await c.rodar(Modo.jogo)).last.tipo, TipoEtapa.concluido);
  });

  test('agente não responde em 3 min: erro R3 e nada enviado', () async {
    final c = Cenario(desligado, resposta: resp('ok'));
    final e = await c.rodar(Modo.jogo);
    expect(e.last.tipo, TipoEtapa.erro);
    expect(e.last.texto, 'O PC não respondeu');
    expect(c.relogio.hora.difference(DateTime(2026, 1, 1, 12)), limiteRespostaLigar);
    expect(c.r.chamadas.any((x) => x.startsWith('canal.')), isFalse);
    semCorte(c);
  });

  test('app responde erro: mostra a mensagem; vazia usa texto padrão', () async {
    var c = Cenario(ligado, resposta: resp('erro', msg: 'Steam não encontrada'));
    expect((await c.rodar(Modo.jogo)).last.texto, 'Steam não encontrada');
    c = Cenario(ligado, resposta: resp('erro'));
    expect((await c.rodar(Modo.jogo)).last.texto, 'Steam não abriu em 1 minuto');
  });

  test('sem resposta em 70 s: erro', () async {
    final c = Cenario(ligado);
    final e = await c.rodar(Modo.jogo);
    expect(e.last.tipo, TipoEtapa.erro);
    expect(e.last.texto, 'Sem resposta do PC');
  });

  test('travado: erro imediato sem ligar nem enviar', () async {
    final c = Cenario(travado);
    final e = await c.rodar(Modo.jogo);
    expect(e.single.tipo, TipoEtapa.erro);
    expect(e.single.texto, 'Travado?');
    expect(c.r.chamadas, isEmpty);
  });

  test('sem internet e tomada sem conexão: erro sem nada enviado', () async {
    for (final s in [semNet, tomadaOff]) {
      final c = Cenario(s);
      final e = await c.rodar(Modo.trabalho);
      expect(e.single.texto, s.texto);
      expect(c.r.chamadas, isEmpty);
    }
  });

  test('modo trabalho usa abrirClaude', () async {
    final c = Cenario(ligado, resposta: resp('ok', acao: Acao.abrirClaude));
    final e = await c.rodar(Modo.trabalho);
    expect(c.r.chamadas, contains('canal.abrir_claude'));
    expect(e.last.texto, 'Claude aberto');
    expect(e.firstWhere((x) => x.tipo == TipoEtapa.abrindoApp).texto, 'Abrindo Claude…');
    semCorte(c);
  });
}
