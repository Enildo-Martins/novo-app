namespace Agente.Protocolo;

/// <summary>Lista fixa de ações aceitas (R18).</summary>
public static class Acoes
{
    public const string Desligar = "desligar";
    public const string Reiniciar = "reiniciar";
    public const string AbrirSteam = "abrir_steam";
    public const string AbrirClaude = "abrir_claude";

    public static readonly IReadOnlyList<string> Todas = [Desligar, Reiniciar, AbrirSteam, AbrirClaude];

    public static bool EhValida(string? acao) => acao is not null && Todas.Contains(acao, StringComparer.Ordinal);
}
