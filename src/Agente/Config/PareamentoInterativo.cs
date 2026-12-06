using System.Diagnostics;
using System.Text;
using QRCoder;

namespace Agente.Config;

/// <summary>Fluxo de <c>--parear</c>: pergunta os dados, salva a config e mostra o QR para o celular ler (R22).</summary>
public static class PareamentoInterativo
{
    public static int Executar(ArmazemDeConfig armazem, string pastaPng, TimeSpan? validade = null)
    {
        Console.WriteLine("Pareamento do celular com este PC");
        Console.WriteLine("Você precisa de um broker MQTT (ex.: EMQX Cloud Serverless) com dois usuários: um para o agente e outro para o celular.");
        Console.WriteLine();

        var host = Perguntar("Host do broker (ex.: xxxx.ala.us-east-1.emqxsl.com)");
        var porta = 8883;
        var usuarioAgente = Perguntar("Usuário do agente");
        var senhaAgente = Perguntar("Senha do agente", secreto: true);
        var usuarioCelular = Perguntar("Usuário do celular");
        var senhaCelular = Perguntar("Senha do celular", secreto: true);

        var config = Pareamento.CriarNovo(host, porta, usuarioAgente, senhaAgente, usuarioCelular, senhaCelular);
        armazem.Salvar(config);

        var json = Pareamento.JsonDoQr(config);
        using var gerador = new QRCodeGenerator();
        using var dados = gerador.CreateQrCode(json, QRCodeGenerator.ECCLevel.M);

        Directory.CreateDirectory(pastaPng);
        var png = Path.Combine(pastaPng, "pareamento.png");
        File.WriteAllBytes(png, new PngByteQRCode(dados).GetGraphic(12));

        Console.WriteLine();
        Console.WriteLine(new AsciiQRCode(dados).GetGraphic(1, drawQuietZones: true));
        Console.WriteLine("Este QR dá controle total do PC. Feche-o depois de ler no celular.");
        Console.WriteLine($"Imagem: {png}");
        try { Process.Start(new ProcessStartInfo(png) { UseShellExecute = true }); }
        catch (Exception e) { Console.WriteLine($"Não consegui abrir a imagem sozinho ({e.Message}); abra o arquivo acima."); }

        var espera = validade ?? TimeSpan.FromMinutes(2);
        Console.WriteLine($"Aperte Enter quando terminar (a imagem é apagada sozinha em {espera.TotalMinutes:0} min).");
        try { Task.Run(Console.ReadLine).Wait(espera); }
        finally { try { File.Delete(png); } catch (IOException) { } }

        Console.WriteLine("Imagem do QR apagada. Pareamento concluído.");
        return 0;
    }

    private static string Perguntar(string pergunta, bool secreto = false)
    {
        while (true)
        {
            Console.Write($"{pergunta}: ");
            var valor = secreto ? LerSemEco() : (Console.ReadLine() ?? "");
            if (!string.IsNullOrWhiteSpace(valor)) return valor.Trim();
            Console.WriteLine("Não pode ficar vazio.");
        }
    }

    private static string LerSemEco()
    {
        var sb = new StringBuilder();
        while (true)
        {
            var tecla = Console.ReadKey(intercept: true);
            if (tecla.Key == ConsoleKey.Enter) { Console.WriteLine(); return sb.ToString(); }
            if (tecla.Key == ConsoleKey.Backspace) { if (sb.Length > 0) sb.Length--; }
            else if (!char.IsControl(tecla.KeyChar)) sb.Append(tecla.KeyChar);
        }
    }
}
