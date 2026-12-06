using System.Text;
using Agente;
using Agente.Comandos;
using Agente.Config;
using Agente.Metricas;

Console.OutputEncoding = Encoding.UTF8;

if (args.Contains("--versao"))
{
    Console.WriteLine($"novo-app agente {Versao.Atual}");
    return 0;
}

if (args.Length >= 1 && args[0] == "--metricas")
    return MetricasManual.Imprimir();

// --parear precisa de console interativo: por isso o projeto é Exe (não WinExe).
if (args.Contains("--parear"))
    return PareamentoInterativo.Executar(new ArmazemDeConfig(), ArmazemDeConfig.PastaPadrao);

if (args.Length >= 2 && args[0] == "--testar")
    return await TesteManual.ExecutarAsync(args[1]);

return 0;
