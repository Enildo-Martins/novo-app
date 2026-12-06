using System.Text;
using Agente;
using Agente.Comandos;
using Agente.Metricas;

Console.OutputEncoding = Encoding.UTF8;

if (args.Contains("--versao"))
{
    Console.WriteLine($"novo-app agente {Versao.Atual}");
    return 0;
}

if (args.Length >= 1 && args[0] == "--metricas")
    return MetricasManual.Imprimir();

if (args.Length >= 2 && args[0] == "--testar")
    return await TesteManual.ExecutarAsync(args[1]);

return 0;
