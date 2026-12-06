using System.Runtime.InteropServices;
using System.Text;

namespace Agente;

/// <summary>
/// O agente é WinExe (sem janela no modo serviço). Os modos interativos ligam um console por P/Invoke:
/// janela própria (AllocConsole) para pareamento/QR, ou o terminal de quem chamou (AttachConsole) nos demais.
/// </summary>
internal static class ConsoleDoAgente
{
    private const uint AttachParentProcess = 0xFFFFFFFF;

    [DllImport("kernel32.dll", SetLastError = true)] private static extern bool AttachConsole(uint processId);
    [DllImport("kernel32.dll", SetLastError = true)] private static extern bool AllocConsole();

    /// <summary>Verdadeiro se este processo abriu uma janela própria (que some ao terminar).</summary>
    public static bool JanelaPropria { get; private set; }

    /// <param name="janelaPropria">Sempre abre janela nova (o terminal pai não espera um WinExe terminar).</param>
    public static void Ligar(bool janelaPropria)
    {
        // Saída já redirecionada (pipe/arquivo): não mexe no console, a saída vai para quem redirecionou.
        if (!janelaPropria && Console.IsOutputRedirected) return;

        if (janelaPropria)
        {
            JanelaPropria = AllocConsole();
        }
        else if (!AttachConsole(AttachParentProcess))
        {
            JanelaPropria = AllocConsole();
        }

        Console.OutputEncoding = Encoding.UTF8;
        Console.SetOut(new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false)) { AutoFlush = true });
        Console.SetError(new StreamWriter(Console.OpenStandardError(), new UTF8Encoding(false)) { AutoFlush = true });
        Console.SetIn(new StreamReader(Console.OpenStandardInput()));
    }

    /// <summary>Em janela própria, segura a janela aberta para dar tempo de ler a saída.</summary>
    public static void EsperarEnterSeJanelaPropria()
    {
        if (!JanelaPropria) return;
        Console.WriteLine();
        Console.WriteLine("Aperte Enter para fechar.");
        Console.ReadLine();
    }
}
