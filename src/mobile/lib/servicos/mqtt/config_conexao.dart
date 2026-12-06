import 'dart:convert';

import '../../nucleo/protocolo/chave.dart';

final _hex16 = RegExp(r'^[0-9a-f]{16}$');

/// Dados do pareamento (JSON do QR, ver docs/PROTOCOLO.md).
class ConfigConexao {
  const ConfigConexao({
    required this.host,
    required this.porta,
    required this.usuario,
    required this.senha,
    required this.pcId,
    required this.chave,
  });

  final String host;
  final int porta;
  final String usuario;
  final String senha;
  final String pcId;
  final List<int> chave;

  String get prefixo => 'controlepc/$pcId';

  /// Lê o JSON do QR. Devolve null se qualquer campo for inválido.
  static ConfigConexao? fromJsonDoQr(String texto) {
    try {
      final j = jsonDecode(texto);
      if (j is! Map || j['v'] != 1) return null;
      final host = j['host'], usuario = j['usuario'], senha = j['senha'];
      final porta = j['porta'], pcId = j['pcId'], chaveB64 = j['chave'];
      if (host is! String || host.isEmpty) return null;
      if (usuario is! String || usuario.isEmpty) return null;
      if (senha is! String || senha.isEmpty) return null;
      if (porta is! int || porta < 1 || porta > 65535) return null;
      if (pcId is! String || !_hex16.hasMatch(pcId)) return null;
      if (chaveB64 is! String) return null;
      final chave = base64.decode(chaveB64);
      if (chave.length != tamanhoChave) return null;
      return ConfigConexao(
        host: host, porta: porta, usuario: usuario, senha: senha, pcId: pcId, chave: chave,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'ConfigConexao(host: $host, porta: $porta, usuario: $usuario, pcId: $pcId)';
}
