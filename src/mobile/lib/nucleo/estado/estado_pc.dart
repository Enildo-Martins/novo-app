/// Máquina de estados do PC (T14): função pura que combina agente e tomada.
library;

/// Agente sem status por mais que isto = "sem contato" (R6).
const Duration limiteSemContato = Duration(seconds: 60);

/// Depois de "Ligar", tempo máximo para o agente responder (R3).
const Duration limiteRespostaLigar = Duration(minutes: 3);

enum EstadoPc {
  desligado,
  ligando,
  ligado,
  travado,
  semContato,
  tomadaSemConexao,
  semInternet,
  naoRespondeu,
  desconhecido,
}

class EntradasDoEstado {
  const EntradasDoEstado({
    required this.internetNoCelular,
    required this.tomadaOnline,
    required this.consumoW,
    required this.limiteDesligadoW,
    required this.ultimoStatusEm,
    required this.agenteOnline,
    required this.ligarPedidoEm,
    required this.agora,
    this.semContato = limiteSemContato,
    this.respostaLigar = limiteRespostaLigar,
  });

  final bool internetNoCelular;

  /// null = ainda não lido.
  final bool? tomadaOnline;
  final double? consumoW;
  final double limiteDesligadoW;

  /// Timestamp do último status válido do agente.
  final DateTime? ultimoStatusEm;

  /// Dica do tópico online; não decide sozinha (docs/PROTOCOLO.md).
  final bool? agenteOnline;

  /// Quando o usuário tocou Ligar (ou escolheu o modo). Quem chama deve
  /// limpar quando o agente responder ou o fluxo terminar.
  final DateTime? ligarPedidoEm;
  final DateTime agora;

  /// Tempos configuráveis (T22); o padrão são as constantes acima.
  final Duration semContato;
  final Duration respostaLigar;
}

class ResultadoEstado {
  const ResultadoEstado({
    required this.estado,
    required this.texto,
    this.podeLigar = false,
    this.podeDesligarOuReiniciar = false,
    this.podeForcarReinicio = false,
    this.podeEnviarComandos = true,
    this.mostrarMetricas = false,
    this.avisoTomada = false,
  });

  final EstadoPc estado;
  final String texto;
  final bool podeLigar;
  final bool podeDesligarOuReiniciar;
  final bool podeForcarReinicio;
  final bool podeEnviarComandos;
  final bool mostrarMetricas;

  /// Agente responde mas a tomada está sem conexão: mostrar aviso.
  final bool avisoTomada;
}

String _hhmm(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Prioridade (da maior para a menor):
/// 1. Sem internet no celular: nada é enviado.
/// 2. Agente respondendo (status com <= 60 s) = Ligado. Se a tomada está sem
///    conexão, continua Ligado com `avisoTomada`, sem Ligar nem Forçar
///    reinício (a tomada não obedeceria); desligar/reiniciar vai pelo agente.
/// 3. Tomada sem conexão (sem agente): "Tomada sem conexão".
/// 4. Consumo < limite = Desligado (mesmo com status velho).
/// 5. Consumo >= limite:
///    a. Ligar pedido há <= 3 min = Ligando; há > 3 min = Não respondeu (R3).
///    b. Sem Ligar pendente: último status há <= 3 min = Sem contato;
///       senão (ou nunca houve) = Travado?.
/// 6. Consumo desconhecido: com status velho = Sem contato; sem nada = Desconhecido.
/// "Forçar reinício" é oferecido em Travado? e em Não respondeu (mesmo caso
/// físico: PC ligou e travou). `agenteOnline` é só dica e não é usado.
ResultadoEstado calcularEstado(EntradasDoEstado e) {
  if (!e.internetNoCelular) {
    return const ResultadoEstado(
      estado: EstadoPc.semInternet,
      texto: 'Sem internet no celular',
      podeEnviarComandos: false,
    );
  }

  final status = e.ultimoStatusEm;
  final idade = status == null ? null : e.agora.difference(status);
  final agenteRespondendo = idade != null && idade <= e.semContato;
  final tomadaOff = e.tomadaOnline == false;

  if (agenteRespondendo) {
    return ResultadoEstado(
      estado: EstadoPc.ligado,
      texto: 'Ligado',
      podeDesligarOuReiniciar: true,
      mostrarMetricas: true,
      avisoTomada: tomadaOff,
    );
  }

  if (tomadaOff) {
    return const ResultadoEstado(
      estado: EstadoPc.tomadaSemConexao,
      texto: 'Tomada sem conexão',
    );
  }

  final consumo = e.consumoW;
  if (consumo != null) {
    if (consumo < e.limiteDesligadoW) {
      return const ResultadoEstado(
        estado: EstadoPc.desligado,
        texto: 'Desligado',
        podeLigar: true,
      );
    }
    final ligar = e.ligarPedidoEm;
    if (ligar != null) {
      if (e.agora.difference(ligar) <= e.respostaLigar) {
        return const ResultadoEstado(
          estado: EstadoPc.ligando,
          texto: 'Ligando…',
        );
      }
      return ResultadoEstado(
        estado: EstadoPc.naoRespondeu,
        texto: 'O PC não respondeu — consumo ${consumo.round()} W',
        podeForcarReinicio: true,
      );
    }
    if (idade != null && idade <= e.respostaLigar) {
      return ResultadoEstado(
        estado: EstadoPc.semContato,
        texto: 'Sem contato desde ${_hhmm(status!)}',
      );
    }
    return const ResultadoEstado(
      estado: EstadoPc.travado,
      texto: 'Travado?',
      podeForcarReinicio: true,
    );
  }

  if (status != null) {
    return ResultadoEstado(
      estado: EstadoPc.semContato,
      texto: 'Sem contato desde ${_hhmm(status)}',
    );
  }
  return const ResultadoEstado(
    estado: EstadoPc.desconhecido,
    texto: 'Aguardando dados…',
  );
}
