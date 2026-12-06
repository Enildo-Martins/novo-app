using System.Text.Json;
using Agente.Comandos;
using Agente.Config;
using Agente.Metricas;
using Agente.Mqtt;
using Agente.Protocolo;
using Microsoft.Extensions.Time.Testing;

namespace Agente.Tests.Mqtt;

public class ServicoDoAgenteTests : IAsyncLifetime
{
    private const string PcId = "0123456789abcdef";
    private const string Senha = "senha-super-secreta-123";
    private static readonly string Pre = $"controlepc/{PcId}/";
    private readonly byte[] _chave = Chave.Gerar();
    private readonly FakeTimeProvider _tempo = new(new DateTimeOffset(2026, 12, 6, 12, 0, 0, TimeSpan.Zero));
    private readonly ConexaoFalsa _conexao = new();
    private readonly LogFalso _log = new();
    private readonly ExecutorFalso _exec = new();
    private readonly CancellationTokenSource _parar = new();
    private ServicoDoAgente _servico = null!;
    private Task _rodando = Task.CompletedTask;

    public Task InitializeAsync()
    {
        var config = new ConfigAgente("broker.exemplo.com", 8883, "agente", Senha, "celular", "outra-senha",
            PcId, _chave, ConfigApps.Padrao);
        var coletor = new ColetorDeMetricas(new SensoresFalsos(), new DiscosFalsos(), _tempo);
        var processador = new ProcessadorDeComandos(
            new ValidadorDeComandos(_chave, Pre + "cmd", _tempo), _exec, _log, _tempo);
        _servico = new ServicoDoAgente(config, coletor, processador, _log, _tempo, _conexao);
        return Task.CompletedTask;
    }

    public async Task DisposeAsync()
    {
        _parar.Cancel();
        try { await _rodando.WaitAsync(TimeSpan.FromSeconds(5)); } catch { }
        await _servico.DisposeAsync();
    }

    private void Iniciar() => _rodando = Task.Run(() => _servico.RodarAsync(_parar.Token));

    private async Task Espera(Func<bool> condicao)
    {
        for (var i = 0; i < 500 && !condicao(); i++) await Task.Delay(10);
        Assert.True(condicao(), "condição não atingida a tempo");
    }

    private async Task Avancar(TimeSpan total)
    {
        for (var t = TimeSpan.Zero; t < total; t += TimeSpan.FromSeconds(1))
        {
            _tempo.Advance(TimeSpan.FromSeconds(1));
            await Task.Delay(2);
        }
    }

    private List<Pub> Pubs(string topico) => _conexao.Publicacoes.Where(p => p.Topico == topico).ToList();

    private string Cmd(string id, string acao) => Envelope.Selar(_chave, Pre + "cmd",
        JsonSerializer.Serialize(new { id, ts = _tempo.GetUtcNow().ToUnixTimeMilliseconds(), acao }));

    [Fact]
    public async Task AoConectar_PublicaOnlineRetidoEAssinaCmd()
    {
        Iniciar();
        await Espera(() => _conexao.Assinaturas.Count == 1);
        var on = Pubs(Pre + "online").First();
        Assert.Equal("on", on.Payload);
        Assert.True(on.Retido);
        Assert.Equal(1, on.Qos);
        Assert.Equal((Pre + "cmd", 1), _conexao.Assinaturas[0]);
    }

    [Fact]
    public async Task Opcoes_TemLastWillOffRetidoEClientId()
    {
        Iniciar();
        await Espera(() => _conexao.Opcoes is not null);
        var o = _conexao.Opcoes!;
        Assert.Equal(Pre + "online", o.WillTopico);
        Assert.Equal("off", o.WillPayload);
        Assert.True(o.WillRetido);
        Assert.Equal(1, o.WillQos);
        Assert.Equal($"agente-{PcId}", o.ClientId);
        Assert.Equal(30, o.KeepAliveSegundos);
        Assert.Equal(8883, o.Porta);
    }

    [Fact]
    public async Task Status_PublicadoACada10sSelado()
    {
        Iniciar();
        await Espera(() => Pubs(Pre + "status").Count == 1);
        await Avancar(TimeSpan.FromSeconds(10));
        await Espera(() => Pubs(Pre + "status").Count == 2);
        await Avancar(TimeSpan.FromSeconds(10));
        await Espera(() => Pubs(Pre + "status").Count == 3);

        var p = Pubs(Pre + "status").Last();
        Assert.True(p.Retido);
        Assert.Equal(0, p.Qos);
        Assert.True(Envelope.TentarAbrir(_chave, Pre + "status", p.Payload, out var claro));
        var s = JsonSerializer.Deserialize<Status>(claro!, JsonProtocolo.Opcoes)!;
        Assert.Equal(52.5, s.CpuTempC);
        Assert.False(Envelope.TentarAbrir(_chave, Pre + "cmd", p.Payload, out _));
    }

