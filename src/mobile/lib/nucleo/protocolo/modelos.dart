import 'dart:convert';

/// Ações permitidas (R18) e seu texto no protocolo.
enum Acao {
  desligar('desligar'),
  reiniciar('reiniciar'),
  abrirSteam('abrir_steam'),
  abrirClaude('abrir_claude');

  const Acao(this.texto);
  final String texto;

  static Acao? deTexto(Object? texto) {
    for (final a in values) {
      if (a.texto == texto) return a;
    }
    return null;
  }
}

bool _igual(List<Disco> a, List<Disco> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String? _txt(Object? v) => v is String && v.isNotEmpty ? v : null;
int? _int(Object? v) => v is int ? v : (v is double && v == v.truncateToDouble() ? v.toInt() : null);
double? _num(Object? v) => v is num ? v.toDouble() : null;

class Disco {
  const Disco({required this.nome, required this.livreGB, required this.totalGB});
  final String nome;
  final double livreGB;
  final double totalGB;

  static Disco? tryParse(Object? j) {
    if (j is! Map) return null;
    final nome = j['nome'], livre = _num(j['livreGB']), total = _num(j['totalGB']);
    if (nome is! String || livre == null || total == null) return null;
    return Disco(nome: nome, livreGB: livre, totalGB: total);
  }

  Map<String, dynamic> toJson() => {'nome': nome, 'livreGB': livreGB, 'totalGB': totalGB};

  @override
  bool operator ==(Object other) =>
      other is Disco && other.nome == nome && other.livreGB == livreGB && other.totalGB == totalGB;
  @override
  int get hashCode => Object.hash(nome, livreGB, totalGB);
}

class StatusPc {
  const StatusPc({
    required this.id,
    required this.ts,
    required this.cpuTempC,
    required this.gpuTempC,
    required this.cpuUsoPct,
    required this.memUsoPct,
    required this.discos,
  });
  final String id;
  final int ts;
  final double? cpuTempC;
  final double? gpuTempC;
  final double cpuUsoPct;
  final double memUsoPct;
  final List<Disco> discos;

  static StatusPc? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = _txt(j['id']), ts = _int(j['ts']), cpu = _num(j['cpuUsoPct']), mem = _num(j['memUsoPct']);
    final brutos = j['discos'];
    if (id == null || ts == null || cpu == null || mem == null || brutos is! List) return null;
    final discos = <Disco>[];
    for (final b in brutos) {
      final d = Disco.tryParse(b);
      if (d == null) return null;
      discos.add(d);
    }
    return StatusPc(
      id: id, ts: ts, cpuTempC: _num(j['cpuTempC']), gpuTempC: _num(j['gpuTempC']),
      cpuUsoPct: cpu, memUsoPct: mem, discos: List.unmodifiable(discos),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'ts': ts, 'cpuTempC': cpuTempC, 'gpuTempC': gpuTempC,
        'cpuUsoPct': cpuUsoPct, 'memUsoPct': memUsoPct, 'discos': [for (final d in discos) d.toJson()],
      };
  String toJsonTexto() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is StatusPc && other.id == id && other.ts == ts && other.cpuTempC == cpuTempC && other.gpuTempC == gpuTempC &&
      other.cpuUsoPct == cpuUsoPct && other.memUsoPct == memUsoPct && _igual(other.discos, discos);
  @override
  int get hashCode => Object.hash(id, ts, cpuTempC, gpuTempC, cpuUsoPct, memUsoPct, Object.hashAll(discos));
}

class Comando {
  const Comando({required this.id, required this.ts, required this.acao});
  final String id;
  final int ts;
  final Acao acao;

  static Comando? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = _txt(j['id']), ts = _int(j['ts']), acao = Acao.deTexto(j['acao']);
    if (id == null || ts == null || acao == null) return null;
    return Comando(id: id, ts: ts, acao: acao);
  }

  Map<String, dynamic> toJson() => {'id': id, 'ts': ts, 'acao': acao.texto};
  String toJsonTexto() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) => other is Comando && other.id == id && other.ts == ts && other.acao == acao;
  @override
  int get hashCode => Object.hash(id, ts, acao);
}

class Resposta {
  const Resposta({
    required this.id,
    required this.ts,
    required this.ref,
    required this.acao,
    required this.resultado,
    this.mensagem,
  });
  final String id;
  final int ts;
  final String ref;
  final Acao acao;

  /// `ok`, `ja_aberto` ou `erro`.
  final String resultado;
  final String? mensagem;

  static Resposta? tryParse(Object? j) {
    if (j is! Map) return null;
    final id = _txt(j['id']), ts = _int(j['ts']), ref = _txt(j['ref']);
    final acao = Acao.deTexto(j['acao']), resultado = _txt(j['resultado']);
    if (id == null || ts == null || ref == null || acao == null || resultado == null) return null;
    final m = j['mensagem'];
    return Resposta(
        id: id, ts: ts, ref: ref, acao: acao, resultado: resultado, mensagem: m is String ? m : null);
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'ts': ts, 'ref': ref, 'acao': acao.texto, 'resultado': resultado,
        if (mensagem != null) 'mensagem': mensagem,
      };
  String toJsonTexto() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is Resposta && other.id == id && other.ts == ts && other.ref == ref && other.acao == acao &&
      other.resultado == resultado && other.mensagem == mensagem;
  @override
  int get hashCode => Object.hash(id, ts, ref, acao, resultado, mensagem);
}
