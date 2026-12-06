namespace Agente.Metricas;

/// <summary>Modo manual (--metricas): coleta uma vez e imprime os valores.</summary>
public static class MetricasManual
{
    public static int Imprimir()
    {
        using var sensores = new FonteLibreHardwareMonitor();
        var coletor = new ColetorDeMetricas(sensores, new FonteDeDiscosDriveInfo(), TimeProvider.System);
        var s = coletor.Coletar();
        Console.WriteLine($"Temperatura da CPU: {Fmt(s.CpuTempC, "°C")}");
        Console.WriteLine($"Temperatura da GPU: {Fmt(s.GpuTempC, "°C")}");
        Console.WriteLine($"Uso da CPU: {s.CpuUsoPct:0.#}%");
        Console.WriteLine($"Uso da memória: {s.MemUsoPct:0.#}%");
        foreach (var d in s.Discos)
        {
            double pct = d.TotalGB > 0 ? d.LivreGB / d.TotalGB * 100 : 0;
            Console.WriteLine($"Disco {d.Nome}: {d.LivreGB:0.0} GB livres de {d.TotalGB:0.0} GB ({pct:0.#}% livre)");
        }
        return 0;
    }

    private static string Fmt(double? v, string un) => v is null ? "indisponível" : $"{v:0.#} {un}";
}
