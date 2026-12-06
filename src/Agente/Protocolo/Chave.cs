using System.Security.Cryptography;

namespace Agente.Protocolo;

/// <summary>Chave compartilhada de 32 bytes (AES-256).</summary>
public static class Chave
{
    public const int Tamanho = 32;

    public static byte[] Gerar() => RandomNumberGenerator.GetBytes(Tamanho);

    public static string ParaBase64(ReadOnlySpan<byte> chave) => Convert.ToBase64String(chave);

    public static byte[] DeBase64(string base64)
    {
        var chave = Convert.FromBase64String(base64);
        if (chave.Length != Tamanho)
            throw new ArgumentException($"A chave deve ter {Tamanho} bytes.", nameof(base64));
        return chave;
    }
}
