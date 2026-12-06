using Agente.Protocolo;

namespace Agente.Metricas;

public sealed class ColetorDeMetricas(IFonteDeSensores sensores, IFonteDeDiscos discos, TimeProvider tempo)
{
    public Status Coletar()
    {
        Leitura l;
        try { l = sensores.Ler(); }
        catch { l = new Leitura(null, null, null, null); }

        IReadOnlyList<Disco> d;
        try { d = discos.Listar(); }
        catch { d = []; }

        // CpuUsoPct/MemUsoPct não são anuláveis no protocolo: sem leitura vira 0.
        return new Status(
            Guid.NewGuid().ToString(),
            tempo.GetUtcNow().ToUnixTimeMilliseconds(),
            l.CpuTempC, l.GpuTempC, l.CpuUsoPct ?? 0, l.MemUsoPct ?? 0, d);
    }
}
