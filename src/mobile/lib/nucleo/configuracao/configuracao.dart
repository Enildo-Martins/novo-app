/// Regras puras da configuração (T22): calibração do limite "desligado",
/// tempos editáveis e roteamento inicial. Dart puro, sem Flutter.
library;

import '../estado/estado_pc.dart';

/// Média das leituras de consumo (W). Null quando não há nenhuma leitura.
double? mediaConsumo(Iterable<double> leituras) {
  var soma = 0.0;
  var n = 0;
  for (final v in leituras) {
    soma += v;
    n++;
  }
  return n == 0 ? null : soma / n;
}

/// Limite proposto para "desligado" a partir da média medida com o PC
/// desligado: o maior entre média x 1,5 e média + 3 W. A parte fixa cobre
/// médias perto de zero; a proporcional cobre fontes com stand-by alto.
double limiteProposto(double media) {
  final m = media < 0 ? 0.0 : media;
  final proporcional = m * 1.5;
  final fixo = m + 3;
  final v = proporcional > fixo ? proporcional : fixo;
  return (v * 10).roundToDouble() / 10; // 1 casa decimal
}

/// Limite digitado à mão: número > 0 (aceita vírgula). Null se inválido.
double? lerLimiteDigitado(String texto) {
  final v = double.tryParse(texto.trim().replaceAll(',', '.'));
  return (v == null || v <= 0 || v > 10000) ? null : v;
}

/// Tempos configuráveis da máquina de estados.
class Tempos {
  const Tempos({
    this.respostaLigar = limiteRespostaLigar,
    this.semContato = limiteSemContato,
  });

  /// Depois de "Ligar": tempo máximo para o agente responder.
  final Duration respostaLigar;

  /// Agente sem status por mais que isto = "sem contato".
  final Duration semContato;

  @override
  bool operator ==(Object other) =>
      other is Tempos && other.respostaLigar == respostaLigar && other.semContato == semContato;

  @override
  int get hashCode => Object.hash(respostaLigar, semContato);
}

const int minMinutosLigar = 1;
const int maxMinutosLigar = 15;
const int minSegundosSemContato = 15;
const int maxSegundosSemContato = 600;

/// Mensagem de erro, ou null se o texto (minutos) é válido.
String? validarMinutosLigar(String texto) {
  final v = int.tryParse(texto.trim());
  if (v == null || v < minMinutosLigar || v > maxMinutosLigar) {
    return 'Use de $minMinutosLigar a $maxMinutosLigar minutos';
  }
  return null;
}

/// Mensagem de erro, ou null se o texto (segundos) é válido.
String? validarSegundosSemContato(String texto) {
  final v = int.tryParse(texto.trim());
  if (v == null || v < minSegundosSemContato || v > maxSegundosSemContato) {
    return 'Use de $minSegundosSemContato a $maxSegundosSemContato segundos';
  }
  return null;
}

/// Monta os tempos dos textos digitados; null se algum for inválido.
Tempos? tempoDeTextos(String minutosLigar, String segundosSemContato) {
  if (validarMinutosLigar(minutosLigar) != null ||
      validarSegundosSemContato(segundosSemContato) != null) {
    return null;
  }
  return Tempos(
    respostaLigar: Duration(minutes: int.parse(minutosLigar.trim())),
    semContato: Duration(seconds: int.parse(segundosSemContato.trim())),
  );
}

/// Onde o app abre.
enum RotaInicial { assistente, parear, inicio }

/// Sem configuração do QR: assistente (primeira vez) ou só o QR (quem já
/// concluiu o assistente e escolheu "Parear de novo"). Com QR: Início, assim
/// quem já estava pareado antes do assistente não o vê.
RotaInicial rotaInicial({required bool temConfigQr, required bool assistenteConcluido}) {
  if (temConfigQr) return RotaInicial.inicio;
  return assistenteConcluido ? RotaInicial.parear : RotaInicial.assistente;
}
