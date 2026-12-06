using Agente.Protocolo;

namespace Agente.Metricas;

public sealed record Leitura(double? CpuTempC, double? GpuTempC, double? CpuUsoPct, double? MemUsoPct);

public interface IFonteDeSensores
{
    Leitura Ler();
}

public interface IFonteDeDiscos
{
    IReadOnlyList<Disco> Listar();
}

/// <summary>Discos fixos prontos via DriveInfo.</summary>
public sealed class FonteDeDiscosDriveInfo : IFonteDeDiscos
{
    public IReadOnlyList<Disco> Listar()
    {
        var lista = new List<Disco>();
        foreach (var d in DriveInfo.GetDrives())
        {
            try
            {
                if (d.DriveType != DriveType.Fixed || !d.IsReady) continue;
                lista.Add(new Disco(
                    d.Name.TrimEnd('\\', '/'),
                    Math.Round(d.AvailableFreeSpace / 1073741824.0, 1),
                    Math.Round(d.TotalSize / 1073741824.0, 1)));
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
        return lista;
    }
}
