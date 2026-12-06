using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Agente.Config;

/// <summary>Guarda a configuração em disco cifrada com DPAPI (só o mesmo usuário do Windows abre).</summary>
public sealed class ArmazemDeConfig
{
    private static readonly byte[] Entropia = Encoding.UTF8.GetBytes("novo-app/agente/config/v1");

    private readonly string _caminho;

    public ArmazemDeConfig(string? caminho = null) => _caminho = caminho ?? CaminhoPadrao;

    public static string PastaPadrao => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "novo-app");

    public static string CaminhoPadrao => Path.Combine(PastaPadrao, "config.dat");

    public void Salvar(ConfigAgente config)
    {
        var json = JsonSerializer.SerializeToUtf8Bytes(config);
        var cifrado = ProtectedData.Protect(json, Entropia, DataProtectionScope.CurrentUser);
        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(_caminho))!);
        File.WriteAllBytes(_caminho, cifrado);
    }

    /// <summary>Config salva, ou null se o arquivo não existe ou está ilegível/corrompido.</summary>
    public ConfigAgente? Carregar()
    {
        try
        {
            if (!File.Exists(_caminho)) return null;
            var json = ProtectedData.Unprotect(File.ReadAllBytes(_caminho), Entropia, DataProtectionScope.CurrentUser);
            return JsonSerializer.Deserialize<ConfigAgente>(json);
        }
        catch (Exception e) when (e is CryptographicException or JsonException or IOException
                                      or UnauthorizedAccessException or NotSupportedException)
        {
            return null;
        }
    }
}