    [Fact]
    public async Task ComandoValido_PublicaRespostaSeladaEDepoisExecutaPendente()
    {
        Iniciar();
        await Espera(() => _conexao.Assinaturas.Count == 1);
        await _conexao.Receber(Pre + "cmd", Cmd("c1", "desligar"));

        await Espera(() => Pubs(Pre + "resp").Count == 1 && _exec.Chamadas.Count == 1);
        var r = Pubs(Pre + "resp").Single();
        Assert.False(r.Retido);
        Assert.Equal(1, r.Qos);
        Assert.True(Envelope.TentarAbrir(_chave, Pre + "resp", r.Payload, out var claro));
        var resp = JsonSerializer.Deserialize<Resposta>(claro!, JsonProtocolo.Opcoes)!;
        Assert.Equal("c1", resp.Ref);
        Assert.Equal("ok", resp.Resultado);
        Assert.Equal(new[] { "desligar" }, _exec.Chamadas);
    }

    [Fact]
    public async Task ComandoInvalido_NaoPublicaNada()
    {
        Iniciar();
        await Espera(() => _conexao.Assinaturas.Count == 1);
        await _conexao.Receber(Pre + "cmd", "lixo");
        await _conexao.Receber(Pre + "cmd", Cmd("c2", "formatar"));
        // Um comando válido depois prova que os dois anteriores já passaram pela fila (processada em ordem).
        await _conexao.Receber(Pre + "cmd", Cmd("c3", "desligar"));
        await Espera(() => _exec.Chamadas.Count == 1);
        // Só o comando válido gerou resposta e execução; o lixo e a ação desconhecida não geraram nada.
        Assert.Single(Pubs(Pre + "resp"));
        Assert.Equal(new[] { "desligar" }, _exec.Chamadas);
    }

    [Fact]
    public async Task Handler_NaoBloqueiaEnquantoComandoLentoProcessa()
    {
        var liberar = new TaskCompletionSource<ResultadoAbrir>(TaskCreationOptions.RunContinuationsAsynchronously);
        _exec.AbrirSteam = _ => liberar.Task;
        Iniciar();
        await Espera(() => _conexao.Assinaturas.Count == 1);

        // Se o handler esperasse o app abrir, esta chamada nunca retornaria.
        await _conexao.Receber(Pre + "cmd", Cmd("s1", "abrir_steam")).WaitAsync(TimeSpan.FromSeconds(2));
        await _conexao.Receber(Pre + "cmd", Cmd("d1", "desligar")).WaitAsync(TimeSpan.FromSeconds(2));
        await Espera(() => _exec.Chamadas.Contains("steam"));
        Assert.DoesNotContain("desligar", _exec.Chamadas); // ordem: um comando por vez

        liberar.SetResult(ResultadoAbrir.Ok);
        await Espera(() => Pubs(Pre + "resp").Count == 2 && _exec.Chamadas.Contains("desligar"));
    }

    [Fact]
    public async Task Queda_ReconectaComEsperaCrescente()
    {
        Iniciar();
        await Espera(() => _conexao.Conexoes == 1);
        _conexao.FalharConexoes = true;
        await _conexao.Cair();

        // espera 2 s -> tentativa 2 (falha) -> espera 4 s -> tentativa 3 (falha) -> espera 8 s -> tentativa 4
        await Espera(() => _tempo.GetUtcNow() >= DateTimeOffset.MinValue && _log.Infos.Any(i => i.Contains("em 2 s")));
        await Avancar(TimeSpan.FromSeconds(2));
        await Espera(() => _conexao.Conexoes == 2);
        await Espera(() => _log.Infos.Any(i => i.Contains("em 4 s")));
        await Avancar(TimeSpan.FromSeconds(3));
        Assert.Equal(2, _conexao.Conexoes);
        await Avancar(TimeSpan.FromSeconds(1));
        await Espera(() => _conexao.Conexoes == 3);
        await Espera(() => _log.Infos.Any(i => i.Contains("em 8 s")));

        _conexao.FalharConexoes = false;
        await Avancar(TimeSpan.FromSeconds(8));
        await Espera(() => _conexao.Conexoes == 4);
        await Espera(() => Pubs(Pre + "online").Count(p => p.Payload == "on") == 2);
    }

