using Agente.Metricas;
using Agente.Protocolo;
using Microsoft.Extensions.Time.Testing;

namespace Agente.Tests.Metricas;

public class ColetorDeMetricasTests
{
    private sealed class Sensores(Func<Leitura> f) : IFonteDeSensores { public Leitura Ler() => f(); }
    private sealed class Discos(Func<IReadOnlyList<Disco>> f) : IFonteDeDiscos { public IReadOnlyList<Disco> Listar() => f(); }

    private static readonly FakeTimeProvider Tempo = new(DateTimeOffset.FromUnixTimeMilliseconds(1_700_000_000_000));

    [Fact]
    public void MontaStatusComOsValores()
    {
        var c = new ColetorDeMetricas(
            new Sensores(() => new Leitura(55.5, 60, 12.3, 45)),
            new Discos(() => [new Disco("C:", 100.5, 500)]), Tempo);
        var s = c.Coletar();
        Assert.Equal(55.5, s.CpuTempC);
        Assert.Equal(60, s.GpuTempC);
        Assert.Equal(12.3, s.CpuUsoPct);
        Assert.Equal(45, s.MemUsoPct);
        Assert.Equal(1_700_000_000_000, s.Ts);
        Assert.False(string.IsNullOrEmpty(s.Id));
        Assert.Single(s.Discos);
    }

    [Fact]
    public void SensoresNulosViramNull()
    {
        var c = new ColetorDeMetricas(new Sensores(() => new Leitura(null, null, null, null)), new Discos(() => []), Tempo);
        var s = c.Coletar();
        Assert.Null(s.CpuTempC);
        Assert.Null(s.GpuTempC);
        Assert.Equal(0, s.CpuUsoPct);
    }

    [Fact]
    public void FonteDeSensoresQueLancaNaoDerruba()
    {
        var c = new ColetorDeMetricas(new Sensores(() => throw new InvalidOperationException()),
            new Discos(() => [new Disco("D:", 1, 2)]), Tempo);
        var s = c.Coletar();
        Assert.Null(s.CpuTempC);
        Assert.Single(s.Discos);
    }

    [Fact]
    public void FonteDeDiscosQueLancaDevolveListaVazia()
    {
        var c = new ColetorDeMetricas(new Sensores(() => new Leitura(50, null, 1, 2)),
            new Discos(() => throw new IOException()), Tempo);
        var s = c.Coletar();
        Assert.Empty(s.Discos);
        Assert.Equal(50, s.CpuTempC);
    }

    [Fact]
    public void DiscosReaisTemUmaCasaDecimal()
    {
        foreach (var d in new FonteDeDiscosDriveInfo().Listar())
        {
            Assert.Equal(Math.Round(d.LivreGB, 1), d.LivreGB);
            Assert.Equal(Math.Round(d.TotalGB, 1), d.TotalGB);
            Assert.Matches(@"^[A-Za-z]:$", d.Nome);
        }
    }
}
