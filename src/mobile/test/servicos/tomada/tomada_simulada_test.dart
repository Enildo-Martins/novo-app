import 'package:controle_pc/nucleo/estado/estado_pc.dart';
import 'package:controle_pc/nucleo/tomada/leitura_tomada.dart';
import 'package:controle_pc/servicos/tomada/tomada_simulada.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime agora;
  late TomadaSimulada tomada;

  setUp(() {
    agora = DateTime(2026, 1, 1, 12);
    tomada = TomadaSimulada(agora: () => agora);
  });

  test('ligar: consumo alto só depois do atraso de boot', () async {
    await tomada.ligar();
    expect((await tomada.ler()).consumoW, 0.5);
    agora = agora.add(const Duration(seconds: 3));
    final l = await tomada.ler();
    expect(l.online, isTrue);
    expect(l.ligada, isTrue);
    expect(l.consumoW, 85);
  });

  test('desligar: consumo volta a ~0,5 W', () async {
    await tomada.ligar();
    agora = agora.add(const Duration(seconds: 10));
    await tomada.desligar();
    final l = await tomada.ler();
    expect(l.ligada, isFalse);
    expect(l.consumoW, 0.5);
    expect(await tomada.estaLigada(), isFalse);
  });

  test('offline: ler devolve online:false e ligar lança', () async {
    tomada.definirOnline(false);
    final l = await tomada.ler();
    expect(l.online, isFalse);
    expect(l.consumoW, isNull);
    expect(tomada.ligar(), throwsA(isA<TomadaSemConexao>()));
    expect(tomada.desligar(), throwsA(isA<TomadaSemConexao>()));
    expect(tomada.estaLigada(), throwsA(isA<TomadaSemConexao>()));
  });

  test('consumo manual sobrepõe a simulação', () async {
    await tomada.ligar();
    agora = agora.add(const Duration(seconds: 5));
    tomada.definirConsumoManual(40);
    expect((await tomada.ler()).consumoW, 40);
    tomada.definirConsumoManual(null);
    expect((await tomada.ler()).consumoW, 85);
  });

  test('PC desligando sozinho: consumo cai mesmo ligada', () async {
    await tomada.ligar();
    agora = agora.add(const Duration(seconds: 5));
    tomada.simularPcDesligandoSozinho();
    final l = await tomada.ler();
    expect(l.ligada, isTrue);
    expect(l.consumoW, 0.5);
  });

  test('notifica ouvintes ao mudar', () async {
    var n = 0;
    tomada.addListener(() => n++);
    await tomada.ligar();
    tomada.definirOnline(false);
    expect(n, 2);
  });

  EntradasDoEstado entradas(LeituraTomada l) => EntradasDoEstado(
        internetNoCelular: true,
        tomadaOnline: l.online,
        consumoW: l.consumoW,
        limiteDesligadoW: 5,
        ultimoStatusEm: null,
        agenteOnline: null,
        ligarPedidoEm: null,
        agora: l.lidaEm,
      );

  test('integra com calcularEstado: desligado, offline e consumo alto', () async {
    var r = calcularEstado(entradas(await tomada.ler()));
    expect(r.estado, EstadoPc.desligado);

    tomada.definirOnline(false);
    r = calcularEstado(entradas(await tomada.ler()));
    expect(r.estado, EstadoPc.tomadaSemConexao);

    tomada.definirOnline(true);
    await tomada.ligar();
    agora = agora.add(const Duration(seconds: 4));
    final alta = await tomada.ler();
    expect(alta.consumoW, greaterThan(5));
    r = calcularEstado(entradas(alta));
    expect(r.estado, isNot(EstadoPc.desligado));
  });
}
