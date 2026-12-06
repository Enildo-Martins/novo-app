using LibreHardwareMonitor.Hardware;

namespace Agente.Metricas;

/// <summary>Sensores via LibreHardwareMonitorLib. Sensor ausente ou com erro vira null.</summary>
public sealed class FonteLibreHardwareMonitor : IFonteDeSensores, IDisposable
{
    private readonly Computer? _pc;

    public FonteLibreHardwareMonitor()
    {
        try
        {
            _pc = new Computer { IsCpuEnabled = true, IsGpuEnabled = true, IsMemoryEnabled = true };
            _pc.Open();
        }
        catch
        {
            _pc = null;
        }
    }

    public Leitura Ler()
    {
        if (_pc is null) return new Leitura(null, null, null, null);
        var sensores = new List<(IHardware Hw, ISensor S)>();
        try
        {
            foreach (var hw in _pc.Hardware) Coletar(hw, sensores);
        }
        catch
        {
            // segue com o que já foi coletado
        }

        var cpu = sensores.Where(x => x.Hw.HardwareType == HardwareType.Cpu).Select(x => x.S).ToList();
        var gpu = sensores.Where(x => x.Hw.HardwareType is HardwareType.GpuNvidia or HardwareType.GpuAmd or HardwareType.GpuIntel)
            .Select(x => x.S).ToList();
        var mem = sensores.Where(x => x.Hw.HardwareType == HardwareType.Memory).Select(x => x.S).ToList();

        return new Leitura(
            CpuTemp(cpu),
            Valor(gpu, SensorType.Temperature, "GPU Core"),
            Valor(cpu, SensorType.Load, "CPU Total"),
            Valor(mem, SensorType.Load, "Memory"));
    }

    private static void Coletar(IHardware hw, List<(IHardware, ISensor)> saida)
    {
        try
        {
            hw.Update();
            foreach (var s in hw.Sensors) saida.Add((hw, s));
            foreach (var sub in hw.SubHardware) Coletar(sub, saida);
        }
        catch
        {
            // hardware com falha é ignorado
        }
    }

    private static double? Valor(List<ISensor> sensores, SensorType tipo, string nome) =>
        sensores.FirstOrDefault(s => s.SensorType == tipo && s.Name == nome)?.Value is float v
            && !(tipo == SensorType.Temperature && v <= 0) // 0 °C = leitura inválida (sem admin/PawnIO)
            ? v : null;

    private static double? CpuTemp(List<ISensor> cpu)
    {
        foreach (var nome in new[] { "CPU Package", "Core (Tctl/Tdie)" })
        {
            var v = Valor(cpu, SensorType.Temperature, nome);
            if (v is not null) return v;
        }
        var nucleos = cpu.Where(s => s.SensorType == SensorType.Temperature && s.Value > 0
            && s.Name.StartsWith("Core", StringComparison.OrdinalIgnoreCase)).Select(s => (double)s.Value!.Value).ToList();
        return nucleos.Count > 0 ? nucleos.Max() : null;
    }

    public void Dispose()
    {
        try { _pc?.Close(); } catch { }
    }
}
