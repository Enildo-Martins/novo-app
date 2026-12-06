import 'package:controle_pc/nucleo/configuracao/configuracao.dart';
import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calibração', () {
    test('média', () {
      expect(mediaConsumo([]), isNull);
      expect(mediaConsumo([1, 2, 3]), 2);
    });

    test('limite = max(média x 1,5, média + 3 W)', () {
      expect(limiteProposto(0.5), 3.5); // fixo vence perto de zero
      expect(limiteProposto(0), 3);
      expect(limiteProposto(10), 15); // proporcional vence
      expect(limiteProposto(6), 9); // empate
      expect(limiteProposto(-2), 3); // média negativa tratada como 0
    });

    test('limite digitado aceita vírgula e rejeita inválidos', () {
      expect(lerLimiteDigitado('4,5'), 4.5);
      expect(lerLimiteDigitado(' 7 '), 7);
      expect(lerLimiteDigitado('0'), isNull);
      expect(lerLimiteDigitado('-1'), isNull);
      expect(lerLimiteDigitado('abc'), isNull);
      expect(lerLimiteDigitado(''), isNull);
    });
  });

  group('tempos', () {
    test('padrões são os atuais (3 min e 60 s)', () {
      const t = Tempos();
      expect(t.respostaLigar, limiteRespostaLigar);
      expect(t.semContato, limiteSemContato);
    });

    test('validação dos limites', () {
      expect(validarMinutosLigar('3'), isNull);
      expect(validarMinutosLigar('0'), isNotNull);
      expect(validarMinutosLigar('16'), isNotNull);
      expect(validarMinutosLigar('x'), isNotNull);
      expect(validarSegundosSemContato('60'), isNull);
      expect(validarSegundosSemContato('14'), isNotNull);
      expect(validarSegundosSemContato('601'), isNotNull);
      expect(validarSegundosSemContato(''), isNotNull);
    });

    test('tempoDeTextos', () {
      expect(tempoDeTextos('5', '90'),
          const Tempos(respostaLigar: Duration(minutes: 5), semContato: Duration(seconds: 90)));
      expect(tempoDeTextos('0', '90'), isNull);
      expect(tempoDeTextos('5', 'x'), isNull);
    });

    test('a máquina de estados respeita os tempos configurados', () {
      final agora = DateTime(2026, 1, 1, 12);
      EntradasDoEstado e({Duration semContato = limiteSemContato}) => EntradasDoEstado(
            internetNoCelular: true,
            tomadaOnline: true,
            consumoW: 80,
            limiteDesligadoW: 5,
            ultimoStatusEm: agora.subtract(const Duration(seconds: 90)),
            agenteOnline: null,
            ligarPedidoEm: null,
            agora: agora,
            semContato: semContato,
          );
      expect(calcularEstado(e()).estado, EstadoPc.semContato);
      expect(calcularEstado(e(semContato: const Duration(seconds: 120))).estado, EstadoPc.ligado);
    });
  });

  group('rota inicial', () {
    test('sem QR e sem assistente concluído: assistente', () {
      expect(rotaInicial(temConfigQr: false, assistenteConcluido: false), RotaInicial.assistente);
    });
    test('com QR: Início, mesmo sem a marca (quem já estava pareado)', () {
      expect(rotaInicial(temConfigQr: true, assistenteConcluido: false), RotaInicial.inicio);
      expect(rotaInicial(temConfigQr: true, assistenteConcluido: true), RotaInicial.inicio);
    });
    test('sem QR depois de concluir: só parear', () {
      expect(rotaInicial(temConfigQr: false, assistenteConcluido: true), RotaInicial.parear);
    });
  });
}
