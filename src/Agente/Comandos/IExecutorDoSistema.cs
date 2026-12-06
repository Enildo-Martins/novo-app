namespace Agente.Comandos;

/// <summary>Resultado de abrir um programa: Ok, JaAberto ou Erro (com mensagem).</summary>
public sealed record ResultadoAbrir(string Valor, string? Mensagem = null)
{
    public static readonly ResultadoAbrir Ok = new("ok");
    public static readonly ResultadoAbrir JaAberto = new("ja_aberto");
    public static ResultadoAbrir Erro(string mensagem) => new("erro", mensagem);
}

/// <summary>Ações reais no Windows (R18). Implementação real na T9.</summary>
public interface IExecutorDoSistema
{
    Task DesligarAsync();
    Task ReiniciarAsync();
    Task<ResultadoAbrir> AbrirSteamAsync(CancellationToken ct);
    Task<ResultadoAbrir> AbrirClaudeAsync(CancellationToken ct);
}
