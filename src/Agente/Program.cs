using Agente;
using Agente.Comandos;
using Agente.Config;
using Agente.Metricas;
using Agente.Mqtt;

// O projeto é WinExe: sem argumentos (modo serviço) não existe console. Os modos interativos ligam um.
var pareamento = args.Contains("--parear") || args.Contains("--mostrar-qr");
var interativo = pareamento || args.Contains("--versao") || args.Contains("--metricas")
                 || args.Contains("--conectar-teste") || (args.Length >= 2 && args[0] == "--testar");
if (interativo) ConsoleDoAgente.Ligar(janelaPropria: pareamento);

// Código de saída para decidir se segura a janela: no pareamento o fluxo do QR já esperou Enter; só segura se deu erro.
var codigo = 1;
try
{
    codigo = await ExecutarAsync();
    return codigo;
}
finally
{
    if (interativo && (!pareamento || codigo != 0)) ConsoleDoAgente.EsperarEnterSeJanelaPropria();
}

async Task<int> ExecutarAsync()
{
    if (args.Contains("--versao"))
    {
        Console.WriteLine($"novo-app agente {Versao.Atual}");
        return 0;
    }

    if (args.Length >= 1 && args[0] == "--metricas")
        return MetricasManual.Imprimir();

    if (args.Contains("--parear"))
        return PareamentoInterativo.Executar(new ArmazemDeConfig(), ArmazemDeConfig.PastaPadrao);

    if (args.Contains("--mostrar-qr"))
        return PareamentoInterativo.MostrarQrExistente(new ArmazemDeConfig(), ArmazemDeConfig.PastaPadrao);

    if (args.Length >= 2 && args[0] == "--testar")
        return await TesteManual.ExecutarAsync(args[1]);

    if (args.Contains("--conectar-teste"))
        return await ModoMqtt.ExecutarAsync(apenasTeste: true);

    return await ModoMqtt.ExecutarAsync(apenasTeste: false);
}
