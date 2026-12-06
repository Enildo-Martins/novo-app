/// Acompanhamento em segundo plano (T21, R17/R17a): só existe enquanto há um
/// "Ligar"/modo/"Forçar reinício" em andamento e o app fora da tela; termina ao
/// concluir, dar erro ou em [limiteAcompanhamento]. Sem ação, nada roda.
library;

import 'dart:async';

/// Tempo máximo do acompanhamento (R17a).
const Duration limiteAcompanhamento = Duration(minutes: 5);

/// Serviço em primeiro plano que mantém o processo vivo (notificação fixa).
abstract interface class ServicoPrimeiroPlano {
  /// Retorna false se não foi possível iniciar.
  Future<bool> iniciar({required String titulo, required String texto});
  Future<void> parar();
}

/// Notificação final, que sobrevive ao fim do serviço.
abstract interface class NotificadorFinal {
  Future<void> mostrar({required String titulo, String? texto});
}

typedef FabricaDeTimer = Timer Function(Duration duracao, void Function() acao);

class SegundoPlano {
  SegundoPlano({
    required this.servico,
    required this.notificador,
    this.aoEncerrarEmSegundoPlano,
    this.aoIniciarAcao,
    DateTime Function()? agora,
    FabricaDeTimer? criarTimer,
    this.limite = limiteAcompanhamento,
  }) : _agora = agora ?? DateTime.now,
       _criarTimer = criarTimer ?? Timer.new;

  final ServicoPrimeiroPlano servico;
  final NotificadorFinal notificador;

  /// Chamado quando o acompanhamento acaba com o app ainda fora da tela
  /// (o app desconecta o MQTT).
  final void Function()? aoEncerrarEmSegundoPlano;

  /// Chamado ao começar uma ação, com o app na tela (pede a permissão de
  /// notificações, Android 13+).
  final Future<void> Function()? aoIniciarAcao;
  final Duration limite;
  final DateTime Function() _agora;
  final FabricaDeTimer _criarTimer;

  /// Texto da notificação final quando o PC fica pronto.
  String _textoPronto = 'PC pronto';
  DateTime? _inicio;
  bool _emSegundoPlano = false;
  bool _servicoAtivo = false;
  bool _notificar = false; // saiu do app durante o acompanhamento
  Timer? _timer;

  /// Há uma ação em andamento sendo acompanhada.
  bool get acompanhando => _inicio != null;
  bool get servicoAtivo => _servicoAtivo;
  bool get emSegundoPlano => _emSegundoPlano;

  /// Uma ação (Ligar, modo, Forçar reinício) começou.
  void iniciarAcao({String textoPronto = 'PC pronto'}) {
    _encerrarSilencioso();
    _textoPronto = textoPronto;
    _inicio = _agora();
    if (aoIniciarAcao != null) unawaited(aoIniciarAcao!());
    _notificar = false;
    if (_emSegundoPlano) unawaited(_iniciarServico());
  }

  /// O app saiu da tela.
  void foiParaSegundoPlano() {
    _emSegundoPlano = true;
    if (acompanhando && !_servicoAtivo) unawaited(_iniciarServico());
  }

  /// O app voltou à tela: segue normal na tela, sem serviço.
  void voltouAoPrimeiroPlano() {
    _emSegundoPlano = false;
    _notificar = false;
    if (_servicoAtivo) unawaited(_pararServico());
    _timer?.cancel();
    _timer = null;
  }

  /// A ação terminou bem. Notifica só se o app saiu da tela no meio.
  void concluir() => _terminar(_textoPronto);

  /// A ação deu erro; a notificação diz o erro.
  void falhar(String erro) => _terminar('Erro ao ligar o PC', texto: erro);

  void _terminar(String titulo, {String? texto}) {
    if (!acompanhando) return;
    final notificar = _notificar;
    final fora = _emSegundoPlano;
    _encerrarSilencioso();
    if (notificar) {
      unawaited(notificador.mostrar(titulo: titulo, texto: texto));
    }
    if (fora) aoEncerrarEmSegundoPlano?.call();
  }

  Future<void> _iniciarServico() async {
    final inicio = _inicio;
    if (inicio == null || _servicoAtivo) return;
    final restante = limite - _agora().difference(inicio);
    if (restante <= Duration.zero) {
      _expirou();
      return;
    }
    _servicoAtivo = true;
    _notificar = true;
    _timer?.cancel();
    _timer = _criarTimer(restante, _expirou);
    // Se não iniciar (ex.: sem permissão), o aviso final ainda sai se o
    // processo seguir vivo.
    await servico.iniciar(
      titulo: 'Ligando o PC…',
      texto: 'Acompanhando em segundo plano',
    );
  }

  void _expirou() {
    if (!acompanhando) return;
    _terminar(
      'Acompanhamento encerrado',
      texto: 'O PC não confirmou em 5 min. Abra o app para ver o estado.',
    );
  }

  Future<void> _pararServico() async {
    _servicoAtivo = false;
    await servico.parar();
  }

  void _encerrarSilencioso() {
    _timer?.cancel();
    _timer = null;
    _inicio = null;
    _notificar = false;
    if (_servicoAtivo) unawaited(_pararServico());
  }
}
