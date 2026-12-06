import 'package:controle_pc/nucleo/protocolo/envelope.dart';
import 'package:controle_pc/nucleo/protocolo/modelos.dart';
import 'package:controle_pc/nucleo/protocolo/validador_respostas.dart';
import 'package:flutter_test/flutter_test.dart';

const topResp = 'controlepc/0123456789abcdef/resp';
const topStatus = 'controlepc/0123456789abcdef/status';

void main() {
  final chave = List<int>.generate(32, (i) => 255 - i);
  var agora = DateTime.utc(2025, 12, 6, 12);
  late ValidadorRespostas v;

  setUp(() {
    agora = DateTime.utc(2025, 12, 6, 12);
    v = ValidadorRespostas(chave, topicoResp: topResp, topicoStatus: topStatus, agora: () => agora);
  });

  Future<String> resp({String ref = 'c1', DateTime? ts}) => selar(
      chave,
      topResp,
      Resposta(id: 'r', ts: (ts ?? agora).millisecondsSinceEpoch, ref: ref, acao: Acao.abrirSteam, resultado: 'ok')
          .toJsonTexto());

  Future<String> status(DateTime ts) => selar(
      chave,
      topStatus,
      StatusPc(id: 's', ts: ts.millisecondsSinceEpoch, cpuTempC: null, gpuTempC: 40, cpuUsoPct: 1, memUsoPct: 2,
          discos: const [Disco(nome: 'C:', livreGB: 1, totalGB: 2)]).toJsonTexto());

  test('aceita resposta válida', () async {
    v.registrarEnvio('c1');
    final r = await v.validarResposta(await resp());
    expect(r?.ref, 'c1');
    expect(r?.acao, Acao.abrirSteam);
  });

  test('recusa a mesma resposta pela segunda vez', () async {
    v.registrarEnvio('c1');
    final env = await resp();
    expect(await v.validarResposta(env), isNotNull);
    expect(await v.validarResposta(env), isNull);
  });

  test('recusa ref desconhecida', () async {
    v.registrarEnvio('outro');
    expect(await v.validarResposta(await resp()), isNull);
  });

  test('recusa ts fora de 60 s e aceita no limite', () async {
    v.registrarEnvio('c1');
    expect(await v.validarResposta(await resp(ts: agora.subtract(const Duration(seconds: 61)))), isNull);
    expect(await v.validarResposta(await resp(ts: agora.add(const Duration(seconds: 61)))), isNull);
    expect(await v.validarResposta(await resp(ts: agora.subtract(const Duration(seconds: 60)))), isNotNull);
  });

  test('esquece ids enviados após 5 min', () async {
    v.registrarEnvio('c1');
    final env = await resp(ts: agora.add(const Duration(minutes: 6)));
    agora = agora.add(const Duration(minutes: 6));
    expect(await v.validarResposta(env), isNull);
  });

  test('recusa envelope inválido e tópico trocado', () async {
    v.registrarEnvio('c1');
    expect(await v.validarResposta('lixo'), isNull);
    expect(await v.validarResposta(await selar(chave, topStatus, '{}')), isNull);
  });

  test('status de 1 h é aceito como primeiro; mais antigo que o último é ignorado', () async {
    final s1 = await v.validarStatus(await status(agora.subtract(const Duration(hours: 1))));
    expect(s1, isNotNull);
    expect(await v.validarStatus(await status(agora.subtract(const Duration(hours: 2)))), isNull);
    expect(await v.validarStatus(await status(agora)), isNotNull);
    expect(v.ultimoStatus?.ts, agora.millisecondsSinceEpoch);
  });
}
