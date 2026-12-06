using Agente.Protocolo;

namespace Agente.Comandos;

/// <summary>
/// Valida e executa comandos (R18). Desligar/reiniciar ficam pendentes: o chamador publica a resposta
/// e só então chama <see cref="ExecutarPendenteAsync"/>.
/// </summary>
public sealed class ProcessadorDeComandos
{
    private readonly ValidadorDeComandos _validador;
    private readonly IExecutorDoSistema _executor;
    private readonly ILog _log;
    private readonly TimeProvider _tempo;
    private Func<Task>? _pendente;

    public ProcessadorDeComandos(ValidadorDeComandos validador, IExecutorDoSistema executor, ILog log, TimeProvider? tempo = null)
    {
        _validador = validador;
        _executor = executor;
        _log = log;
        _tempo = tempo ?? TimeProvider.System;
    }

    public async Task<Resposta?> ProcessarAsync(string envelopeJson, CancellationToken ct)
    {
        var v = _validador.Validar(envelopeJson);
        if (!v.Valido)
        {
            _log.Aviso($"Comando recusado: {v.Motivo}");
            return null;
        }

        var cmd = v.Comando!;
        _log.Info($"Comando aceito: {cmd.Acao}");
        try
        {
            switch (cmd.Acao)
            {
                case Acoes.Desligar:
                    _pendente = _executor.DesligarAsync;
                    return Responder(cmd, "ok");
                case Acoes.Reiniciar:
                    _pendente = _executor.ReiniciarAsync;
                    return Responder(cmd, "ok");
                case Acoes.AbrirSteam:
                    return Responder(cmd, await _executor.AbrirSteamAsync(ct));
                case Acoes.AbrirClaude:
                    return Responder(cmd, await _executor.AbrirClaudeAsync(ct));
                default:
                    _log.Aviso($"Comando recusado: {MotivoRecusa.AcaoDesconhecida}");
                    return null;
            }
        }
        catch (Exception e) when (e is not OperationCanceledException)
        {
            _log.Erro($"Falha ao executar {cmd.Acao}: {e.GetType().Name}: {e.Message}");
            return Responder(cmd, "erro", "Falha ao executar a ação.");
        }
    }

    /// <summary>Executa o desligar/reiniciar guardado, se houver (chamar após publicar a resposta).</summary>
    public async Task ExecutarPendenteAsync()
    {
        var acao = Interlocked.Exchange(ref _pendente, null);
        if (acao is null) return;
        try { await acao(); }
        catch (Exception e)
        {
            _log.Erro($"Falha ao desligar/reiniciar: {e.GetType().Name}: {e.Message}");
        }
    }

    private Resposta Responder(Comando cmd, ResultadoAbrir r) => Responder(cmd, r.Valor, r.Mensagem);

    private Resposta Responder(Comando cmd, string resultado, string? mensagem = null) =>
        new(Guid.NewGuid().ToString(), _tempo.GetUtcNow().ToUnixTimeMilliseconds(), cmd.Id, cmd.Acao, resultado, mensagem);
}
