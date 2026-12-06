using System.Text.Json;
using Agente.Comandos;
using Agente.Protocolo;
using Microsoft.Extensions.Time.Testing;

namespace Agente.Tests.Comandos;

public class ProcessadorDeComandosTests
{
    private const string Topico = "controlepc/0123456789abcdef/cmd";
    private readonly byte[] _chave = Chave.Gerar();
    private readonly FakeTimeProvider _tempo = new(new DateTimeOffset(2026, 12, 6, 12, 0, 0, TimeSpan.Zero));
    private readonly ExecutorFalso _exec = new();
    private readonly LogFalso _log = new();

    private ProcessadorDeComandos Novo() =>
        new(new ValidadorDeComandos(_chave, Topico, _tempo), _exec, _log, _tempo);

    private string Cmd(string id, string acao) =>
        Envelope.Selar(_chave, Topico, JsonSerializer.Serialize(new { id, ts = _tempo.GetUtcNow().ToUnixTimeMilliseconds(), acao }));

    [Fact]
    public async Task AbrirSteam_ChamaExecutorEResponde()
    {
        var r = await Novo().ProcessarAsync(Cmd("c1", "abrir_steam"), default);
        Assert.Equal(new[] { "steam" }, _exec.Chamadas);
        Assert.NotNull(r);
        Assert.Equal("c1", r!.Ref);
        Assert.Equal("abrir_steam", r.Acao);
        Assert.Equal("ok", r.Resultado);
        Assert.NotEqual("c1", r.Id);
        Assert.Equal(_tempo.GetUtcNow().ToUnixTimeMilliseconds(), r.Ts);
    }

    [Fact]
    public async Task AbrirClaude_ChamaExecutorEResponde()
    {
        var r = await Novo().ProcessarAsync(Cmd("c1", "abrir_claude"), default);
        Assert.Equal(new[] { "claude" }, _exec.Chamadas);
        Assert.Equal("ok", r!.Resultado);
    }

    [Theory]
    [InlineData("desligar", "desligar")]
    [InlineData("reiniciar", "reiniciar")]
    public async Task DesligarReiniciar_SoExecutamEmExecutarPendente(string acao, string esperado)
    {
        var p = Novo();
        var r = await p.ProcessarAsync(Cmd("c1", acao), default);
        Assert.Equal("ok", r!.Resultado);
        Assert.Equal(acao, r.Acao);
        Assert.Empty(_exec.Chamadas);
        await p.ExecutarPendenteAsync();
        Assert.Equal(new[] { esperado }, _exec.Chamadas);
        await p.ExecutarPendenteAsync();
        Assert.Single(_exec.Chamadas);
    }

    [Fact]
    public async Task AcaoDesconhecida_NullSemExecutarELogaAviso()
    {
        var p = Novo();
        var r = await p.ProcessarAsync(Cmd("c1", "formatar"), default);
        Assert.Null(r);
        Assert.Empty(_exec.Chamadas);
        await p.ExecutarPendenteAsync();
        Assert.Empty(_exec.Chamadas);
        Assert.Contains(_log.Avisos, a => a.Contains("AcaoDesconhecida"));
    }

    [Fact]
    public async Task EnvelopeInvalido_NullEAviso()
    {
        var r = await Novo().ProcessarAsync("lixo", default);
        Assert.Null(r);
        Assert.Empty(_exec.Chamadas);
        Assert.Contains(_log.Avisos, a => a.Contains("EnvelopeInvalido"));
    }

    [Fact]
    public async Task JaAberto_RespondeJaAberto()
    {
        _exec.ResultadoAbrir = ResultadoAbrir.JaAberto;
        var r = await Novo().ProcessarAsync(Cmd("c1", "abrir_steam"), default);
        Assert.Equal("ja_aberto", r!.Resultado);
    }

    [Fact]
    public async Task ResultadoErro_RespondeErroComMensagem()
    {
        _exec.ResultadoAbrir = ResultadoAbrir.Erro("não achei");
        var r = await Novo().ProcessarAsync(Cmd("c1", "abrir_steam"), default);
        Assert.Equal("erro", r!.Resultado);
        Assert.Equal("não achei", r.Mensagem);
    }

    [Fact]
    public async Task ExecutorLanca_RespondeErroELoga()
    {
        _exec.Lancar = new InvalidOperationException("quebrou");
        var r = await Novo().ProcessarAsync(Cmd("c1", "abrir_claude"), default);
        Assert.Equal("erro", r!.Resultado);
        Assert.False(string.IsNullOrEmpty(r.Mensagem));
        Assert.NotEmpty(_log.Erros);
    }

    [Fact]
    public async Task DesligarQueFalha_LogaErroSemLancar()
    {
        var p = Novo();
        await p.ProcessarAsync(Cmd("c1", "desligar"), default);
        _exec.Lancar = new InvalidOperationException("x");
        await p.ExecutarPendenteAsync();
        Assert.NotEmpty(_log.Erros);
    }

    private sealed class ExecutorFalso : IExecutorDoSistema
    {
        public List<string> Chamadas { get; } = [];
        public ResultadoAbrir ResultadoAbrir { get; set; } = ResultadoAbrir.Ok;
        public Exception? Lancar { get; set; }

        public Task DesligarAsync() { Chamadas.Add("desligar"); return Falha(); }
        public Task ReiniciarAsync() { Chamadas.Add("reiniciar"); return Falha(); }
        public Task<ResultadoAbrir> AbrirSteamAsync(CancellationToken ct) { Chamadas.Add("steam"); Falha(); return Task.FromResult(ResultadoAbrir); }
        public Task<ResultadoAbrir> AbrirClaudeAsync(CancellationToken ct) { Chamadas.Add("claude"); Falha(); return Task.FromResult(ResultadoAbrir); }
        private Task Falha() => Lancar is null ? Task.CompletedTask : throw Lancar;
    }

    private sealed class LogFalso : ILog
    {
        public List<string> Avisos { get; } = [];
        public List<string> Erros { get; } = [];
        public void Info(string m) { }
        public void Aviso(string m) => Avisos.Add(m);
        public void Erro(string m) => Erros.Add(m);
    }
}
