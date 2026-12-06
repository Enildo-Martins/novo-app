using System.Diagnostics;

namespace Agente.Comandos;

/// <summary>Acesso aos processos do Windows (trocado por um falso nos testes).</summary>
public interface IProcessos
{
    bool Existe(string nome);
    void Iniciar(string arquivo, string argumentos);
}

public sealed class ProcessosReais : IProcessos
{
    public bool Existe(string nome)
    {
        var lista = Process.GetProcessesByName(nome);
        try { return lista.Length > 0; }
        finally { foreach (var p in lista) p.Dispose(); }
    }

    public void Iniciar(string arquivo, string argumentos)
    {
        var info = new ProcessStartInfo(arquivo, argumentos) { UseShellExecute = false, CreateNoWindow = true };
        Process.Start(info)?.Dispose();
    }
}
