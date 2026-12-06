using System.Text;
using System.Text.Json;
using Agente.Config;
using Agente.Protocolo;

namespace Agente.Tests.Config;

public sealed class ConfigTests : IDisposable
{
    private readonly string _pasta = Path.Combine(Path.GetTempPath(), "novoapp-" + Guid.NewGuid().ToString("N"));
    private string Arquivo => Path.Combine(_pasta, "config.dat");

    public void Dispose() { if (Directory.Exists(_pasta)) Directory.Delete(_pasta, true); }

    private static ConfigAgente Nova() =>
        Pareamento.CriarNovo("x.s1.eu.hivemq.cloud", 8883, "agente", "SenhaAgente#1", "celular", "SenhaCelular#2");

    [Fact]
    public void SalvarECarregarDaAMesmaConfig()
    {
        var c = Nova();
        var armazem = new ArmazemDeConfig(Arquivo);
        armazem.Salvar(c);
        var l = armazem.Carregar();
        Assert.NotNull(l);
        Assert.Equal(c with { Chave = [] }, l with { Chave = [] });
        Assert.Equal(c.Chave, l.Chave);
    }

    [Fact]
    public void ArquivoNaoTemChaveNemSenhasEmTextoPuro()
    {
        var c = Nova();
        new ArmazemDeConfig(Arquivo).Salvar(c);
        var texto = Encoding.Latin1.GetString(File.ReadAllBytes(Arquivo));
        Assert.DoesNotContain(Chave.ParaBase64(c.Chave), texto);
        Assert.DoesNotContain(c.SenhaAgente, texto);
        Assert.DoesNotContain(c.SenhaCelular, texto);
    }

    [Fact]
    public void ArquivoAusenteOuCorrompidoDaNull()
    {
        var armazem = new ArmazemDeConfig(Arquivo);
        Assert.Null(armazem.Carregar());
        Directory.CreateDirectory(_pasta);
        File.WriteAllBytes(Arquivo, [1, 2, 3, 4, 5]);
        Assert.Null(armazem.Carregar());
    }

    [Fact]
    public void CriarNovoGeraPcIdEChaveDiferentesACadaVez()
    {
        var a = Nova();
        var b = Nova();
        Assert.Matches("^[0-9a-f]{16}$", a.PcId);
        Assert.Equal(32, a.Chave.Length);
        Assert.NotEqual(a.PcId, b.PcId);
        Assert.NotEqual(a.Chave, b.Chave);
    }

    [Fact]
    public void JsonDoQrSegueOProtocoloESemSenhaDoAgente()
    {
        var c = Nova();
        var json = Pareamento.JsonDoQr(c);
        using var doc = JsonDocument.Parse(json);
        var r = doc.RootElement;
        Assert.Equal(1, r.GetProperty("v").GetInt32());
        Assert.Equal(c.Host, r.GetProperty("host").GetString());
        Assert.Equal(8883, r.GetProperty("porta").GetInt32());
        Assert.Equal("celular", r.GetProperty("usuario").GetString());
        Assert.Equal(c.SenhaCelular, r.GetProperty("senha").GetString());
        Assert.Equal(c.PcId, r.GetProperty("pcId").GetString());
        Assert.Equal(c.Chave, Convert.FromBase64String(r.GetProperty("chave").GetString()!));
        Assert.Equal(7, r.EnumerateObject().Count());
        Assert.DoesNotContain(c.SenhaAgente, json);
    }
}
