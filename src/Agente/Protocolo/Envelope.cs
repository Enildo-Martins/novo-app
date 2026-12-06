using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Agente.Protocolo;

/// <summary>Envelope cifrado do PROTOCOLO.md: AES-256-GCM, AAD = tópico.</summary>
public static class Envelope
{
    private const int TamNonce = 12;
    private const int TamTag = 16;

    public static string Selar(ReadOnlySpan<byte> chave, string topico, string textoClaro)
    {
        ExigirChave(chave);
        var nonce = RandomNumberGenerator.GetBytes(TamNonce);
        var claro = Encoding.UTF8.GetBytes(textoClaro);
        var cifrado = new byte[claro.Length + TamTag];
        using var aes = new AesGcm(chave, TamTag);
        aes.Encrypt(nonce, claro, cifrado.AsSpan(0, claro.Length), cifrado.AsSpan(claro.Length), Encoding.UTF8.GetBytes(topico));
        return JsonSerializer.Serialize(new { v = 1, n = Convert.ToBase64String(nonce), c = Convert.ToBase64String(cifrado) });
    }

    public static bool TentarAbrir(ReadOnlySpan<byte> chave, string topico, string envelopeJson, out string? textoClaro)
    {
        ExigirChave(chave);
        textoClaro = null;
        try
        {
            using var doc = JsonDocument.Parse(envelopeJson);
            var raiz = doc.RootElement;
            if (raiz.ValueKind != JsonValueKind.Object) return false;
            if (!raiz.TryGetProperty("v", out var v) || v.ValueKind != JsonValueKind.Number
                || !v.TryGetInt32(out var versao) || versao != 1) return false;
            if (!raiz.TryGetProperty("n", out var n) || n.ValueKind != JsonValueKind.String) return false;
            if (!raiz.TryGetProperty("c", out var c) || c.ValueKind != JsonValueKind.String) return false;

            var nonce = Convert.FromBase64String(n.GetString()!);
            var cifrado = Convert.FromBase64String(c.GetString()!);
            if (nonce.Length != TamNonce || cifrado.Length < TamTag) return false;

            var tam = cifrado.Length - TamTag;
            var claro = new byte[tam];
            using var aes = new AesGcm(chave, TamTag);
            aes.Decrypt(nonce, cifrado.AsSpan(0, tam), cifrado.AsSpan(tam), claro, Encoding.UTF8.GetBytes(topico));
            textoClaro = new UTF8Encoding(false, true).GetString(claro);
            return true;
        }
        catch (Exception e) when (e is JsonException or FormatException or CryptographicException
                                      or ArgumentException or InvalidOperationException)
        {
            textoClaro = null;
            return false;
        }
    }

    private static void ExigirChave(ReadOnlySpan<byte> chave)
    {
        if (chave.Length != Chave.Tamanho)
            throw new ArgumentException($"A chave deve ter {Chave.Tamanho} bytes.", nameof(chave));
    }
}
