/// Orquestração dos modos Jogo e Trabalho (T16, R14-R16). Dart puro.
/// Os modos só abrem programas: nunca desligam, reiniciam nem cortam energia
/// fora do "ligar" do R1 (N3).
library;

import '../energia/controle_de_energia.dart';
import '../estado/estado_pc.dart';
import '../protocolo/modelos.dart';

/// Intervalo entre verificações do estado enquanto o PC liga.
const Duration intervaloVerificacao = Duration(seconds: 2);

/// 1 min do agente para abrir o app + folga.
const Duration limiteRespostaApp = Duration(seconds: 70);

enum Modo {
  jogo(Acao.abrirSteam, 'Steam'),
  trabalho(Acao.abrirClaude, 'Claude');

  const Modo(this.acao, this.programa);
  final Acao acao;
  final String programa;

  String get textoConcluido =>
      this == Modo.jogo ? 'Steam aberta' : 'Claude aberto';
}

enum TipoEtapa { ligando, aguardandoAgente, abrindoApp, concluido, erro }

class EtapaModo {
  const EtapaModo(this.tipo, this.texto);
  final TipoEtapa tipo;
  final String texto;

  bool get terminal => tipo == TipoEtapa.concluido || tipo == TipoEtapa.erro;

  @override
  String toString() => '${tipo.name}: $texto';
}

typedef AguardarResposta = Future<Resposta?> Function(
  String idComando,
  Duration limite,
);

class OrquestradorDeModo {
  OrquestradorDeModo({
    required this.controle,
    required this.canal,
    required this.relogio,
    required this.estadoAtual,
    required this.aguardarResposta,
    this.respostaLigar = limiteRespostaLigar,
  });

  final ControleDeEnergia controle;
  final CanalDeComandos canal;
  final Relogio relogio;
  final ResultadoEstado Function() estadoAtual;
  final AguardarResposta aguardarResposta;
  final Duration respostaLigar;

  Stream<EtapaModo> executar(Modo modo) async* {
    var estado = estadoAtual();

    if (estado.estado == EstadoPc.semInternet) {
      yield EtapaModo(TipoEtapa.erro, estado.texto);
      return;
    }

    if (estado.estado != EstadoPc.ligado) {
      final DateTime pedidoEm;
      if (estado.estado == EstadoPc.desligado) {
        yield const EtapaModo(TipoEtapa.ligando, 'Ligando o PC…');
        pedidoEm = relogio.agora();
        final r = await controle.ligar(estado);
        if (!r.ok) {
          yield EtapaModo(TipoEtapa.erro, r.mensagem);
          return;
        }
      } else if (estado.estado == EstadoPc.ligando) {
        pedidoEm = relogio.agora(); // ligar já pedido: só espera
      } else {
        // Travado, não respondeu, tomada sem conexão, sem contato...
        yield EtapaModo(TipoEtapa.erro, estado.texto);
        return;
      }
      yield const EtapaModo(TipoEtapa.aguardandoAgente, 'Aguardando o PC…');
      while (estadoAtual().estado != EstadoPc.ligado) {
        if (relogio.agora().difference(pedidoEm) >= respostaLigar) {
          yield const EtapaModo(TipoEtapa.erro, 'O PC não respondeu');
          return;
        }
        await relogio.esperar(intervaloVerificacao);
      }
    }
    yield* _abrir(modo);
  }

  Stream<EtapaModo> _abrir(Modo modo) async* {
    yield EtapaModo(TipoEtapa.abrindoApp, 'Abrindo ${modo.programa}…');
    final String id;
    try {
      id = await canal.enviar(modo.acao);
    } catch (e) {
      yield EtapaModo(TipoEtapa.erro, 'Falha ao enviar o comando: $e');
      return;
    }
    final resp = await aguardarResposta(id, limiteRespostaApp);
    if (resp == null) {
      yield const EtapaModo(TipoEtapa.erro, 'Sem resposta do PC');
    } else if (resp.resultado == 'ok' || resp.resultado == 'ja_aberto') {
      yield EtapaModo(TipoEtapa.concluido, modo.textoConcluido);
    } else {
      final m = resp.mensagem;
      yield EtapaModo(
        TipoEtapa.erro,
        (m == null || m.isEmpty) ? '${modo.programa} não abriu em 1 minuto' : m,
      );
    }
  }
}
