import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../nucleo/estado/estado_pc.dart';
import '../tema.dart';
import 'inicio_controlador.dart';

const _corSemContato = Color(0xFF8E7CC3);

String _palavra(EstadoPc e) => switch (e) {
      EstadoPc.desligado => 'Desligado',
      EstadoPc.ligando => 'Ligando',
      EstadoPc.ligado => 'Ligado',
      EstadoPc.travado => 'Travado?',
      EstadoPc.semContato => 'Sem contato',
      EstadoPc.tomadaSemConexao => 'Sem tomada',
      EstadoPc.semInternet => 'Sem internet',
      EstadoPc.naoRespondeu => 'Sem resposta',
      EstadoPc.desconhecido => 'Aguardando',
    };

Color _cor(EstadoPc e, Color neutra) => switch (e) {
      EstadoPc.desligado => CoresEstado.desligado,
      EstadoPc.ligando => CoresEstado.ligando,
      EstadoPc.ligado => CoresEstado.ligado,
      EstadoPc.travado || EstadoPc.naoRespondeu => CoresEstado.travado,
      EstadoPc.semContato => _corSemContato,
      _ => neutra,
    };

String _num(double v, [int casas = 0]) => v.toStringAsFixed(casas).replaceAll('.', ',');

String _hms(DateTime t) {
  final l = t.toLocal();
  String d(int n) => n.toString().padLeft(2, '0');
  return '${d(l.hour)}:${d(l.minute)}:${d(l.second)}';
}

String _duracao(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class TelaInicio extends StatelessWidget {
  const TelaInicio({
    super.key,
    required this.controlador,
    this.aoAbrirDepuracao,
    this.aoParearDeNovo,
    this.aoAbrirConfiguracao,
  });

  final InicioVisao controlador;

  /// Só em build debug: abre a tela de depuração da tomada.
  final VoidCallback? aoAbrirDepuracao;
  final VoidCallback? aoParearDeNovo;
  final VoidCallback? aoAbrirConfiguracao;

  Future<bool> _confirmar(
    BuildContext context, {
    required String titulo,
    String? aviso,
    required String acao,
    bool perigo = false,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: aviso == null ? null : Text(aviso),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            style: perigo ? TextButton.styleFrom(foregroundColor: CoresEstado.travado) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(acao),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _rodar(BuildContext context, Future<MensagemAcao> Function() acao) async {
    final messenger = ScaffoldMessenger.of(context);
    final m = await acao();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(m.texto),
        duration: const Duration(seconds: 3),
        backgroundColor: m.erro ? CoresEstado.travado : null,
      ));
  }

  Future<void> _comConfirmacao(
    BuildContext context,
    Future<MensagemAcao> Function() acao, {
    required String titulo,
    String? aviso,
    required String botao,
    bool perigo = false,
  }) async {
    final ok = await _confirmar(context, titulo: titulo, aviso: aviso, acao: botao, perigo: perigo);
    if (ok && context.mounted) await _rodar(context, acao);
  }

  @override
  Widget build(BuildContext context) {
    final titulo = GestureDetector(
      onLongPress: aoAbrirDepuracao,
      child: const Text('Controle do PC'),
    );
    return Scaffold(
      appBar: AppBar(
        title: titulo,
        actions: [
          if (aoAbrirDepuracao != null || aoParearDeNovo != null || aoAbrirConfiguracao != null)
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'dep' => aoAbrirDepuracao?.call(),
                'cfg' => aoAbrirConfiguracao?.call(),
                _ => aoParearDeNovo?.call(),
              },
              itemBuilder: (_) => [
                if (kDebugMode && aoAbrirDepuracao != null)
                  const PopupMenuItem(value: 'dep', child: Text('Depuração da tomada')),
                if (aoAbrirConfiguracao != null)
                  const PopupMenuItem(value: 'cfg', child: Text('Configuração')),
                if (aoParearDeNovo != null)
                  const PopupMenuItem(value: 'par', child: Text('Parear de novo')),
              ],
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controlador,
        builder: (context, _) => Column(
          children: [
            _Faixa(c: controlador),
            const Divider(),
            Expanded(child: _Corpo(c: controlador)),
            const Divider(),
            _Acoes(
              c: controlador,
              rodar: (a) => _rodar(context, a),
              confirmar: (a, {required titulo, aviso, required botao, perigo = false}) =>
                  _comConfirmacao(context, a, titulo: titulo, aviso: aviso, botao: botao, perigo: perigo),
            ),
          ],
        ),
      ),
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa({required this.c});
  final InicioVisao c;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sec = tema.colorScheme.onSurfaceVariant;
    final e = c.estado;
    final cor = _cor(e.estado, sec);
    final consumo = c.consumoW;
    final atualizado = c.atualizadoEm;
    final pedido = c.ligarPedidoEm;
    final pedidoAtivo = pedido != null &&
        (e.estado == EstadoPc.ligando || e.estado == EstadoPc.naoRespondeu);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _palavra(e.estado),
                    key: const Key('estado'),
                    style: TextStyle(fontSize: 40, fontWeight: FontWeight.w600, color: cor, height: 1.1),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                consumo == null ? '— W' : '${_num(consumo, consumo < 10 ? 1 : 0)} W',
                key: const Key('consumo'),
                style: estiloNumero,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              atualizado == null ? 'sem leitura ainda' : 'atualizado às ${_hms(atualizado)}',
              if (pedidoAtivo) 'pedido há ${_duracao(c.agora.difference(pedido))}',
            ].join(' · '),
            style: tema.textTheme.bodySmall?.copyWith(fontSize: 13, color: sec),
          ),
          if (e.avisoTomada) ...[
            const SizedBox(height: 8),
            Text(
              'Tomada sem conexão. Ligar e Forçar reinício ficam indisponíveis.',
              key: const Key('avisoTomada'),
              style: const TextStyle(fontSize: 13, color: CoresEstado.ligando),
            ),
          ],
        ],
      ),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo({required this.c});
  final InicioVisao c;

  @override
  Widget build(BuildContext context) {
    final e = c.estado;
    final st = c.status;
    if (!e.mostrarMetricas || st == null) {
      // Só repete o texto quando ele diz mais que a palavra grande (ex.: "Sem contato desde 14:05").
      if (e.texto == _palavra(e.estado)) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(e.texto, key: const Key('textoEstado'), style: const TextStyle(fontSize: 16)),
        ),
      );
    }
    String temp(double? v) => v == null ? '—' : '${_num(v)} °C';
    final linhas = <(String, String)>[
      ('Temperatura da CPU', temp(st.cpuTempC)),
      ('Temperatura da GPU', temp(st.gpuTempC)),
      ('Uso da CPU', '${_num(st.cpuUsoPct)} %'),
      ('Uso da memória', '${_num(st.memUsoPct)} %'),
      for (final d in st.discos)
        (
          'Livre no disco ${d.nome}',
          '${_num(d.livreGB)} GB'
              '${d.totalGB > 0 ? ' · ${_num(d.livreGB / d.totalGB * 100)} %' : ''}',
        ),
    ];
    return ListView.separated(
      key: const Key('metricas'),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: linhas.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              linhas[i].$1,
              style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            Text(linhas[i].$2, style: estiloNumero),
          ],
        ),
      ),
    );
  }
}

