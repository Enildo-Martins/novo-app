using Agente;

if (args.Contains("--versao"))
{
    Console.WriteLine($"novo-app agente {Versao.Atual}");
}

return 0;
