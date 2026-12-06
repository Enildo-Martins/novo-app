import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../nucleo/configuracao/configuracao.dart';
import '../nucleo/tomada/leitura_tomada.dart';
import '../servicos/armazem_seguro.dart';
import '../tema.dart';
import 'parear.dart';

/// Duração e ritmo da calibração (R22/N4): 30 leituras, uma por segundo.
const int amostrasCalibracao = 30;
const Duration intervaloCalibracao = Duration(seconds: 1);

enum _Passo { boasVindas, conectar, tomada, calibrar, tempos }

/// Assistente de primeira configuração (T22, R22). Com [edicao] mostra só os
/// passos 3 a 5 (tomada, calibração, tempos) para editar depois.
class TelaAssistente extends StatefulWidget {
  const TelaAssistente({
    super.key,
    required this.armazem,
    required this.tomada,
    required this.aoConcluir,
    this.edicao = false,
    this.construirLeitor,
    this.amostras = amostrasCalibracao,
    this.intervalo = intervaloCalibracao,
  });

  final ArmazemSeguro armazem;

  /// Fonte de leitura de consumo usada na calibração.
  final FonteDeTomada tomada;

  /// Chamado ao terminar (tudo já gravado no armazenamento seguro).
  final VoidCallback aoConcluir;
  final bool edicao;

  /// Só para testes: leitor de QR falso.
  final ConstruirLeitor? construirLeitor;
  final int amostras;
  final Duration intervalo;

  @override
  State<TelaAssistente> createState() => _TelaAssistenteState();
}

class _TelaAssistenteState extends State<TelaAssistente> {
  late final List<_Passo> _passos = widget.edicao
      ? const [_Passo.tomada, _Passo.calibrar, _Passo.tempos]
      : _Passo.values;
  int _i = 0;
  bool _desfeito = false;
  bool _salvando = false;

  // Passo 2
  bool _pareado = false;

  // Passo 3
  String _regiao = regiaoTuyaPadrao;
  final _accessId = TextEditingController();
  final _accessSecret = TextEditingController();
  final _deviceId = TextEditingController();
  bool _tuyaIncompleta = false;

  // Passo 4
  final _limite = TextEditingController();
  bool _medindo = false;
  int _feitas = 0;
  double? _media;
  String? _erroCalibracao;
  bool _limiteEditado = false;