typedef _Confirmar = Future<void> Function(
  Future<MensagemAcao> Function() acao, {
  required String titulo,
  String? aviso,
  required String botao,
  bool perigo,
});

class _Acoes extends StatelessWidget {
  const _Acoes({required this.c, required this.rodar, required this.confirmar});
  final InicioVisao c;
  final Future<void> Function(Future<MensagemAcao> Function()) rodar;
  final _Confirmar confirmar;

  @override
  Widget build(BuildContext context) {
    final e = c.estado;
    final livre = !c.ocupado;
    final etapa = c.etapaModo;
    final modoOk = livre && (e.podeLigar || e.podeDesligarOuReiniciar);
    const alto = Size.fromHeight(52);
    final contorno = OutlinedButton.styleFrom(minimumSize: alto);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (e.podeForcarReinicio) ...[
              FilledButton(
                key: const Key('forcarReinicio'),
                style: FilledButton.styleFrom(
                  backgroundColor: CoresEstado.travado,
                  foregroundColor: Colors.white,
                  minimumSize: alto,
                ),
                onPressed: livre
                    ? () => confirmar(
                          () => c.forcarReinicio(confirmado: true),
                          titulo: 'Forçar reinício?',
                          aviso: 'Isso corta a energia por 10 s. Trabalho não salvo será perdido.',
                          botao: 'Forçar reinício',
                          perigo: true,
                        )
                    : null,
                child: const Text('Forçar reinício'),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const Key('ligar'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(60),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              onPressed: (livre && e.podeLigar) ? () => rodar(c.ligar) : null,
              child: etapa == null
                  ? const Text('Ligar')
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (!etapa.terminal)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        if (!etapa.terminal) const SizedBox(width: 12),
                        Flexible(child: Text(etapa.texto, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('modoJogo'),
                    style: contorno,
                    onPressed: modoOk ? () => rodar(c.modoJogo) : null,
                    icon: const Icon(Icons.sports_esports_outlined),
                    label: const Text('Modo jogo'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('modoTrabalho'),
                    style: contorno,
                    onPressed: modoOk ? () => rodar(c.modoTrabalho) : null,
                    icon: const Icon(Icons.work_outline),
                    label: const Text('Modo trabalho'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('desligar'),
                    style: contorno,
                    onPressed: (livre && e.podeDesligarOuReiniciar)
                        ? () => confirmar(
                              () => c.desligar(confirmado: true),
                              titulo: 'Desligar o PC agora?',
                              botao: 'Desligar',
                            )
                        : null,
                    child: const Text('Desligar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('reiniciar'),
                    style: contorno,
                    onPressed: (livre && e.podeDesligarOuReiniciar)
                        ? () => confirmar(
                              () => c.reiniciar(confirmado: true),
                              titulo: 'Reiniciar o PC agora?',
                              botao: 'Reiniciar',
                            )
                        : null,
                    child: const Text('Reiniciar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
