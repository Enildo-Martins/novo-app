using Agente.Comandos;

namespace Agente.Tests.Comandos;

public class LogEmArquivoTests : IDisposable
{
    private readonly string _pasta = Path.Combine(Path.GetTempPath(), "novo-app-log-" + Guid.NewGuid().ToString("N"));

    public void Dispose() { try { Directory.Delete(_pasta, true); } catch (IOException) { } }

    [Fact]
    public void EscreveUmaLinhaPorEvento_CriandoPasta()
    {
        var caminho = Path.Combine(_pasta, "sub", "agente.log");
        var log = new LogEmArquivo(caminho);
        log.Info("um");
        log.Aviso("dois");
        log.Erro("tres");
        var linhas = File.ReadAllLines(caminho);
        Assert.Equal(3, linhas.Length);
        Assert.Contains("INFO", linhas[0]); Assert.EndsWith("um", linhas[0]);
        Assert.Contains("AVISO", linhas[1]);
        Assert.Contains("ERRO", linhas[2]);
        Assert.Matches(@"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}", linhas[0]);
    }

    [Fact]
    public void QuebraDeLinhaNaMensagem_NaoCriaLinhaExtra()
    {
        var caminho = Path.Combine(_pasta, "agente.log");
        new LogEmArquivo(caminho).Info("a\r\nb");
        Assert.Single(File.ReadAllLines(caminho));
    }

    [Fact]
    public void PassandoDoLimite_RotacionaSubstituindoAntigo()
    {
        var caminho = Path.Combine(_pasta, "agente.log");
        var log = new LogEmArquivo(caminho, limiteBytes: 200);
        Directory.CreateDirectory(_pasta);
        File.WriteAllText(caminho + ".1", "antigo");
        for (var i = 0; i < 10; i++) log.Info(new string('x', 50));
        Assert.True(File.Exists(caminho + ".1"));
        Assert.NotEqual("antigo", File.ReadAllText(caminho + ".1"));
        Assert.True(new FileInfo(caminho).Length <= 400);
        Assert.True(File.Exists(caminho));
    }
}
