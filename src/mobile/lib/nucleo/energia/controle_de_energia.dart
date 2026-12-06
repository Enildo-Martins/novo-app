/// Regras de energia (T15): quando é permitido ligar, desligar, reiniciar,
/// forçar reinício e cortar a tomada. Dart puro, sem Flutter.
library;

import '../estado/estado_pc.dart';
import '../protocolo/modelos.dart';

/// Tempo mínimo com a tomada desligada ao religar (R1).
const Duration esperaCicloLigar = Duration(seconds: 5);

/// Tempo com a tomada cortada no "Forçar reinício" (R12).
const Duration esperaForcarReinicio = Duration(seconds: 10);

/// Validade da marca de "desligamento pendente" (R11).
const Duration validadeMarcaDesligamento = Duration(minutes: 30);

abstract interface class Tomada {
  Future<void> ligar();
  Future<void> desligar();
  Future<bool> estaLigada();
}

abstract interface class CanalDeComandos {
  /// Envia a ação ao agente e devolve o id do comando.
  Future<String> enviar(Acao acao);
}

abstract interface class Relogio {
  DateTime agora();
  Future<void> esperar(Duration duracao);
}

abstract interface class ArmazemDeMarcas {
  Future<DateTime?> lerDesligamentoPendente();
  Future<void> gravarDesligamentoPendente(DateTime quando);
  Future<void> apagarDesligamentoPendente();
}

enum TipoResultado { ok, recusado, erro }

class ResultadoAcao {
  const ResultadoAcao.ok() : tipo = TipoResultado.ok, mensagem = '';
  const ResultadoAcao.recusado(this.mensagem) : tipo = TipoResultado.recusado;
  const ResultadoAcao.erro(this.mensagem) : tipo = TipoResultado.erro;

  final TipoResultado tipo;
  final String mensagem;

  bool get ok => tipo == TipoResultado.ok;
}

enum _MotivoCorte { ciclarParaLigar, forcarReinicio, desligamentoPendente }

class ControleDeEnergia {
  ControleDeEnergia({
    required this.tomada,
    required this.canal,
    required this.relogio,
    required this.armazem,
  });

  final Tomada tomada;
  final CanalDeComandos canal;
  final Relogio relogio;
  final ArmazemDeMarcas armazem;

  /// Trava única: todo corte de energia passa por aqui. Nunca corta com o
  /// agente respondendo (R13), seja qual for o motivo.
  bool _podeCortar(ResultadoEstado estado, _MotivoCorte motivo) {
    if (estado.estado == EstadoPc.ligado) return false;
    switch (motivo) {
      case _MotivoCorte.ciclarParaLigar:
        return estado.podeLigar;
      case _MotivoCorte.forcarReinicio:
        return estado.podeForcarReinicio;
      case _MotivoCorte.desligamentoPendente:
        return estado.estado == EstadoPc.desligado;
    }
  }

  /// Liga o PC por ciclo de energia da tomada (R1, N2).
  Future<ResultadoAcao> ligar(ResultadoEstado estado) async {
    if (!estado.podeLigar) {
      return const ResultadoAcao.recusado('O PC não está desligado.');
    }
    try {
      if (await tomada.estaLigada()) {
        if (!_podeCortar(estado, _MotivoCorte.ciclarParaLigar)) {
          return const ResultadoAcao.recusado('Corte de energia não permitido.');
        }
        await tomada.desligar();
        await relogio.esperar(esperaCicloLigar);
      }
      await tomada.ligar();
      return const ResultadoAcao.ok();
    } catch (e) {
      return ResultadoAcao.erro('Falha ao ligar a tomada: $e');
    }
  }

  Future<ResultadoAcao> desligar(
    ResultadoEstado estado, {
    required bool confirmado,
  }) async {
    final r = await _enviar(estado, Acao.desligar, confirmado);
    if (!r.ok) return r;
    try {
      await armazem.gravarDesligamentoPendente(relogio.agora());
    } catch (e) {
      return ResultadoAcao.erro('Não foi possível guardar o desligamento: $e');
    }
    return r;
  }

  Future<ResultadoAcao> reiniciar(
    ResultadoEstado estado, {
    required bool confirmado,
  }) =>
      _enviar(estado, Acao.reiniciar, confirmado);

  Future<ResultadoAcao> _enviar(
    ResultadoEstado estado,
    Acao acao,
    bool confirmado,
  ) async {
    if (!confirmado) {
      return const ResultadoAcao.recusado('Falta a confirmação.');
    }
    if (!estado.podeEnviarComandos) {
      return const ResultadoAcao.recusado('Sem internet no celular.');
    }
    if (!estado.podeDesligarOuReiniciar) {
      return const ResultadoAcao.recusado('O PC não está ligado.');
    }
    try {
      await canal.enviar(acao);
      return const ResultadoAcao.ok();
    } catch (e) {
      return ResultadoAcao.erro('Falha ao enviar o comando: $e');
    }
  }

  /// Corta e religa a tomada (R12). Só com confirmação explícita.
  Future<ResultadoAcao> forcarReinicio(
    ResultadoEstado estado, {
    required bool confirmado,
  }) async {
    if (!confirmado) {
      return const ResultadoAcao.recusado('Falta a confirmação.');
    }
    if (!_podeCortar(estado, _MotivoCorte.forcarReinicio)) {
      return const ResultadoAcao.recusado(
        'Forçar reinício só vale com o PC travado ou sem resposta.',
      );
    }
    try {
      await tomada.desligar();
      await relogio.esperar(esperaForcarReinicio);
      await tomada.ligar();
      return const ResultadoAcao.ok();
    } catch (e) {
      return ResultadoAcao.erro('Falha ao reiniciar a tomada: $e');
    }
  }

  /// Corta a tomada depois de um "Desligar" pelo app (R11). Devolve true se
  /// cortou. Chamar a cada novo estado e ao abrir o app.
  Future<bool> verificarCortePendente(ResultadoEstado estado) async {
    try {
      final marca = await armazem.lerDesligamentoPendente();
      if (marca == null) return false;
      if (relogio.agora().difference(marca) > validadeMarcaDesligamento) {
        await armazem.apagarDesligamentoPendente();
        return false;
      }
      if (!_podeCortar(estado, _MotivoCorte.desligamentoPendente)) {
        return false;
      }
      var cortou = false;
      if (await tomada.estaLigada()) {
        await tomada.desligar();
        cortou = true;
      }
      await armazem.apagarDesligamentoPendente();
      return cortou;
    } catch (_) {
      return false; // a marca fica; tenta de novo no próximo estado
    }
  }
}
