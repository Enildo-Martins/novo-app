using System.Text;
using System.Text.Json;
using Agente.Protocolo;

namespace Agente.Tests.Protocolo;

public class EnvelopeTests
{
    private const string Topico = "controlepc/0123456789abcdef/cmd";

    [Fact]
    public void SelarEAbrir_DevolveOMesmoTexto()
    {
        var chave = Chave.Gerar();
        var env = Envelope.Selar(chave, Topico, "olá, mundo ✓");
        Assert.True(Envelope.TentarAbrir(chave, Topico, env, out var texto));
        Assert.Equal("olá, mundo ✓", texto);
    }

    [Fact]
    public void ChaveErrada_Falha()
    {
        var env = Envelope.Selar(Chave.Gerar(), Topico, "x");
        Assert.False(Envelope.TentarAbrir(Chave.Gerar(), Topico, env, out var texto));
        Assert.Null(texto);
    }

    [Fact]
    public void TopicoDiferente_Falha()
    {
        var chave = Chave.Gerar();
        var env = Envelope.Selar(chave, Topico, "x");
        Assert.False(Envelope.TentarAbrir(chave, "controlepc/0123456789abcdef/resp", env, out _));
    }

    [Fact]
    public void ByteAlteradoEmC_Falha()
    {
        var chave = Chave.Gerar();
        var env = Envelope.Selar(chave, Topico, "texto qualquer");
        var obj = JsonDocument.Parse(env).RootElement;
        var c = Convert.FromBase64String(obj.GetProperty("c").GetString()!);
        c[0] ^= 0x01;
        var adulterado = Montar(1, obj.GetProperty("n").GetString()!, Convert.ToBase64String(c));
        Assert.False(Envelope.TentarAbrir(chave, Topico, adulterado, out _));
    }

    [Fact]
    public void VersaoDois_Falha()
    {
        var chave = Chave.Gerar();
        var obj = JsonDocument.Parse(Envelope.Selar(chave, Topico, "x")).RootElement;
        var env = Montar(2, obj.GetProperty("n").GetString()!, obj.GetProperty("c").GetString()!);
        Assert.False(Envelope.TentarAbrir(chave, Topico, env, out _));
    }

    [Theory]
    [InlineData("isto não é json")]
    [InlineData("")]
    [InlineData("null")]
    [InlineData("[1,2]")]
    [InlineData("{}")]
    [InlineData("{\"v\":1,\"n\":\"!!!\",\"c\":\"!!!\"}")]
    [InlineData("{\"v\":1,\"n\":\"AAAA\",\"c\":\"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\"}")] // nonce de 3 bytes
    [InlineData("{\"v\":\"1\",\"n\":1,\"c\":2}")]
    public void EntradaRuim_RetornaFalseSemExcecao(string json)
    {
        Assert.False(Envelope.TentarAbrir(Chave.Gerar(), Topico, json, out var texto));
        Assert.Null(texto);
    }

    [Fact]
    public void CifradoCurtoDemais_Falha()
    {
        var env = Montar(1, Convert.ToBase64String(new byte[12]), Convert.ToBase64String(new byte[5]));
        Assert.False(Envelope.TentarAbrir(Chave.Gerar(), Topico, env, out _));
    }

    [Fact]
    public void DoisSelosDoMesmoTexto_Diferem()
    {
        var chave = Chave.Gerar();
        Assert.NotEqual(Envelope.Selar(chave, Topico, "igual"), Envelope.Selar(chave, Topico, "igual"));
    }

    [Fact]
    public void ChaveComTamanhoErrado_LancaArgumentException()
    {
        Assert.Throws<ArgumentException>(() => Envelope.Selar(new byte[16], Topico, "x"));
        Assert.Throws<ArgumentException>(() => Envelope.TentarAbrir(new byte[16], Topico, "{}", out _));
    }

    [Fact]
    public void Chave_RoundTripBase64()
    {
        var chave = Chave.Gerar();
        Assert.Equal(32, chave.Length);
        Assert.Equal(chave, Chave.DeBase64(Chave.ParaBase64(chave)));
    }

    private static string Montar(int v, string n, string c) =>
        JsonSerializer.Serialize(new { v, n, c });
}
