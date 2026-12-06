import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:flutter_test/flutter_test.dart';

final agora = DateTime(2026, 1, 10, 14, 30, 0);

EntradasDoEstado entradas({
  bool internet = true,
  bool? tomadaOnline = true,
  double? consumo,
  double limite = 15,
  Duration? statusHa,
  bool? agenteOnline,
  Duration? ligarHa,
}) =>
    EntradasDoEstado(
      internetNoCelular: internet,
      tomadaOnline: tomadaOnline,
      consumoW: consumo,
      limiteDesligadoW: limite,
      ultimoStatusEm: statusHa == null ? null : agora.subtract(statusHa),
      agenteOnline: agenteOnline,
      ligarPedidoEm: ligarHa == null ? null : agora.subtract(ligarHa),
      agora: agora,
    );

void main() {
  group('prioridades', () {
    test('sem internet vence tudo', () {
      final r = calcularEstado(entradas(
          internet: false, tomadaOnline: false, consumo: 80, statusHa: const Duration(seconds: 5)));
      expect(r.estado, EstadoPc.semInternet);
      expect(r.texto, 'Sem internet no celular');
      expect(r.podeEnviarComandos, isFalse);
      expect(r.podeLigar, isFalse);
      expect(r.podeDesligarOuReiniciar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
      expect(r.mostrarMetricas, isFalse);
    });

    test('tomada sem conexão (R8)', () {
      final r = calcularEstado(entradas(tomadaOnline: false, consumo: 0));
      expect(r.estado, EstadoPc.tomadaSemConexao);
      expect(r.texto, 'Tomada sem conexão');
      expect(r.podeLigar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
      expect(r.podeEnviarComandos, isTrue);
      expect(r.avisoTomada, isFalse);
    });

    test('tomada sem conexão mas agente respondendo: ligado com aviso', () {
      final r = calcularEstado(entradas(
          tomadaOnline: false, statusHa: const Duration(seconds: 10)));
      expect(r.estado, EstadoPc.ligado);
      expect(r.avisoTomada, isTrue);
      expect(r.podeLigar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
      expect(r.podeDesligarOuReiniciar, isTrue);
      expect(r.mostrarMetricas, isTrue);
    });

    test('tomadaOnline null (ainda não lida) não é tomada sem conexão', () {
      final r = calcularEstado(entradas(tomadaOnline: null, consumo: 2));
      expect(r.estado, EstadoPc.desligado);
    });
  });

  group('ligado (R4)', () {
    test('agente respondendo há 60 s ainda é ligado', () {
      final r = calcularEstado(
          entradas(consumo: 80, statusHa: const Duration(seconds: 60)));
      expect(r.estado, EstadoPc.ligado);
      expect(r.texto, 'Ligado');
      expect(r.podeLigar, isFalse);
      expect(r.podeDesligarOuReiniciar, isTrue);
      expect(r.podeForcarReinicio, isFalse);
      expect(r.mostrarMetricas, isTrue);
      expect(r.avisoTomada, isFalse);
    });

    test('agenteOnline=false com status de 30 s continua ligado', () {
      final r = calcularEstado(entradas(
          agenteOnline: false, statusHa: const Duration(seconds: 30)));
      expect(r.estado, EstadoPc.ligado);
    });

    test('agenteOnline=true com status velho não decide sozinho', () {
      final r = calcularEstado(entradas(
          agenteOnline: true, consumo: 2, statusHa: const Duration(seconds: 200)));
      expect(r.estado, EstadoPc.desligado);
    });

    test('ligado mesmo após Ligar pedido (R2)', () {
      final r = calcularEstado(entradas(
          consumo: 90,
          ligarHa: const Duration(minutes: 1),
          statusHa: const Duration(seconds: 3)));
      expect(r.estado, EstadoPc.ligado);
    });
  });

  group('desligado', () {
    test('consumo abaixo do limite', () {
      final r = calcularEstado(entradas(consumo: 14.9));
      expect(r.estado, EstadoPc.desligado);
      expect(r.texto, 'Desligado');
      expect(r.podeLigar, isTrue);
      expect(r.podeDesligarOuReiniciar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
      expect(r.mostrarMetricas, isFalse);
    });

    test('consumo igual ao limite já é "alto"', () {
      final r = calcularEstado(entradas(consumo: 15));
      expect(r.estado, EstadoPc.travado);
    });

    test('status velho com consumo baixo é desligado, não sem contato', () {
      final r = calcularEstado(
          entradas(consumo: 1, statusHa: const Duration(minutes: 10)));
      expect(r.estado, EstadoPc.desligado);
    });
  });

  group('ligando e não respondeu (R2, R3)', () {
    test('ligando dentro de 3 min', () {
      final r = calcularEstado(
          entradas(consumo: 70, ligarHa: const Duration(minutes: 3)));
      expect(r.estado, EstadoPc.ligando);
      expect(r.texto, 'Ligando…');
      expect(r.podeLigar, isFalse);
      expect(r.podeDesligarOuReiniciar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
    });

    test('3 min e 1 s: não respondeu, com consumo', () {
      final r = calcularEstado(entradas(
          consumo: 85, ligarHa: const Duration(minutes: 3, seconds: 1)));
      expect(r.estado, EstadoPc.naoRespondeu);
      expect(r.texto, 'O PC não respondeu — consumo 85 W');
      expect(r.podeLigar, isFalse);
      expect(r.podeForcarReinicio, isTrue);
      expect(r.podeDesligarOuReiniciar, isFalse);
    });

    test('consumo fracionário é arredondado', () {
      final r = calcularEstado(entradas(
          consumo: 84.6, ligarHa: const Duration(minutes: 5)));
      expect(r.texto, 'O PC não respondeu — consumo 85 W');
    });

    test('ligar pedido mas consumo baixo continua desligado', () {
      final r = calcularEstado(
          entradas(consumo: 2, ligarHa: const Duration(minutes: 1)));
      expect(r.estado, EstadoPc.desligado);
    });
  });

  group('travado e sem contato (R6, R7, R12)', () {
    test('consumo alto, nunca houve status, sem Ligar: travado', () {
      final r = calcularEstado(entradas(consumo: 60));
      expect(r.estado, EstadoPc.travado);
      expect(r.texto, 'Travado?');
      expect(r.podeForcarReinicio, isTrue);
      expect(r.podeLigar, isFalse);
      expect(r.podeDesligarOuReiniciar, isFalse);
    });

    test('consumo alto, último status há 3 min 1 s: travado', () {
      final r = calcularEstado(entradas(
          consumo: 60, statusHa: const Duration(minutes: 3, seconds: 1)));
      expect(r.estado, EstadoPc.travado);
    });

    test('61 s sem status e consumo alto: sem contato com HH:MM', () {
      final r = calcularEstado(entradas(
          consumo: 60, statusHa: const Duration(seconds: 61)));
      expect(r.estado, EstadoPc.semContato);
      expect(r.texto, 'Sem contato desde 14:28');
      expect(r.mostrarMetricas, isFalse);
      expect(r.podeLigar, isFalse);
      expect(r.podeForcarReinicio, isFalse);
    });

    test('consumo desconhecido e status velho: sem contato', () {
      final r = calcularEstado(
          entradas(statusHa: const Duration(minutes: 2)));
      expect(r.estado, EstadoPc.semContato);
      expect(r.texto, 'Sem contato desde 14:28');
    });

    test('HH:MM com zero à esquerda', () {
      final e = EntradasDoEstado(
        internetNoCelular: true,
        tomadaOnline: true,
        consumoW: null,
        limiteDesligadoW: 15,
        ultimoStatusEm: DateTime(2026, 1, 10, 7, 5, 59),
        agenteOnline: null,
        ligarPedidoEm: null,
        agora: DateTime(2026, 1, 10, 7, 7, 0),
      );
      expect(calcularEstado(e).texto, 'Sem contato desde 07:05');
    });
  });

  test('sem nenhum dado: desconhecido, nada habilitado', () {
    final r = calcularEstado(entradas());
    expect(r.estado, EstadoPc.desconhecido);
    expect(r.podeLigar, isFalse);
    expect(r.podeForcarReinicio, isFalse);
    expect(r.podeEnviarComandos, isTrue);
  });
}
