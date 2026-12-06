import 'dart:async';
import 'dart:convert';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class MensagemMqtt {
  const MensagemMqtt(this.topico, this.texto);
  final String topico;
  final String texto;
}

class ParametrosTransporte {
  const ParametrosTransporte({
    required this.host,
    required this.porta,
    required this.usuario,
    required this.senha,
    required this.clientId,
    this.tls = true,
    this.keepAlive = 30,
  });
  final String host;
  final int porta;
  final String usuario;
  final String senha;
  final String clientId;
  final bool tls;
  final int keepAlive;
}

/// Abstração da biblioteca MQTT, para testar sem rede.
abstract interface class TransporteMqtt {
  Stream<MensagemMqtt> get mensagens;

  /// Avisa quando uma conexão que estava de pé cai sem termos pedido
  /// (troca de rede, broker derrubou). Não dispara em [desconectar].
  Stream<void> get desconexoes;

  /// Lança se não conseguir conectar.
  Future<void> conectar(ParametrosTransporte p);
  void assinar(String topico, {int qos = 1});
  Future<void> publicar(String topico, String texto, {int qos = 1});
  Future<void> desconectar();
}

/// Implementação real com mqtt_client. Nunca aceita certificado inválido
/// (`onBadCertificate` fica sem definir, o que rejeita).
class TransporteMqttClient implements TransporteMqtt {
  MqttServerClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _sub;
  final _controle = StreamController<MensagemMqtt>.broadcast();
  final _quedas = StreamController<void>.broadcast();

  @override
  Stream<MensagemMqtt> get mensagens => _controle.stream;

  @override
  Stream<void> get desconexoes => _quedas.stream;

  @override
  Future<void> conectar(ParametrosTransporte p) async {
    await desconectar();
    final c = MqttServerClient.withPort(p.host, p.clientId, p.porta)
      ..secure = p.tls
      ..keepAlivePeriod = p.keepAlive
      ..autoReconnect = false
      ..logging(on: false)
      ..setProtocolV311()
      ..connectionMessage = MqttConnectMessage().withClientIdentifier(p.clientId).startClean();
    _client = c;
    final status = await c.connect(p.usuario, p.senha);
    if (status?.state != MqttConnectionState.connected) {
      c.disconnect();
      _client = null;
      throw StateError('Não foi possível conectar ao broker.');
    }
    // Só depois de conectar: falha na tentativa é tratada pelo `throw` acima.
    // Se este cliente já foi trocado/encerrado por nós, a queda é ignorada.
    c.onDisconnected = () {
      if (identical(_client, c)) _quedas.add(null);
    };
    _sub = c.updates?.listen((lista) {
      for (final m in lista) {
        final msg = m.payload;
        if (msg is! MqttPublishMessage) continue;
        try {
          _controle.add(MensagemMqtt(m.topic, utf8.decode(msg.payload.message)));
        } catch (_) {}
      }
    });
  }

  @override
  void assinar(String topico, {int qos = 1}) =>
      _client?.subscribe(topico, qos == 0 ? MqttQos.atMostOnce : MqttQos.atLeastOnce);

  @override
  Future<void> publicar(String topico, String texto, {int qos = 1}) async {
    final c = _client;
    if (c == null) throw StateError('Desconectado.');
    final b = MqttClientPayloadBuilder()..addUTF8String(texto);
    c.publishMessage(topico, qos == 0 ? MqttQos.atMostOnce : MqttQos.atLeastOnce, b.payload!);
  }

  @override
  Future<void> desconectar() async {
    await _sub?.cancel();
    _sub = null;
    final c = _client;
    _client = null; // antes do disconnect: o onDisconnected vê que fomos nós
    c?.disconnect();
  }
}
