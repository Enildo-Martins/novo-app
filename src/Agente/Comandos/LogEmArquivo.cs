using System.Globalization;

namespace Agente.Comandos;

/// <summary>Log em arquivo, uma linha por evento; ao passar de ~1 MB vira .1 (substituindo o antigo).</summary>
public sealed class LogEmArquivo : ILog
{
    public const long LimitePadrao = 1_000_000;

    private readonly string _caminho;
    private readonly long _limite;
    private readonly object _trava = new();

    public LogEmArquivo(string? caminho = null, long limiteBytes = LimitePadrao)
    {
        _caminho = caminho ?? Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "novo-app", "agente.log");
        _limite = limiteBytes;
    }

    public void Info(string mensagem) => Escrever("INFO", mensagem);
    public void Aviso(string mensagem) => Escrever("AVISO", mensagem);
    public void Erro(string mensagem) => Escrever("ERRO", mensagem);

    private void Escrever(string nivel, string mensagem)
    {
        var limpa = mensagem.Replace('\r', ' ').Replace('\n', ' ');
        var linha = $"{DateTimeOffset.Now.ToString("yyyy-MM-dd'T'HH:mm:ss.fffzzz", CultureInfo.InvariantCulture)} {nivel} {limpa}{Environment.NewLine}";
        try
        {
            lock (_trava)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(_caminho)!);
                var info = new FileInfo(_caminho);
                if (info.Exists && info.Length >= _limite)
                    File.Move(_caminho, _caminho + ".1", overwrite: true);
                File.AppendAllText(_caminho, linha);
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            // Log nunca deve derrubar o agente.
        }
    }
}
