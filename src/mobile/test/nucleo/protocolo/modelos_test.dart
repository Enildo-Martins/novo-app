import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Acao converte de e para o texto do protocolo', () {
    expect(Acao.values.map((a) => a.texto), ['desligar', 'reiniciar', 'abrir_steam', 'abrir_claude']);
    expect(Acao.deTexto('abrir_claude'), Acao.abrirClaude);
    expect(Acao.deTexto('formatar'), isNull);
  });

  test('Comando ida e volta', () {
    const c = Comando(id: 'a', ts: 5, acao: Acao.reiniciar);
    expect(c.toJson(), {'id': 'a', 'ts': 5, 'acao': 'reiniciar'});
    expect(Comando.tryParse(c.toJson()), c);
    expect(Comando.tryParse({'id': 'a', 'ts': 5, 'acao': 'x'}), isNull);
    expect(Comando.tryParse('x'), isNull);
  });

  test('Status com sensores nulos e disco', () {
    final s = StatusPc.tryParse({
      'id': 'a', 'ts': 1, 'cpuTempC': 52.5, 'gpuTempC': null, 'cpuUsoPct': 12, 'memUsoPct': 41.0,
      'discos': [{'nome': 'C:', 'livreGB': 120.4, 'totalGB': 476.3}],
    });
    expect(s?.gpuTempC, isNull);
    expect(s?.cpuUsoPct, 12.0);
    expect(s?.discos.single.nome, 'C:');
    expect(StatusPc.tryParse(s!.toJson()), s);
    expect(StatusPc.tryParse({'id': 'a'}), isNull);
  });

  test('Resposta com e sem mensagem', () {
    final r = Resposta.tryParse({
      'id': 'r', 'ts': 2, 'ref': 'c', 'acao': 'abrir_steam', 'resultado': 'erro', 'mensagem': 'falhou',
    });
    expect(r?.mensagem, 'falhou');
    expect(r?.toJson()['mensagem'], 'falhou');
    expect(Resposta.tryParse({'id': 'r', 'ts': 2, 'ref': 'c', 'acao': 'abrir_steam', 'resultado': 'ok'})?.mensagem, isNull);
    expect(Resposta.tryParse({'id': 'r', 'ts': 'x'}), isNull);
  });
}
