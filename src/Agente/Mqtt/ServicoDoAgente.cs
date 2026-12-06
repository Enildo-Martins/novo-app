using System.Text.Json;
using System.Threading.Channels;
using Agente.Comandos;
using Agente.Config;
using Agente.Metricas;
using Agente.Protocolo;

namespace Agente.Mqtt;

/// <summary>Mantém o agente conectado ao broker: online, status a cada 10 s e comandos (R5, R21).</summary>
public sealed class ServicoDoAgente : IAsyncDisposable
{
    public static readonly TimeSpan IntervaloStatus = TimeSpan.FromSeconds(10);
    private static readonly TimeSpan EsperaMaxima = TimeSpan.FromSeconds(60);

    private readonly ConfigAgente _config;
    private readonly ColetorDeMetricas _coletor;
    private readonly ProcessadorDeComandos _processador;
    private readonly ILog _log;
    private readonly TimeProvider _tempo;
    private readonly IConexaoMqtt _conexao;
    private readonly string _prefixo;
    private readonly SemaphoreSlim _comandos = new(1, 1);
    // Fila de comandos: o handler do MQTTnet só enfileira; o consumidor processa um por vez, em ordem.
    private readonly Channel<string> _fila = Channel.CreateBounded<string>(
        new BoundedChannelOptions(32) { FullMode = BoundedChannelFullMode.Wait, SingleReader = true });
    private TaskCompletionSource _caiu = NovoTcs();
    private CancellationToken _ctRodando;

    public ServicoDoAgente(ConfigAgente config, ColetorDeMetricas coletor, ProcessadorDeComandos processador,
        ILog log, TimeProvider tempo, IConexaoMqtt conexao)
    {
        _config = config;
        _coletor = coletor;
        _processador = processador;
        _log = log;
        _tempo = tempo;
        _conexao = conexao;
        _prefixo = $"controlepc/{config.PcId}/";
        _conexao.MensagemRecebida += AoReceberAsync;
        _conexao.Desconectado += AoDesconectarAsync;
    }

    public string TopicoOnline => _prefixo + "online";
    public string TopicoStatus => _prefixo + "status";
    public string TopicoCmd => _prefixo + "cmd";
    public string TopicoResp => _prefixo + "resp";

    private static TaskCompletionSource NovoTcs() => new(TaskCreationOptions.RunContinuationsAsynchronously);

    private OpcoesMqtt Opcoes() => new()
    {
        Host = _config.Host,
        Porta = _config.Porta,
        ClientId = $"agente-{_config.PcId}",
        Usuario = _config.UsuarioAgente,
        Senha = _config.SenhaAgente,
        KeepAliveSegundos = 30,
        WillTopico = TopicoOnline,
        WillPayload = "off",
        WillRetido = true,
        WillQos = 1,
    };

    /// <summary>Roda até o token ser cancelado; reconecta sozinho com espera crescente (2, 4, … 60 s).</summary>
    public async Task RodarAsync(CancellationToken ct)
    {
        _ctRodando = ct;
        var espera = TimeSpan.FromSeconds(2);
        var consumidor = Task.Run(() => ConsumirComandosAsync(ct), CancellationToken.None);
        try
        {
            while (!ct.IsCancellationRequested)
            {
                try
                {
                    await ConectarAsync(ct);
                    espera = TimeSpan.FromSeconds(2);
                    await PublicarStatusEmLoopAsync(ct);
                }
                catch (Exception e) when (e is not OperationCanceledException)
                {
                    _log.Erro($"Falha na conexão com o broker: {e.GetType().Name}: {e.Message}");
                }

                if (ct.IsCancellationRequested) break;
                _log.Info($"Nova tentativa de conexão em {espera.TotalSeconds:0} s.");
                await Task.Delay(espera, _tempo, ct);
                espera = TimeSpan.FromSeconds(Math.Min(espera.TotalSeconds * 2, EsperaMaxima.TotalSeconds));
            }
        }
        catch (OperationCanceledException) { }
        finally
        {
            await EncerrarAsync();
            try { await consumidor; } catch (OperationCanceledException) { }
        }
    }

