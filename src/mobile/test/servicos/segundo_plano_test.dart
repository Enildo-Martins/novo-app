import 'dart:async';

import 'package:controle_pc/servicos/segundo_plano.dart';
import 'package:flutter_test/flutter_test.dart';

class _Servico implements ServicoPrimeiroPlano {
  int iniciou = 0;
  int parou = 0;
  @override
  Future<bool> iniciar({required String titulo, required String texto}) async {
    iniciou++;
    return true;
  }

  @override
  Future<void> parar() async => parou++;
}

class _Notificador implements NotificadorFinal {
  final List<(String, String?)> mostradas = [];
  @override
  Future<void> mostrar({required String titulo, String? texto}) async =>
      mostradas.add((titulo, texto));
}

class _TimerFalso implements Timer {
  _TimerFalso(this.acao);
  final void Function() acao;
  bool ativo = true;
  @override
  void cancel() => ativo = false;
  @override
  bool get isActive => ativo;
  @override
  int get tick => 0;
}

void main() {
  late _Servico servico;
  late _Notificador notificador;
  late SegundoPlano sp;
  late DateTime agora;
  late List<_TimerFalso> timers;
  late int desconexoes;

  setUp(() {
    servico = _Servico();
    notificador = _Notificador();
    agora = DateTime(2026, 1, 1, 12);
    timers = [];
    desconexoes = 0;
    sp = SegundoPlano(
      servico: servico,
      notificador: notificador,
      agora: () => agora,
      criarTimer: (d, acao) {
        final t = _TimerFalso(acao);
        timers.add(t);
        return t;
      },
      aoEncerrarEmSegundoPlano: () => desconexoes++,
    );
  });

  test('sem ação em andamento não inicia nada', () async {
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    expect(servico.iniciou, 0);
    expect(timers, isEmpty);
    expect(sp.acompanhando, isFalse);
    sp.concluir();
    expect(notificador.mostradas, isEmpty);
  });

  test('ação em andamento + segundo plano inicia o serviço', () async {
    sp.iniciarAcao();
    expect(servico.iniciou, 0); // ainda na tela
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    expect(servico.iniciou, 1);
    expect(timers.single.ativo, isTrue);
  });

  test('conclusão para o serviço e notifica com o texto do modo', () async {
    sp.iniciarAcao(textoPronto: 'PC pronto — Steam aberta');
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    sp.concluir();
    await Future<void>.delayed(Duration.zero);
    expect(servico.parou, 1);
    expect(timers.single.ativo, isFalse);
    expect(notificador.mostradas.single.$1, 'PC pronto — Steam aberta');
    expect(desconexoes, 1);
    expect(sp.acompanhando, isFalse);
  });

  test('Ligar simples notifica "PC pronto"', () async {
    sp.iniciarAcao();
    sp.foiParaSegundoPlano();
    sp.concluir();
    expect(notificador.mostradas.single.$1, 'PC pronto');
  });

  test('erro notifica o erro e para', () async {
    sp.iniciarAcao();
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    sp.falhar('Tomada sem conexão.');
    await Future<void>.delayed(Duration.zero);
    expect(servico.parou, 1);
    expect(notificador.mostradas.single.$2, 'Tomada sem conexão.');
    expect(desconexoes, 1);
  });

  test('limite de 5 min para o serviço e avisa', () async {
    sp.iniciarAcao();
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    timers.single.acao();
    await Future<void>.delayed(Duration.zero);
    expect(servico.parou, 1);
    expect(notificador.mostradas.single.$1, 'Acompanhamento encerrado');
    expect(sp.acompanhando, isFalse);
    expect(desconexoes, 1);
  });

  test(
    'voltar ao primeiro plano para o serviço e não notifica depois',
    () async {
      sp.iniciarAcao();
      sp.foiParaSegundoPlano();
      await Future<void>.delayed(Duration.zero);
      sp.voltouAoPrimeiroPlano();
      await Future<void>.delayed(Duration.zero);
      expect(servico.parou, 1);
      expect(timers.single.ativo, isFalse);
      expect(sp.acompanhando, isTrue); // segue normal na tela
      sp.concluir();
      expect(notificador.mostradas, isEmpty);
      expect(desconexoes, 0); // na tela: a conexão fica
    },
  );

  test('sair de novo depois do limite não reinicia o serviço', () async {
    sp.iniciarAcao();
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    sp.voltouAoPrimeiroPlano();
    agora = agora.add(const Duration(minutes: 6));
    sp.foiParaSegundoPlano();
    await Future<void>.delayed(Duration.zero);
    expect(servico.iniciou, 1);
    expect(sp.acompanhando, isFalse);
    expect(desconexoes, 1);
  });

  test('concluir na tela, sem ter saído, não notifica', () async {
    sp.iniciarAcao();
    sp.concluir();
    expect(notificador.mostradas, isEmpty);
    expect(servico.iniciou, 0);
  });
}
