import 'dart:convert';
import 'dart:io';

import 'package:controle_pc/nucleo/protocolo/chave.dart';
import 'package:controle_pc/nucleo/protocolo/envelope.dart';
import 'package:flutter_test/flutter_test.dart';

const topico = 'controlepc/0123456789abcdef/cmd';

void main() {
  final chave = List<int>.generate(32, (i) => i);

  test('selar e abrir devolvem o texto original', () async {
    final env = await selar(chave, topico, 'olá {"a":1}');
    expect(await abrir(chave, topico, env), 'olá {"a":1}');
  });

  test('chave errada, topico diferente e byte alterado dão null', () async {
    final env = await selar(chave, topico, 'x');
    expect(await abrir(List<int>.filled(32, 7), topico, env), isNull);
    expect(await abrir(chave, 'controlepc/0123456789abcdef/resp', env), isNull);
    final m = jsonDecode(env) as Map<String, dynamic>;
    final c = base64.decode(m['c'] as String);
    c[0] ^= 1;
    m['c'] = base64.encode(c);
    expect(await abrir(chave, topico, jsonEncode(m)), isNull);
  });

  test('v=2, JSON, base64 e nonce inválidos dão null sem lançar', () async {
    final m = jsonDecode(await selar(chave, topico, 'x')) as Map<String, dynamic>;
    expect(await abrir(chave, topico, jsonEncode({...m, 'v': 2})), isNull);
    expect(await abrir(chave, topico, 'não é json'), isNull);
    expect(await abrir(chave, topico, '[1,2]'), isNull);
    expect(await abrir(chave, topico, '{}'), isNull);
    expect(await abrir(chave, topico, jsonEncode({...m, 'c': '%%%'})), isNull);
    expect(await abrir(chave, topico, jsonEncode({...m, 'n': '%%%'})), isNull);
    expect(await abrir(chave, topico, jsonEncode({...m, 'n': base64.encode([1, 2, 3])})), isNull);
    expect(await abrir(chave, topico, jsonEncode({...m, 'c': base64.encode([1, 2])})), isNull);
    expect(await abrir(chave, topico, jsonEncode({...m, 'c': 5})), isNull);
  });

  test('dois selos do mesmo texto são diferentes', () async {
    expect(await selar(chave, topico, 'x'), isNot(await selar(chave, topico, 'x')));
  });

  test('chave com tamanho errado lança ArgumentError', () async {
    expect(() => selar([1, 2], topico, 'x'), throwsArgumentError);
    expect(() => abrir([1, 2], topico, '{}'), throwsArgumentError);
  });

  test('chave: gerar, base64 de ida e volta', () {
    final k = gerarChave();
    expect(k.length, 32);
    expect(chaveDeBase64(chaveParaBase64(k)), k);
    expect(gerarChave(), isNot(k));
    expect(() => chaveDeBase64('AAAA'), throwsFormatException);
  });

  test('vetores do .NET abrem no Dart', () async {
    for (final nome in ['vetores.json', 'vetores_dart.json']) {
      final arq = File('test/nucleo/protocolo/$nome');
      if (!arq.existsSync()) continue;
      final lista = jsonDecode(arq.readAsStringSync()) as List;
      expect(lista, isNotEmpty);
      for (final v in lista.cast<Map<String, dynamic>>()) {
        final texto = await abrir(
            chaveDeBase64(v['chave'] as String), v['topico'] as String, v['envelope'] as String);
        expect(texto, v['texto'], reason: nome);
      }
    }
  });
}
