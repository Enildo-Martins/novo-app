namespace Agente.Comandos;

/// <summary>Ações reais no Windows. Só abre programas; nunca fecha nada (N3).</summary>
public sealed class ExecutorDoSistema(
    IProcessos processos,
    TimeProvider? tempo = null,
    ConfigApps? config = null,
    TimeSpan? intervalo = null,
    TimeSpan? limite = null) : IExecutorDoSistema
{
    private const string Motivo = "Desligado pelo app Controle do PC";
    private readonly TimeProvider _tempo = tempo ?? TimeProvider.System;
    private readonly ConfigApps _config = config ?? ConfigApps.Padrao;
    private readonly TimeSpan _intervalo = intervalo ?? TimeSpan.FromSeconds(2);
    private readonly TimeSpan _limite = limite ?? TimeSpan.FromSeconds(60);

    public Task DesligarAsync()
    {
        processos.Iniciar("shutdown.exe", $"/s /t 5 /c \"{Motivo}\"");
        return Task.CompletedTask;
    }

    public Task ReiniciarAsync()
    {
        processos.Iniciar("shutdown.exe", $"/r /t 5 /c \"Reiniciado pelo app Controle do PC\"");
        return Task.CompletedTask;
    }

    public Task<ResultadoAbrir> AbrirSteamAsync(CancellationToken ct) => AbrirAsync("Steam", _config.Steam, ct);

    public Task<ResultadoAbrir> AbrirClaudeAsync(CancellationToken ct) => AbrirAsync("Claude", _config.Claude, ct);

    private async Task<ResultadoAbrir> AbrirAsync(string nome, AppAlvo app, CancellationToken ct)
    {
        if (processos.Existe(app.Processo)) return ResultadoAbrir.JaAberto;
        try { processos.Iniciar("explorer.exe", $"\"{app.Alvo}\""); }
        catch (Exception ex) { return ResultadoAbrir.Erro($"Não foi possível abrir {nome}: {ex.Message}"); }

        var inicio = _tempo.GetTimestamp();
        while (_tempo.GetElapsedTime(inicio) < _limite)
        {
            await Task.Delay(_intervalo, _tempo, ct);
            if (processos.Existe(app.Processo)) return ResultadoAbrir.Ok;
        }
        return ResultadoAbrir.Erro($"{nome} não abriu em 1 minuto");
    }
}
