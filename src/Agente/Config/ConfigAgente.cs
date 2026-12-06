using Agente.Comandos;

namespace Agente.Config;

/// <summary>Configuração do agente: broker, credenciais, identificação do PC, chave e apps (R19).</summary>
public sealed record ConfigAgente(
    string Host,
    int Porta,
    string UsuarioAgente,
    string SenhaAgente,
    string UsuarioCelular,
    string SenhaCelular,
    string PcId,
    byte[] Chave,
    ConfigApps Apps);
