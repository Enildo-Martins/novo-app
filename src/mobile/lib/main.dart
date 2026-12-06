import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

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

/// Decide entre Parear e Início e monta os serviços quando há configuração.
class _Raiz extends StatefulWidget {
  const _Raiz({required this.armazem});
  final ArmazemSeguro armazem;

  @override
  State<_Raiz> createState() => _RaizState();
}

class _RaizState extends State<_Raiz> {
  bool _carregando = true;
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
    if (!mounted) return;
    if (config != null) await _montar(config);
    if (!mounted) return;
    setState(() {
      _config = config;
      _carregando = false;
    });
  }

  Future<void> _montar(ConfigConexao config) async {
    final limite = await widget.armazem.lerLimiteDesligadoW();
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
      acompanhamento: acompanhamento,
    )..vincularCicloDeVida();
    _servicos = _Servicos(controlador, conexao, cliente, conectividade);
  }

  Future<void> _aoPareado(ConfigConexao config) async {
    await widget.armazem.gravarConfig(config);
    await _montar(config);
    if (!mounted) return;
    setState(() => _config = config);
  }

  Future<void> _parearDeNovo() async {
    await widget.armazem.apagarConfig();
    await _servicos?.dispose();
    _servicos = null;
    if (!mounted) return;
    setState(() => _config = null);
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
    if (_config == null || servicos == null) {
      return TelaParear(aoPareado: _aoPareado);
    }
    return TelaInicio(
      controlador: servicos.controlador,
      aoParearDeNovo: _parearDeNovo,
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
