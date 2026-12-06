import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'chave.dart';

const _tamNonce = 12;
const _tamTag = 16;
final _aes = AesGcm.with256bits(nonceLength: _tamNonce);

void _exigirChave(List<int> chave) {
  if (chave.length != tamanhoChave) {
    throw ArgumentError.value(chave.length, 'chave', 'A chave deve ter $tamanhoChave bytes.');
  }
}

/// Cifra [textoClaro] no envelope do PROTOCOLO.md (AES-256-GCM, AAD = [topico]).
Future<String> selar(List<int> chave, String topico, String textoClaro) async {
  _exigirChave(chave);
  final caixa = await _aes.encrypt(
    utf8.encode(textoClaro),
    secretKey: SecretKey(chave),
    aad: utf8.encode(topico),
  );
  return jsonEncode({
    'v': 1,
    'n': base64.encode(caixa.nonce),
    'c': base64.encode([...caixa.cipherText, ...caixa.mac.bytes]),
  });
}

/// Abre o envelope; devolve null para qualquer entrada ruim (nunca lança, salvo chave com tamanho errado).
Future<String?> abrir(List<int> chave, String topico, String envelopeJson) async {
  _exigirChave(chave);
  try {
    final raiz = jsonDecode(envelopeJson);
    if (raiz is! Map || raiz['v'] != 1) return null;
    final n = raiz['n'];
    final c = raiz['c'];
    if (n is! String || c is! String) return null;
    final nonce = base64.decode(n);
    final cifrado = base64.decode(c);
    if (nonce.length != _tamNonce || cifrado.length < _tamTag) return null;
    final tam = cifrado.length - _tamTag;
    final claro = await _aes.decrypt(
      SecretBox(cifrado.sublist(0, tam), nonce: nonce, mac: Mac(cifrado.sublist(tam))),
      secretKey: SecretKey(chave),
      aad: utf8.encode(topico),
    );
    return utf8.decode(claro);
  } catch (_) {
    return null;
  }
}
