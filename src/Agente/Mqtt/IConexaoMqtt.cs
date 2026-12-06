namespace Agente.Mqtt;

/// <summary>Parâmetros da conexão. Classe (não record) para a senha nunca sair em ToString().</summary>
public sealed class OpcoesMqtt
{
    public required string Host { get; init; }
    public required int Porta { get; init; }
    public required string ClientId { get; init; }
    public required string Usuario { get; init; }
    public required string Senha { get; init; }
    public int KeepAliveSegundos { get; init; } = 30;
    public required string WillTopico { get; init; }
    public required string WillPayload { get; init; }
    public bool WillRetido { get; init; } = true;
    public int WillQos { get; init; } = 1;

    public override string ToString() => $"{Host}:{Porta} ({ClientId})";
}

/// <summary>Cliente MQTT mínimo que o agente usa; permite trocar por um falso nos testes.</summary>
public interface IConexaoMqtt : IAsyncDisposable
{
    /// <summary>Chamado com (tópico, payload em texto) a cada mensagem recebida.</summary>
    event Func<string, string, Task>? MensagemRecebida;

    /// <summary>Chamado quando a conexão cai sem que o agente tenha pedido.</summary>
    event Func<Task>? Desconectado;

    Task ConectarAsync(OpcoesMqtt opcoes, CancellationToken ct);
    Task PublicarAsync(string topico, string payload, bool retido, int qos, CancellationToken ct);
    Task AssinarAsync(string topico, int qos, CancellationToken ct);
    Task DesconectarAsync(CancellationToken ct);
}
