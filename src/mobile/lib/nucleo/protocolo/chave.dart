import 'dart:convert';
import 'dart:math';

const tamanhoChave = 32;

/// Gera uma chave aleatória de 32 bytes (AES-256).
List<int> gerarChave() {
  final r = Random.secure();
  return List<int>.generate(tamanhoChave, (_) => r.nextInt(256));
}

String chaveParaBase64(List<int> chave) => base64.encode(chave);

/// Lança [FormatException] se o texto não for base64 de 32 bytes.
List<int> chaveDeBase64(String texto) {
  final bytes = base64.decode(texto);
  if (bytes.length != tamanhoChave) {
    throw FormatException('A chave deve ter $tamanhoChave bytes.');
  }
  return bytes;
}
