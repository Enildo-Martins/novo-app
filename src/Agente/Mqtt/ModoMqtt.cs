using Agente.Comandos;
using Agente.Config;
using Agente.Metricas;
using Agente.Protocolo;

namespace Agente.Mqtt;

/// <summary>Monta o serviço real e roda no modo normal ou em --conectar-teste.</summary>
public static class ModoMqtt
{
    public const int CodigoNaoPareado = 2;

    public static async Task<int> ExecutarAsync(bool apenasTeste)
    {
        var log = new LogEmArquivo();
        var config = new ArmazemDeConfig().Carregar();
        if (config is null)
        {
            const string msg = "Agente não pareado: rode --parear";
            log.Erro(msg);
            Console.Error.WriteLine(msg);
            return CodigoNaoPareado;
        }

        using var sensores = new FonteLibreHardwareMonitor();
        var coletor = new ColetorDeMetricas(sensores, new FonteDeDiscosDriveInfo(), TimeProvider.System);
        var validador = new ValidadorDeComandos(config.Chave, $"controlepc/{config.PcId}/cmd");
        var processador = new ProcessadorDeComandos(validador,
            new ExecutorDoSistema(new ProcessosReais(), config: config.Apps), log);
        await using var servico = new ServicoDoAgente(config, coletor, processador, log,
            TimeProvider.System, new ConexaoMqttNet());

        // Sem "using": o ProcessExit dispara depois do fim deste método e não pode achar o token descartado.
        var parar = new CancellationTokenSource();
        Console.CancelKeyPress += (_, e) => { e.Cancel = true; parar.Cancel(); };
        AppDomain.CurrentDomain.ProcessExit += (_, _) => parar.Cancel();

        if (apenasTeste)
        {
            try
            {
                using var limite = CancellationTokenSource.CreateLinkedTokenSource(parar.Token);
                limite.CancelAfter(TimeSpan.FromSeconds(30));
                await servico.TestarUmaVezAsync(limite.Token);
                Console.WriteLine($"Conectado ao broker {config.Host}");
                return 0;
            }
            catch (Exception e)
            {
                Console.Error.WriteLine($"Falha ao conectar em {config.Host}: {e.GetType().Name}: {e.Message}");
                return 1;
            }
        }

        log.Info("Agente iniciado.");
        await servico.RodarAsync(parar.Token);
        log.Info("Agente encerrado.");
        return 0;
    }
}
