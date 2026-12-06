namespace Agente.Comandos;

/// <summary>Como abrir um app: alvo passado ao explorer.exe e nome do processo (sem .exe).</summary>
public sealed record AppAlvo(string Alvo, string Processo);

/// <summary>Configuração dos apps que os modos abrem (R14/R15).</summary>
public sealed record ConfigApps(AppAlvo Steam, AppAlvo Claude)
{
    public static readonly ConfigApps Padrao = new(
        new AppAlvo("steam://open/main", "steam"),
        new AppAlvo(@"shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude", "claude"));
}
