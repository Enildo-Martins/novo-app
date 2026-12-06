using System.Text.Json;
using Agente.Protocolo;
using Microsoft.Extensions.Time.Testing;

namespace Agente.Tests.Protocolo;

public class ValidadorDeComandosTests
{
    private const string Topico = "controlepc/0123456789abcdef/cmd";
    private readonly byte[] _chave = Chave.Gerar();
    private readonly FakeTimeProvider _tempo = new(new DateTimeOffset(2026, 12, 6, 12, 0, 0, TimeSpan.Zero));

    private ValidadorDeComandos Novo() => new(_chave, Topico, _tempo);

    private string Cmd(string? id = null, int deslocSeg = 0, string acao = "desligar") =>
        Envelope.Selar(_chave, Topico, JsonSerializer.Serialize(new
        {
            id = id ?? Guid.NewGuid().ToString(),
            ts = _tempo.GetUtcNow().AddSeconds(deslocSeg).ToUnixTimeMilliseconds(),
            acao
        }));

    [Fact]
    public void ComandoValido_Aceito()
    {
        var r = Novo().Validar(Cmd(acao: "abrir_steam"));
        Assert.True(r.Valido);
        Assert.Equal("abrir_steam", r.Comando!.Acao);
    }

    [Theory]
    [InlineData(-61, false)]
    [InlineData(61, false)]
    [InlineData(-59, true)]
    [InlineData(59, true)]
    public void Horario(int deslocSeg, bool aceito)
    {
        var r = Novo().Validar(Cmd(deslocSeg: deslocSeg));
        Assert.Equal(aceito, r.Valido);
        if (!aceito) Assert.Equal(MotivoRecusa.ForaDoHorario, r.Motivo);
    }

    [Fact]
    public void IdRepetido_Recusado()
    {
        var v = Novo();
        Assert.True(v.Validar(Cmd(id: "a")).Valido);
        var r = v.Validar(Cmd(id: "a"));
        Assert.Equal(MotivoRecusa.Repetido, r.Motivo);
    }

    [Fact]
    public void MesmoIdDepoisDeCincoMinutosEUmSegundo_Aceito()
    {
        var v = Novo();
        Assert.True(v.Validar(Cmd(id: "a")).Valido);
        _tempo.Advance(TimeSpan.FromSeconds(301));
        Assert.True(v.Validar(Cmd(id: "a")).Valido);
    }

    [Fact]
    public void IdRepetidoDentroDeCincoMinutos_AindaRecusado()
    {
        var v = Novo();
        Assert.True(v.Validar(Cmd(id: "a")).Valido);
        _tempo.Advance(TimeSpan.FromSeconds(299));
        Assert.Equal(MotivoRecusa.Repetido, v.Validar(Cmd(id: "a")).Motivo);
    }

    [Fact]
    public void AcaoDesconhecida_Recusada()
    {
        var r = Novo().Validar(Cmd(acao: "formatar"));
        Assert.Equal(MotivoRecusa.AcaoDesconhecida, r.Motivo);
    }

    [Fact]
    public void SemAcao_ConteudoInvalido()
    {
        var env = Envelope.Selar(_chave, Topico,
            $"{{\"id\":\"x\",\"ts\":{_tempo.GetUtcNow().ToUnixTimeMilliseconds()}}}");
        Assert.Equal(MotivoRecusa.ConteudoInvalido, Novo().Validar(env).Motivo);
    }

    [Fact]
    public void ConteudoNaoJson_ConteudoInvalido()
    {
        var env = Envelope.Selar(_chave, Topico, "lixo");
        Assert.Equal(MotivoRecusa.ConteudoInvalido, Novo().Validar(env).Motivo);
    }

    [Fact]
    public void EnvelopeComOutraChave_EnvelopeInvalido()
    {
        var env = Envelope.Selar(Chave.Gerar(), Topico, "{}");
        Assert.Equal(MotivoRecusa.EnvelopeInvalido, Novo().Validar(env).Motivo);
    }

    [Fact]
    public void RecusaPorHorarioOuEnvelope_NaoEntraNoCacheDeIds()
    {
        var v = Novo();
        Assert.Equal(MotivoRecusa.ForaDoHorario, v.Validar(Cmd(id: "b", deslocSeg: -120)).Motivo);
        // mesmo id, agora dentro do horário: deve ser aceito
        Assert.True(v.Validar(Cmd(id: "b")).Valido);
    }

    [Fact]
    public void AcaoDesconhecida_NaoEntraNoCacheDeIds()
    {
        var v = Novo();
        Assert.Equal(MotivoRecusa.AcaoDesconhecida, v.Validar(Cmd(id: "c", acao: "formatar")).Motivo);
        Assert.True(v.Validar(Cmd(id: "c")).Valido);
    }

    [Fact]
    public void Acoes_ListaFixa()
    {
        foreach (var a in new[] { "desligar", "reiniciar", "abrir_steam", "abrir_claude" })
            Assert.True(Acoes.EhValida(a));
        Assert.False(Acoes.EhValida("formatar"));
        Assert.False(Acoes.EhValida(""));
    }
}
