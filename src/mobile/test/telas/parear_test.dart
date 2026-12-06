import 'dart:convert';

import 'package:controle_pc/servicos/mqtt/config_conexao.dart';
import 'package:controle_pc/telas/parear.dart';
import 'package:controle_pc/tema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('QR inválido mostra aviso; QR válido pareia', (t) async {
    void Function(String)? ler;
    ConfigConexao? salvo;
    await t.pumpWidget(MaterialApp(
      theme: temaEscuro,
      home: TelaParear(
        aoPareado: (c) async => salvo = c,
        construirLeitor: (aoLer) {
          ler = aoLer;
          return const SizedBox();
        },
      ),
    ));
    expect(find.textContaining('--mostrar-qr'), findsOneWidget);

    ler!('lixo');
    await t.pump();
    expect(find.text('QR inválido'), findsOneWidget);
    expect(salvo, isNull);

    ler!(jsonEncode({
      'v': 1,
      'host': 'x.emqxsl.com',
      'porta': 8883,
      'usuario': 'celular',
      'senha': 's',
      'pcId': '0123456789abcdef',
      'chave': base64.encode(List.filled(32, 7)),
    }));
    await t.pump();
    expect(salvo?.pcId, '0123456789abcdef');
  });
}
