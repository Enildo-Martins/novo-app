using System.Text;
using MQTTnet;
using MQTTnet.Protocol;

namespace Agente.Mqtt;

/// <summary>Implementação com MQTTnet v5. TLS com a validação padrão do sistema (nunca desligada).</summary>
public sealed class ConexaoMqttNet : IConexaoMqtt
{
    private readonly IMqttClient _cliente = new MqttClientFactory().CreateMqttClient();
    private bool _desconectando;

    public event Func<string, string, Task>? MensagemRecebida;
    public event Func<Task>? Desconectado;

    public ConexaoMqttNet()
    {
        _cliente.ApplicationMessageReceivedAsync += async e =>
        {
            var h = MensagemRecebida;
            if (h is null) return;
            var texto = Encoding.UTF8.GetString(e.ApplicationMessage.Payload);
            await h(e.ApplicationMessage.Topic, texto);
        };
        _cliente.DisconnectedAsync += async _ =>
        {
            if (_desconectando) return;
            var h = Desconectado;
            if (h is not null) await h();
        };
    }

    public async Task ConectarAsync(OpcoesMqtt o, CancellationToken ct)
    {
        // Uma volta anterior pode ter conectado e falhado depois (publicar/assinar): fecha antes, sem avisar "caiu".
        if (_cliente.IsConnected)
        {
            _desconectando = true;
            try { await _cliente.DisconnectAsync(cancellationToken: ct); }
            catch (Exception) when (!ct.IsCancellationRequested) { }
        }
        _desconectando = false;
        var opcoes = new MqttClientOptionsBuilder()
            .WithTcpServer(o.Host, o.Porta)
            .WithClientId(o.ClientId)
            .WithCredentials(o.Usuario, o.Senha)
            .WithCleanSession()
            .WithKeepAlivePeriod(TimeSpan.FromSeconds(o.KeepAliveSegundos))
            .WithTlsOptions(t => t.UseTls())
            .WithWillTopic(o.WillTopico)
            .WithWillPayload(Encoding.UTF8.GetBytes(o.WillPayload))
            .WithWillRetain(o.WillRetido)
            .WithWillQualityOfServiceLevel((MqttQualityOfServiceLevel)o.WillQos)
            .Build();
        await _cliente.ConnectAsync(opcoes, ct);
    }

    public Task PublicarAsync(string topico, string payload, bool retido, int qos, CancellationToken ct)
    {
        var msg = new MqttApplicationMessageBuilder()
            .WithTopic(topico)
            .WithPayload(Encoding.UTF8.GetBytes(payload))
            .WithRetainFlag(retido)
            .WithQualityOfServiceLevel((MqttQualityOfServiceLevel)qos)
            .Build();
        return _cliente.PublishAsync(msg, ct);
    }

    public async Task AssinarAsync(string topico, int qos, CancellationToken ct)
    {
        var opcoes = new MqttClientSubscribeOptionsBuilder()
            .WithTopicFilter(topico, (MqttQualityOfServiceLevel)qos)
            .Build();
        await _cliente.SubscribeAsync(opcoes, ct);
    }

    public async Task DesconectarAsync(CancellationToken ct)
    {
        _desconectando = true;
        if (_cliente.IsConnected) await _cliente.DisconnectAsync(cancellationToken: ct);
    }

    public ValueTask DisposeAsync()
    {
        _cliente.Dispose();
        return ValueTask.CompletedTask;
    }
}
