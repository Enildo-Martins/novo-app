import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'nucleo/configuracao/configuracao.dart';
import 'nucleo/energia/controle_de_energia.dart';
import 'servicos/armazem_seguro.dart';
import 'servicos/autenticacao.dart';
import 'servicos/conectividade.dart';
import 'servicos/mqtt/cliente_pc.dart';
import 'servicos/mqtt/config_conexao.dart';
import 'servicos/mqtt/ciclo_de_vida.dart';
import 'servicos/mqtt/transporte_mqtt.dart';
import 'servicos/relogio_real.dart';
import 'servicos/segundo_plano.dart';
import 'servicos/segundo_plano_android.dart';
import 'servicos/tomada/tomada_simulada.dart';
import 'tema.dart';
import 'telas/assistente.dart';
import 'telas/depuracao.dart';
import 'telas/inicio.dart';
import 'telas/inicio_controlador.dart';
import 'telas/portao.dart';
import 'telas/parear.dart';

void main() {
  runApp(ControlePcApp(armazem: ArmazemSeguro(), autenticador: AutenticadorLocal()));
}

class ControlePcApp extends StatelessWidget {
  const ControlePcApp({super.key, required this.armazem, required this.autenticador});

  final ArmazemSeguro armazem;
  final Autenticador autenticador;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controle do PC',
      theme: temaClaro,
      darkTheme: temaEscuro,
      themeMode: ThemeMode.system,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // No builder para cobrir também as telas empilhadas (ex.: Depuração).
      builder: (context, child) => Portao(
        autenticador: autenticador,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _Raiz(armazem: armazem),
    );
  }
}

/// Decide entre Assistente, Parear e Início e monta os serviços quando há configuração.
class _Raiz extends StatefulWidget {
  const _Raiz({required this.armazem});
  final ArmazemSeguro armazem;

  @override
  State<_Raiz> createState() => _RaizState();
}

class _RaizState extends State<_Raiz> {
  bool _carregando = true;
  bool _assistenteConcluido = false;
  ConfigConexao? _config;
  _Servicos? _servicos;
  // Mesma instância para o Início e a Depuração (a Tuya real vem na T23).
  final TomadaSimulada _tomada = TomadaSimulada();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    ConfigConexao? config;
    try {
      config = await widget.armazem.lerConfig();
    } catch (_) {
      config = null;
    }
    var concluido = false;
    try {
      concluido = await widget.armazem.assistenteConcluido();
    } catch (_) {}
    if (!mounted) return;
    if (config != null) await _montar(config);
    if (!mounted) return;
    setState(() {
      _config = config;
      _assistenteConcluido = concluido;
      _carregando = false;
    });
  }

  Future<void> _montar(ConfigConexao config) async {
    _servicos = await _construir(config);
  }

  /// Cria os serviços sem mexer nos atuais (quem chama decide o que descartar).
  Future<_Servicos> _construir(ConfigConexao config) async {
    final limite = await widget.armazem.lerLimiteDesligadoW();
    final tempos = await widget.armazem.lerTempos();
    final conectividade = ConectividadePlus();
    final cliente = ClientePc(
      config: config,
      transporte: TransporteMqttClient(),
      conectividade: conectividade,
    );
    final servico = ServicoPrimeiroPlanoAndroid();
    final acompanhamento = SegundoPlano(
      servico: servico,
      notificador: NotificadorFinalAndroid(),
      aoIniciarAcao: servico.garantirPermissao,
      aoEncerrarEmSegundoPlano: cliente.desconectar, // R17a
    );
    final conexao = ConexaoPorPrimeiroPlano(
      cliente,
      manterConectado: () => acompanhamento.acompanhando,
    );
    const relogio = RelogioReal();
    final controlador = InicioControlador(
      cliente: cliente,
      tomada: _tomada,
      conectividade: conectividade,
      controle: ControleDeEnergia(
        tomada: _tomada,
        canal: cliente,
        relogio: relogio,
        armazem: widget.armazem,
      ),
      relogio: relogio,
      limiteDesligadoW: limite,
      tempos: tempos,
      acompanhamento: acompanhamento,
    )..vincularCicloDeVida();
    return _Servicos(controlador, conexao, cliente, conectividade);
  }

  Future<void> _aoPareado(ConfigConexao config) async {
    await widget.armazem.gravarConfig(config);
    await _montar(config);
    if (!mounted) return;
    setState(() => _config = config);
  }

  /// Fim do assistente de primeira configuração: tudo já está gravado.
  Future<void> _aoConcluirAssistente() async {
    final config = await widget.armazem.lerConfig();
    if (config == null) return;
    await _montar(config);
    if (!mounted) return;
    setState(() {
      _config = config;
      _assistenteConcluido = true;
    });
  }

  /// Menu "Configuração": reabre os passos 3 a 5 e recarrega os serviços.
  void _abrirConfiguracao() {
    final config = _config;
    if (config == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => TelaAssistente(
        edicao: true,
        armazem: widget.armazem,
        tomada: _tomada,
        aoConcluir: () async {
          Navigator.of(ctx).pop();
          // Só descarta os serviços antigos depois de montar os novos.
          final _Servicos novos;
          try {
            novos = await _construir(config);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text(
                  'Não foi possível aplicar a nova configuração. Mantive a anterior.',
                ),
              ));
            }
            return;
          }
          if (!mounted) {
            await novos.dispose();
            return;
          }
          final antigos = _servicos;
          setState(() => _servicos = novos);
          // Depois do quadro: a tela ainda pode estar ouvindo o controlador antigo.
          WidgetsBinding.instance.addPostFrameCallback((_) => antigos?.dispose());
        },
      ),
    ));
  }

  Future<void> _parearDeNovo() async {
    await widget.armazem.apagarConfig();
    await _servicos?.dispose();
    _servicos = null;
    if (!mounted) return;
    setState(() {
      _config = null;
      _assistenteConcluido = true; // repareamento: só o QR, sem o assistente
    });
  }

  @override
  void dispose() {
    _servicos?.dispose();
    _tomada.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) return const Scaffold(body: SizedBox.shrink());
    final servicos = _servicos;
    final rota = rotaInicial(
      temConfigQr: _config != null && servicos != null,
      assistenteConcluido: _assistenteConcluido,
    );
    if (rota == RotaInicial.assistente) {
      return TelaAssistente(
        armazem: widget.armazem,
        tomada: _tomada,
        aoConcluir: _aoConcluirAssistente,
      );
    }
    if (rota == RotaInicial.parear || servicos == null) {
      return TelaParear(aoPareado: _aoPareado);
    }
    return TelaInicio(
      controlador: servicos.controlador,
      aoParearDeNovo: _parearDeNovo,
      aoAbrirConfiguracao: _abrirConfiguracao,
      aoAbrirDepuracao: kDebugMode
          ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => TelaDepuracao(tomada: _tomada)),
              )
          : null,
    );
  }
}

class _Servicos {
  _Servicos(this.controlador, this.conexao, this.cliente, this.conectividade);
  final InicioControlador controlador;
  final ConexaoPorPrimeiroPlano conexao;
  final ClientePc cliente;
  final ConectividadePlus conectividade;

  Future<void> dispose() async {
    controlador.dispose();
    conexao.dispose();
    cliente.dispose();
    await conectividade.dispose();
  }
}
