using System.Text.Json;

namespace Agente.Protocolo;

public sealed record Disco(string Nome, double LivreGB, double TotalGB);

public sealed record Status(
    string Id, long Ts, double? CpuTempC, double? GpuTempC, double CpuUsoPct, double MemUsoPct, IReadOnlyList<Disco> Discos);

public sealed record Comando(string Id, long Ts, string Acao);

public sealed record Resposta(string Id, long Ts, string Ref, string Acao, string Resultado, string? Mensagem = null);

/// <summary>Opções de JSON do protocolo (camelCase).</summary>
public static class JsonProtocolo
{
    public static readonly JsonSerializerOptions Opcoes = new(JsonSerializerDefaults.Web);
}
