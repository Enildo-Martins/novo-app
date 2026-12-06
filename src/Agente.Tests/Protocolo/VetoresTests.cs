using System.Text.Json;
using Agente.Protocolo;

namespace Agente.Tests.Protocolo;

public class VetoresTests
{
    private const string Pc = "controlepc/0123456789abcdef/";

    /// <summary>Gera vetores novos (não é teste; usado uma vez para colar o resultado em vetores.json).</summary>
    public static string GerarVetores()
    {
        var chave = Chave.Gerar();
        var itens = new[]
        {
            (Pc + "status", "{\"id\":\"6f1c2b9e-1d3a-4c55-9a52-0b1c7d2e8f10\",\"ts\":1765030000000,\"cpuTempC\":52.5,\"gpuTempC\":null,\"cpuUsoPct\":12.3,\"memUsoPct\":41.0,\"discos\":[{\"nome\":\"C:\",\"livreGB\":120.4,\"totalGB\":476.3}]}"),
            (Pc + "cmd", "{\"id\":\"0a8f3c11-7b64-4e0d-8f3a-5d9e2c4b6a71\",\"ts\":1765030005000,\"acao\":\"abrir_steam\"}"),
            (Pc + "resp", "{\"id\":\"c3d2e1f0-9a8b-4c7d-a6e5-f4d3c2b1a0e9\",\"ts\":1765030006000,\"ref\":\"0a8f3c11-7b64-4e0d-8f3a-5d9e2c4b6a71\",\"acao\":\"abrir_steam\",\"resultado\":\"ok\"}"),
        };
        var lista = itens.Select(i => new Dictionary<string, string>
        {
            ["chave"] = Chave.ParaBase64(chave),
            ["topico"] = i.Item1,
            ["envelope"] = Envelope.Selar(chave, i.Item1, i.Item2),
            ["texto"] = i.Item2,
        });
        return JsonSerializer.Serialize(lista, new JsonSerializerOptions { WriteIndented = true });
    }

    [Fact]
    public void CadaVetorDoArquivo_AbreComASuaChave()
    {
        var caminho = Path.Combine(AppContext.BaseDirectory, "Protocolo", "vetores.json");
        var vetores = JsonSerializer.Deserialize<List<Dictionary<string, string>>>(File.ReadAllText(caminho))!;
        Assert.Equal(3, vetores.Count);
        foreach (var v in vetores)
        {
            Assert.True(Envelope.TentarAbrir(Chave.DeBase64(v["chave"]), v["topico"], v["envelope"], out var texto));
            Assert.Equal(v["texto"], texto);
        }
    }

    [Fact]
    public void VetorGeradoPeloDart_AbreNoDotNet()
    {
        var caminho = Path.Combine(AppContext.BaseDirectory, "Protocolo", "vetores_dart.json");
        var vetores = JsonSerializer.Deserialize<List<Dictionary<string, string>>>(File.ReadAllText(caminho))!;
        Assert.NotEmpty(vetores);
        foreach (var v in vetores)
        {
            Assert.True(Envelope.TentarAbrir(Chave.DeBase64(v["chave"]), v["topico"], v["envelope"], out var texto));
            Assert.Equal(v["texto"], texto);
        }
    }
}