  // Passo 5
  final _minLigar = TextEditingController();
  final _segSemContato = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final a = widget.armazem;
    final pareado = await a.lerConfig() != null;
    final tuya = await a.lerTuya();
    final limite = await a.lerLimiteDesligadoW();
    final tempos = await a.lerTempos();
    if (_desfeito) return;
    setState(() {
      _pareado = pareado;
      if (tuya != null) {
        _regiao = tuya.regiao;
        _accessId.text = tuya.accessId;
        _accessSecret.text = tuya.accessSecret;
        _deviceId.text = tuya.deviceId;
      }
      _limite.text = _fmt(limite);
      _minLigar.text = '${tempos.respostaLigar.inMinutes}';
      _segSemContato.text = '${tempos.semContato.inSeconds}';
    });
  }

  @override
  void dispose() {
    _desfeito = true;
    _accessId.dispose();
    _accessSecret.dispose();
    _deviceId.dispose();
    _limite.dispose();
    _minLigar.dispose();
    _segSemContato.dispose();
    super.dispose();
  }

  String _fmt(double w) => w.toStringAsFixed(1).replaceAll('.', ',');

  _Passo get _passo => _passos[_i];
  bool get _ultimo => _i == _passos.length - 1;

  void _proximo() => setState(() => _i++);

  Future<void> _lerQr() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => TelaParear(
        construirLeitor: widget.construirLeitor ?? lerQrCamera,
        aoPareado: (c) async {
          await widget.armazem.gravarConfig(c);
          if (ctx.mounted) Navigator.of(ctx).pop();
          if (!_desfeito) setState(() => _pareado = true);
        },
      ),
    ));
  }

  Future<void> _calibrar() async {
    setState(() {
      _medindo = true;
      _feitas = 0;
      _media = null;
      _erroCalibracao = null;
    });
    final leituras = <double>[];
    for (var k = 0; k < widget.amostras; k++) {
      try {
        final l = await widget.tomada.ler();
        final w = l.consumoW;
        if (l.online && w != null) leituras.add(w);
      } catch (_) {
        // leitura perdida: segue com as demais
      }
      if (_desfeito) return;
      setState(() => _feitas = k + 1);
      if (k < widget.amostras - 1) await Future<void>.delayed(widget.intervalo);
      if (_desfeito) return;
    }
    final media = mediaConsumo(leituras);
    setState(() {
      _medindo = false;
      _media = media;
      if (media == null) {
        _erroCalibracao = 'A tomada não respondeu. Confira a conexão e tente de novo.';
      } else {
        _limite.text = _fmt(limiteProposto(media));
        _limiteEditado = true;
      }
    });
  }

  Future<void> _continuar() async {
    if (_salvando) return;
    switch (_passo) {
      case _Passo.boasVindas:
        break;
      case _Passo.conectar:
        break;
      case _Passo.tomada:
        final c = CredencialTuya(
          regiao: _regiao,
          accessId: _accessId.text,
          accessSecret: _accessSecret.text,
          deviceId: _deviceId.text,
        );
        if (!c.completa) {
          setState(() => _tuyaIncompleta = true);
          return;
        }
        await widget.armazem.gravarTuya(c);
      case _Passo.calibrar:
        if (_limiteEditado) {
          final v = lerLimiteDigitado(_limite.text);
          if (v == null) return;
          await widget.armazem.gravarLimiteDesligadoW(v);
        }
      case _Passo.tempos:
        final t = tempoDeTextos(_minLigar.text, _segSemContato.text);
        if (t == null) {
          setState(() {});
          return;
        }
        setState(() => _salvando = true);
        await widget.armazem.gravarTempos(t);
        await widget.armazem.marcarAssistenteConcluido();
        if (_desfeito) return;
        widget.aoConcluir();
        return;
    }
    if (_desfeito) return;
    _proximo();
  }

  bool get _podeContinuar => switch (_passo) {
        _Passo.conectar => _pareado,
        _Passo.calibrar => !_medindo && lerLimiteDigitado(_limite.text) != null,
        _Passo.tempos => tempoDeTextos(_minLigar.text, _segSemContato.text) != null,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final sec = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.edicao ? 'Configuração' : 'Primeira configuração'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (_i + 1) / _passos.length),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Passo ${_i + 1} de ${_passos.length}',
            key: const Key('passoAtual'),
            style: TextStyle(fontSize: 14, color: sec),
          ),
          const SizedBox(height: 8),
          _corpo(sec),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              if (_i > 0)
                TextButton(
                  key: const Key('assistenteVoltar'),
                  onPressed: _medindo ? null : () => setState(() => _i--),
                  child: const Text('Voltar'),
                ),
              const Spacer(),
              if (_passo == _Passo.tomada)
                TextButton(
                  key: const Key('assistenteDepois'),
                  onPressed: _proximo,
                  child: const Text('Configurar depois'),
                ),
              if (_passo == _Passo.calibrar)
                TextButton(
                  key: const Key('assistentePular'),
                  onPressed: _medindo ? null : _proximo,
                  child: const Text('Pular'),
                ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('assistenteContinuar'),
                onPressed: _podeContinuar && !_salvando ? _continuar : null,
                child: Text(_ultimo ? 'Concluir' : 'Continuar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _titulo(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: Theme.of(context).textTheme.headlineSmall),
      );

  Widget _texto(String t, Color cor) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(t, style: TextStyle(fontSize: 16, color: cor)),
      );

  Widget _corpo(Color sec) {
    switch (_passo) {
      case _Passo.boasVindas:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _titulo('Vamos configurar o app'),
            _texto(
              'São poucos passos: conectar ao agente do PC, informar a tomada '
              'inteligente, medir o consumo com o PC desligado e ajustar os tempos. '
              'Tenha o QR do agente à mão (agente com --mostrar-qr).',
              sec,
            ),
          ],
        );
      case _Passo.conectar:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _titulo('Conectar ao PC'),
            _texto('No PC, rode o agente com --mostrar-qr e leia o código com a câmera.', sec),
            if (_pareado)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  'PC conectado',
                  key: Key('pcConectado'),
                  style: TextStyle(fontSize: 16, color: CoresEstado.ligado),
                ),
              ),
            OutlinedButton(
              key: const Key('assistenteLerQr'),
              onPressed: _lerQr,
              child: Text(_pareado ? 'Ler outro QR' : 'Ler o QR do agente'),
            ),
          ],
        );
      case _Passo.tomada:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _titulo('Tomada inteligente'),
            _texto(
              'Dados do projeto na Tuya IoT Platform e o id da tomada. '
              'Sem eles, o app usa uma tomada simulada.',
              sec,
            ),
            DropdownButtonFormField<String>(
              key: const Key('tuyaRegiao'),
              initialValue: _regiao,
              decoration: const InputDecoration(labelText: 'Região (data center)'),
              items: [
                for (final e in regioesTuya.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => _regiao = v ?? regiaoTuyaPadrao),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('tuyaAccessId'),
              controller: _accessId,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Access ID'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('tuyaAccessSecret'),
              controller: _accessSecret,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Access Secret'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('tuyaDeviceId'),
              controller: _deviceId,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Id do dispositivo (tomada)'),
            ),
            if (_tuyaIncompleta)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Preencha os três campos ou toque em "Configurar depois".',
                  key: Key('tuyaIncompleta'),
                  style: TextStyle(fontSize: 14, color: CoresEstado.travado),
                ),
              ),
          ],
        );
      case _Passo.calibrar:
        final media = _media;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _titulo('Calibrar o "desligado"'),
            _texto(
              'Desligue o PC (a tomada continua ligada). O app mede o consumo por '
              '${widget.amostras} s e sugere o limite abaixo do qual o PC conta como desligado.',
              sec,
            ),
            OutlinedButton(
              key: const Key('assistenteMedir'),
              onPressed: _medindo ? null : _calibrar,
              child: Text(_medindo ? 'Medindo… $_feitas/${widget.amostras}' : 'Medir agora'),
            ),
            if (media != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'Média medida: ${_fmt(media)} W',
                  key: const Key('mediaMedida'),
                  style: estiloNumero,
                ),
              ),
            if (_erroCalibracao != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _erroCalibracao!,
                  key: const Key('erroCalibracao'),
                  style: const TextStyle(fontSize: 14, color: CoresEstado.travado),
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('limiteDesligado'),
              controller: _limite,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: estiloNumero,
              onChanged: (_) => setState(() => _limiteEditado = true),
              decoration: InputDecoration(
                labelText: 'Limite "desligado" (W)',
                errorText: lerLimiteDigitado(_limite.text) == null ? 'Informe um valor maior que 0' : null,
              ),
            ),
          ],
        );
      case _Passo.tempos:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _titulo('Tempos'),
            _texto('Os padrões servem para a maioria dos PCs.', sec),
            TextField(
              key: const Key('tempoLigar'),
              controller: _minLigar,
              keyboardType: TextInputType.number,
              style: estiloNumero,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Esperar o PC ligar (minutos)',
                errorText: validarMinutosLigar(_minLigar.text),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('tempoSemContato'),
              controller: _segSemContato,
              keyboardType: TextInputType.number,
              style: estiloNumero,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Sem contato com o agente após (segundos)',
                errorText: validarSegundosSemContato(_segSemContato.text),
              ),
            ),
          ],
        );
    }
  }
}