    [Fact]
    public async Task Log_NuncaContemSenha()
    {
        _conexao.FalharConexoes = true;
        _conexao.ErroComSenha = true;
        Iniciar();
        await Espera(() => _log.Todos.Count > 2);
        _parar.Cancel();
        await _rodando.WaitAsync(TimeSpan.FromSeconds(5));
        Assert.DoesNotContain(_log.Todos, l => l.Contains(Senha));
        Assert.DoesNotContain(Senha, new OpcoesMqtt
        {
            Host = "h", Porta = 1, ClientId = "c", Usuario = "u", Senha = Senha, WillTopico = "t", WillPayload = "off",
        }.ToString());
    }

    [Fact]
    public async Task AoParar_PublicaOffEDesconecta()
    {
        Iniciar();
        await Espera(() => _conexao.Assinaturas.Count == 1);
        _parar.Cancel();
        await _rodando.WaitAsync(TimeSpan.FromSeconds(5));
        Assert.Equal("off", Pubs(Pre + "online").Last().Payload);
        Assert.True(_conexao.Desconectou);
    }

    private sealed record Pub(string Topico, string Payload, bool Retido, int Qos);

    private sealed class ConexaoFalsa : IConexaoMqtt
    {
        public event Func<string, string, Task>? MensagemRecebida;
        public event Func<Task>? Desconectado;
        public List<Pub> Publicacoes { get; } = [];
        public List<(string, int)> Assinaturas { get; } = [];
        public OpcoesMqtt? Opcoes;
        public int Conexoes;
        public bool FalharConexoes, ErroComSenha, Desconectou;
        private readonly object _l = new();

        public Task ConectarAsync(OpcoesMqtt opcoes, CancellationToken ct)
        {
            Opcoes = opcoes;
            Interlocked.Increment(ref Conexoes);
            if (FalharConexoes)
                throw new IOException(ErroComSenha ? "falha" : "sem rede");
            return Task.CompletedTask;
        }

        public Task PublicarAsync(string topico, string payload, bool retido, int qos, CancellationToken ct)
        {
            lock (_l) Publicacoes.Add(new Pub(topico, payload, retido, qos));
            return Task.CompletedTask;
        }

        public Task AssinarAsync(string topico, int qos, CancellationToken ct)
        {
            lock (_l) Assinaturas.Add((topico, qos));
            return Task.CompletedTask;
        }

        public Task DesconectarAsync(CancellationToken ct) { Desconectou = true; return Task.CompletedTask; }
        public Task Receber(string t, string p) => MensagemRecebida!(t, p);
        public Task Cair() => Desconectado!();
        public ValueTask DisposeAsync() => ValueTask.CompletedTask;
    }

    private sealed class SensoresFalsos : IFonteDeSensores
    {
        public Leitura Ler() => new(52.5, 47.0, 12.3, 41.0);
    }

    private sealed class DiscosFalsos : IFonteDeDiscos
    {
        public IReadOnlyList<Disco> Listar() => [new Disco("C:", 120.4, 476.3)];
    }

    private sealed class ExecutorFalso : IExecutorDoSistema
    {
        public List<string> Chamadas { get; } = [];
        public Task DesligarAsync() { Chamadas.Add("desligar"); return Task.CompletedTask; }
        public Task ReiniciarAsync() { Chamadas.Add("reiniciar"); return Task.CompletedTask; }
        public Func<CancellationToken, Task<ResultadoAbrir>>? AbrirSteam;
        public Task<ResultadoAbrir> AbrirSteamAsync(CancellationToken ct)
        {
            lock (Chamadas) Chamadas.Add("steam");
            return AbrirSteam is null ? Task.FromResult(ResultadoAbrir.Ok) : AbrirSteam(ct);
        }
        public Task<ResultadoAbrir> AbrirClaudeAsync(CancellationToken ct) { Chamadas.Add("claude"); return Task.FromResult(ResultadoAbrir.Ok); }
    }

    private sealed class LogFalso : ILog
    {
        private readonly object _l = new();
        private readonly List<string> _infos = [], _todos = [];
        public List<string> Infos { get { lock (_l) return [.. _infos]; } }
        public List<string> Todos { get { lock (_l) return [.. _todos]; } }
        private void Add(string m, bool info) { lock (_l) { _todos.Add(m); if (info) _infos.Add(m); } }
        public void Info(string m) => Add(m, true);
        public void Aviso(string m) => Add(m, false);
        public void Erro(string m) => Add(m, false);
    }
}