    /// <summary>Para --conectar-teste: conecta, publica online e um status, e desconecta.</summary>
    public async Task TestarUmaVezAsync(CancellationToken ct)
    {
        await ConectarAsync(ct);
        await PublicarStatusAsync(ct);
        await EncerrarAsync();
    }

    private async Task ConectarAsync(CancellationToken ct)
    {
        _caiu = NovoTcs();
        _log.Info($"Conectando ao broker {_config.Host}:{_config.Porta}...");
        await _conexao.ConectarAsync(Opcoes(), ct);
        await _conexao.PublicarAsync(TopicoOnline, "on", retido: true, qos: 1, ct);
        await _conexao.AssinarAsync(TopicoCmd, 1, ct);
        _log.Info("Conectado ao broker.");
    }

    private async Task PublicarStatusEmLoopAsync(CancellationToken ct)
    {
        await PublicarStatusSeguroAsync(ct);
        using var timer = new PeriodicTimer(IntervaloStatus, _tempo);
        while (true)
        {
            var tick = timer.WaitForNextTickAsync(ct).AsTask();
            var fim = await Task.WhenAny(tick, _caiu.Task);
            if (fim == _caiu.Task)
            {
                _log.Aviso("Conexão com o broker perdida.");
                return;
            }
            if (!await tick) return;
            await PublicarStatusSeguroAsync(ct);
        }
    }

    private async Task PublicarStatusSeguroAsync(CancellationToken ct)
    {
        try { await PublicarStatusAsync(ct); }
        catch (Exception e) when (e is not OperationCanceledException)
        {
            _log.Aviso($"Não consegui publicar o status: {e.GetType().Name}: {e.Message}");
        }
    }

    private Task PublicarStatusAsync(CancellationToken ct)
    {
        var json = JsonSerializer.Serialize(_coletor.Coletar(), JsonProtocolo.Opcoes);
        return _conexao.PublicarAsync(TopicoStatus, Envelope.Selar(_config.Chave, TopicoStatus, json),
            retido: true, qos: 0, ct);
    }

    private Task AoReceberAsync(string topico, string payload)
    {
        if (topico != TopicoCmd) return Task.CompletedTask;
        if (!_fila.Writer.TryWrite(payload))
            _log.Aviso("Fila de comandos cheia; comando descartado.");
        return Task.CompletedTask;
    }

    private async Task ConsumirComandosAsync(CancellationToken ct)
    {
        try
        {
            await foreach (var payload in _fila.Reader.ReadAllAsync(ct))
                await TratarComandoAsync(payload);
        }
        catch (OperationCanceledException) { }
    }

    private async Task TratarComandoAsync(string payload)
    {
        await _comandos.WaitAsync();
        try
        {
            var resposta = await _processador.ProcessarAsync(payload, _ctRodando);
            if (resposta is not null)
            {
                var json = JsonSerializer.Serialize(resposta, JsonProtocolo.Opcoes);
                await _conexao.PublicarAsync(TopicoResp, Envelope.Selar(_config.Chave, TopicoResp, json),
                    retido: false, qos: 1, _ctRodando);
            }
            await _processador.ExecutarPendenteAsync();
        }
        catch (Exception e) when (e is not OperationCanceledException)
        {
            _log.Erro($"Falha ao tratar comando: {e.GetType().Name}: {e.Message}");
        }
        finally { _comandos.Release(); }
    }

    private Task AoDesconectarAsync()
    {
        _caiu.TrySetResult();
        return Task.CompletedTask;
    }

    private async Task EncerrarAsync()
    {
        using var limite = new CancellationTokenSource(TimeSpan.FromSeconds(5));
        try
        {
            await _conexao.PublicarAsync(TopicoOnline, "off", retido: true, qos: 1, limite.Token);
            await _conexao.DesconectarAsync(limite.Token);
        }
        catch (Exception e)
        {
            _log.Aviso($"Encerramento sem publicar off ({e.GetType().Name}); o last will cobre.");
        }
    }

    public async ValueTask DisposeAsync()
    {
        _conexao.MensagemRecebida -= AoReceberAsync;
        _conexao.Desconectado -= AoDesconectarAsync;
        await _conexao.DisposeAsync();
        _comandos.Dispose();
    }
}
