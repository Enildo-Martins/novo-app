using System.Security.Cryptography;
using System.Text.Json;
using Agente.Comandos;
using Agente.Protocolo;

namespace Agente.Config;

public static class Pareamento
{
    public static ConfigAgente CriarNovo(string host, int porta, string usuarioAgente, string senhaAgente,
        string usuarioCelular, string senhaCelular) =>
        new(host, porta, usuarioAgente, senhaAgente, usuarioCelular, senhaCelular,
            Convert.ToHexString(RandomNumberGenerator.GetBytes(8)).ToLowerInvariant(),
            Chave.Gerar(), ConfigApps.Padrao);

    /// <summary>JSON do QR (PROTOCOLO.md). Leva as credenciais do celular; nunca a senha do agente.</summary>
    public static string JsonDoQr(ConfigAgente c) => JsonSerializer.Serialize(new
    {
        v = 1,
        host = c.Host,
        porta = c.Porta,
        usuario = c.UsuarioCelular,
        senha = c.SenhaCelular,
        pcId = c.PcId,
        chave = Chave.ParaBase64(c.Chave),
    });
}
