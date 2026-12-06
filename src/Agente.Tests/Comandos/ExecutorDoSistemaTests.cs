using Agente.Comandos;
using Microsoft.Extensions.Time.Testing;

namespace Agente.Tests.Comandos;

public class ExecutorDoSistemaTests
{
    private readonly FakeTimeProvider _tempo = new(new DateTimeOffset(2026, 12, 6, 12, 0, 0, TimeSpan.Zero));
    private readonly ProcessosFalso _proc;

    public ExecutorDoSistemaTests() { _proc = new ProcessosFalso(_tempo); }

    private ExecutorDoSistema Novo() => new(_proc, _tempo);

    // Avança o relógio falso de 2 em 2 s até a tarefa terminar (ou estourar o limite de segurança).
    private async Task<T> Rodar<T>(Task<T> tarefa, int maxSegundos = 120)
    {
        for (var s = 0; s <= maxSegundos && !tarefa.IsCompleted; s += 2)
        {
            await Task.Delay(5);
            _tempo.Advance(TimeSpan.FromSeconds(2));
        }
        return await tarefa;
    }

    [Fact]
    public async Task JaAberto_NaoIniciaNada()
    {
        _proc.Rodando.Add("steam");
        var r = await Novo().AbrirSteamAsync(CancellationToken.None);
        Assert.Equal(ResultadoAbrir.JaAberto, r);
        Assert.Empty(_proc.Iniciados);
    }

    [Fact]
    public async Task Steam_IniciaExplorerComOAlvoCerto()
    {
        _proc.AparecerEm("steam", TimeSpan.Zero);
        var r = await Rodar(Novo().AbrirSteamAsync(CancellationToken.None));
        Assert.Equal(ResultadoAbrir.Ok, r);
        var (arq, args) = Assert.Single(_proc.Iniciados);
        Assert.Equal("explorer.exe", arq);
        Assert.Equal("\"steam://open/main\"", args);
    }

    [Fact]
    public async Task Claude_IniciaExplorerComOAumid()
    {
        _proc.AparecerEm("claude", TimeSpan.Zero);
        var r = await Rodar(Novo().AbrirClaudeAsync(CancellationToken.None));
        Assert.Equal(ResultadoAbrir.Ok, r);
        var (arq, args) = Assert.Single(_proc.Iniciados);
        Assert.Equal("explorer.exe", arq);
        Assert.Equal("\"shell:AppsFolder\\Claude_pzs8sxrjxfjjc!Claude\"", args);
    }

    [Fact]
    public async Task ProcessoApareceDepoisDe4s_RetornaOk()
    {
        _proc.AparecerEm("steam", TimeSpan.FromSeconds(4));
        var r = await Rodar(Novo().AbrirSteamAsync(CancellationToken.None));
        Assert.Equal(ResultadoAbrir.Ok, r);
    }

    [Fact]
    public async Task NuncaAparece_ErroApos60s()
    {
        var inicio = _tempo.GetUtcNow();
        var r = await Rodar(Novo().AbrirSteamAsync(CancellationToken.None));
        Assert.Equal("erro", r.Valor);
        Assert.Equal("Steam não abriu em 1 minuto", r.Mensagem);
        Assert.True(_tempo.GetUtcNow() - inicio >= TimeSpan.FromSeconds(60));
    }

    [Fact]
    public async Task Claude_NuncaAparece_MensagemDoClaude()
    {
        var r = await Rodar(Novo().AbrirClaudeAsync(CancellationToken.None));
        Assert.Equal("Claude não abriu em 1 minuto", r.Mensagem);
    }

    [Fact]
    public async Task FalhaAoIniciar_RetornaErro()
    {
        _proc.FalharAoIniciar = true;
        var r = await Rodar(Novo().AbrirSteamAsync(CancellationToken.None));
        Assert.Equal("erro", r.Valor);
        Assert.False(string.IsNullOrWhiteSpace(r.Mensagem));
    }

    [Fact]
    public async Task Desligar_ChamaShutdownComS()
    {
        await Novo().DesligarAsync();
        var (arq, args) = Assert.Single(_proc.Iniciados);
        Assert.Equal("shutdown.exe", arq);
        Assert.StartsWith("/s /t 5", args);
        Assert.Contains("Desligado pelo app Controle do PC", args);
    }

    [Fact]
    public async Task Reiniciar_ChamaShutdownComR()
    {
        await Novo().ReiniciarAsync();
        var (arq, args) = Assert.Single(_proc.Iniciados);
        Assert.Equal("shutdown.exe", arq);
        Assert.StartsWith("/r /t 5", args);
    }

    [Fact]
    public async Task Cancelamento_InterrompeAEspera()
    {
        using var cts = new CancellationTokenSource();
        var tarefa = Novo().AbrirSteamAsync(cts.Token);
        await Task.Delay(20);
        cts.Cancel();
        await Assert.ThrowsAnyAsync<OperationCanceledException>(() => tarefa);
    }

    private sealed class ProcessosFalso(FakeTimeProvider tempo) : IProcessos
    {
        private readonly Dictionary<string, TimeSpan> _aparecer = new();
        private DateTimeOffset? _inicio;
        public HashSet<string> Rodando { get; } = new();
        public List<(string Arquivo, string Argumentos)> Iniciados { get; } = new();
        public bool FalharAoIniciar { get; set; }

        public void AparecerEm(string nome, TimeSpan depois) => _aparecer[nome] = depois;

        public bool Existe(string nome) =>
            Rodando.Contains(nome) ||
            (_inicio is { } i && _aparecer.TryGetValue(nome, out var d) && tempo.GetUtcNow() - i >= d);

        public void Iniciar(string arquivo, string argumentos)
        {
            if (FalharAoIniciar) throw new InvalidOperationException("falhou");
            Iniciados.Add((arquivo, argumentos));
            _inicio ??= tempo.GetUtcNow();
        }
    }
}
