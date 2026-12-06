namespace Agente.Comandos;

/// <summary>Teste manual (--testar &lt;acao&gt;): só abre programas; recusa desligar/reiniciar.</summary>
public static class TesteManual
{
    public static async Task<int> ExecutarAsync(string acao)
    {
        var exec = new ExecutorDoSistema(new ProcessosReais());
        ResultadoAbrir r;
        switch (acao)
        {
            case "abrir_steam": r = await exec.AbrirSteamAsync(CancellationToken.None); break;
            case "abrir_claude": r = await exec.AbrirClaudeAsync(CancellationToken.None); break;
            default:
                Console.Error.WriteLine($"Ação '{acao}' não permitida no teste manual (use abrir_steam ou abrir_claude).");
                return 2;
        }
        Console.WriteLine(r.Mensagem is null ? r.Valor : $"{r.Valor}: {r.Mensagem}");
        return r.Valor == "erro" ? 1 : 0;
    }
}
