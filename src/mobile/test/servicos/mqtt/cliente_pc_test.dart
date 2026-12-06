import 'dart:async';
import 'dart:convert';

import 'package:controle_pc/nucleo/protocolo/envelope.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:controle_pc/servicos/conectividade.dart';
import 'package:controle_pc/servicos/mqtt/ciclo_de_vida.dart';
import 'package:controle_pc/servicos/mqtt/cliente_pc.dart';
import 'package:controle_pc/servicos/mqtt/config_conexao.dart';
import 'package:controle_pc/servicos/mqtt/transporte_mqtt.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class FalsoTransporte implements TransporteMqtt {
  final _ctl = StreamController<MensagemMqtt>.broadcast();
  ParametrosTransporte? params;
  final assinados = <String>[];
  final publicados = <MensagemMqtt>[];
  int desconexoes = 0;

  @override
  Stream<MensagemMqtt> get mensagens => _ctl.stream;
  @override
  Future<void> conectar(ParametrosTransporte p) async => params = p;
  @override
  void assinar(String topico, {int qos = 1}) => assinados.add(topico);
  @override
  Future<void> publicar(String topico, String texto, {int qos = 1}) async =>
      publicados.add(MensagemMqtt(topico, texto));
  @override
  Future<void> desconectar() async => desconexoes++;
  void chega(String t, String x) => _ctl.add(MensagemMqtt(t, x));
}

class FalsaConectividade implements Conectividade {
  @override
  bool temInternet = true;
  @override
  Stream<bool> get alteracoes => const Stream.empty();
}

const _agora = 1765030000000;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final chave = List<int>.generate(32, (i) => i);
  final config = ConfigConexao(
    host: 'h.example', porta: 8883, usuario: 'celular', senha: 'segredo',
    pcId: '0123456789abcdef', chave: chave,
  );
  late FalsoTransporte tr;
  late FalsaConectividade net;
  late ClientePc c;

  Future<String> statusSelado(int ts, {List<int>? k}) => selar(
        k ?? chave, c.topicoStatus,
        jsonEncode({'id': 'x', 'ts': ts, 'cpuTempC': 50, 'gpuTempC': null, 'cpuUsoPct': 10, 'memUsoPct': 20, 'discos': []}),
      );
  Future<String> respSelada(String ref) => selar(
        chave, c.topicoResp,
        jsonEncode({'id': 'r', 'ts': _agora, 'ref': ref, 'acao': 'abrir_steam', 'resultado': 'ok'}),
      );
  Future<void> espera() => Future.delayed(const Duration(milliseconds: 50));

  setUp(() async {
    tr = FalsoTransporte();
    net = FalsaConectividade();
    c = ClientePc(
      config: config, transporte: tr, conectividade: net,
      agora: () => DateTime.fromMillisecondsSinceEpoch(_agora),
    );
    await c.conectar();
  });

  test('conectar usa TLS, clientId esperado e assina os 3 tópicos', () {
    expect(tr.params!.tls, isTrue);
    expect(tr.params!.porta, 8883);
    expect(tr.params!.keepAlive, 30);
    expect(tr.params!.clientId, startsWith('celular-0123456789abcdef-'));
    expect(tr.assinados, [c.topicoOnline, c.topicoStatus, c.topicoResp]);
    expect(c.conectado, isTrue);
  });

  test('online on/off atualiza agenteOnline', () async {
    tr.chega(c.topicoOnline, 'on');
    await espera();
    expect(c.agenteOnline, isTrue);
  });

  test('status válido atualiza; inválido ou de outra chave é ignorado', () async {
    tr.chega(c.topicoStatus, await statusSelado(_agora, k: List.filled(32, 9)));
    tr.chega(c.topicoStatus, 'lixo');
    await espera();
    expect(c.ultimoStatus, isNull);
    tr.chega(c.topicoStatus, await statusSelado(_agora));
    await espera();
    expect(c.ultimoStatus!.ts, _agora);
  });

  test('enviar publica envelope selado no tópico cmd', () async {
    final id = await c.enviar(Acao.abrirSteam);
    expect(tr.publicados.single.topico, c.topicoCmd);
    final claro = await abrir(chave, c.topicoCmd, tr.publicados.single.texto);
    final j = jsonDecode(claro!);
    expect(j['acao'], 'abrir_steam');
    expect(j['id'], id);
    expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });

  test('resposta válida completa aguardarResposta', () async {
    final id = await c.enviar(Acao.abrirSteam);
    final f = c.aguardarResposta(id, const Duration(seconds: 2));
    tr.chega(c.topicoResp, await respSelada(id));
    final r = await f;
    expect(r!.ref, id);
    expect(r.resultado, 'ok');
  });

  test('resposta com ref desconhecida é ignorada; aguardarResposta expira em null', () async {
    final id = await c.enviar(Acao.abrirSteam);
    final f = c.aguardarResposta(id, const Duration(milliseconds: 200));
    tr.chega(c.topicoResp, await respSelada('outro-id'));
    expect(await f, isNull);
  });

  test('sem internet: enviar lança e nada é publicado', () async {
    net.temInternet = false;
    await expectLater(c.enviar(Acao.desligar), throwsA(isA<SemInternetException>()));
    expect(tr.publicados, isEmpty);
  });

  test('desconectado: enviar lança', () async {
    await c.desconectar();
    await expectLater(c.enviar(Acao.desligar), throwsA(isA<DesconectadoException>()));
  });

  test('ciclo de vida: paused desconecta, resumed conecta', () async {
    final ciclo = ConexaoPorPrimeiroPlano(c, estadoInicial: AppLifecycleState.paused);
    final antes = tr.desconexoes;
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await espera();
    expect(tr.desconexoes, greaterThan(antes));
    expect(c.conectado, isFalse);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    WidgetsBinding.instance.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await espera();
    expect(c.conectado, isTrue);
    ciclo.dispose();
  });

  group('ConfigConexao.fromJsonDoQr', () {
    String qr({int v = 1, List<int>? k, String pcId = '0123456789abcdef'}) => jsonEncode({
          'v': v, 'host': 'x.s1.eu.hivemq.cloud', 'porta': 8883, 'usuario': 'celular', 'senha': 's',
          'pcId': pcId, 'chave': base64.encode(k ?? chave),
        });
    test('aceita o formato do protocolo', () {
      final cfg = ConfigConexao.fromJsonDoQr(qr())!;
      expect(cfg.porta, 8883);
      expect(cfg.chave, chave);
      expect(cfg.toString(), isNot(contains('senha')));
      expect(cfg.toString(), isNot(contains('segredo')));
    });
    test('recusa chave curta, v=2, pcId ruim e lixo', () {
      expect(ConfigConexao.fromJsonDoQr(qr(k: [1, 2, 3])), isNull);
      expect(ConfigConexao.fromJsonDoQr(qr(v: 2)), isNull);
      expect(ConfigConexao.fromJsonDoQr(qr(pcId: 'xyz')), isNull);
      expect(ConfigConexao.fromJsonDoQr('não é json'), isNull);
    });
  });
}
