using System.Text.Json;

namespace Agente.Protocolo;

public enum MotivoRecusa { EnvelopeInvalido, ConteudoInvalido, ForaDoHorario, Repetido, AcaoDesconhecida }

public sealed record ResultadoValidacao(Comando? Comando, MotivoRecusa? Motivo)
{
    public bool Valido => Comando is not null;
    public static ResultadoValidacao Ok(Comando c) => new(c, null);
    public static ResultadoValidacao Recusa(MotivoRecusa m) => new(null, m);
}

/// <summary>Valida comandos recebidos em `cmd` (R19): envelope, horário (±60 s), id inédito (5 min) e ação.</summary>
public sealed class ValidadorDeComandos
{
    private static readonly TimeSpan Tolerancia = TimeSpan.FromSeconds(60);
    private static readonly TimeSpan JanelaIds = TimeSpan.FromMinutes(5);

    private readonly byte[] _chave;
    private readonly string _topico;
    private readonly TimeProvider _tempo;
    private readonly Dictionary<string, DateTimeOffset> _vistos = new(StringComparer.Ordinal);
    private readonly object _trava = new();

    public ValidadorDeComandos(byte[] chave, string topicoCmd, TimeProvider? tempo = null)
    {
        if (chave.Length != Chave.Tamanho)
            throw new ArgumentException($"A chave deve ter {Chave.Tamanho} bytes.", nameof(chave));
        _chave = chave;
        _topico = topicoCmd;
        _tempo = tempo ?? TimeProvider.System;
    }

    public ResultadoValidacao Validar(string envelopeJson)
    {
        if (!Envelope.TentarAbrir(_chave, _topico, envelopeJson, out var texto) || texto is null)
            return ResultadoValidacao.Recusa(MotivoRecusa.EnvelopeInvalido);

        Comando? cmd;
        try { cmd = JsonSerializer.Deserialize<Comando>(texto, JsonProtocolo.Opcoes); }
        catch (JsonException) { cmd = null; }
        if (cmd is null || string.IsNullOrEmpty(cmd.Id) || string.IsNullOrEmpty(cmd.Acao) || cmd.Ts <= 0)
            return ResultadoValidacao.Recusa(MotivoRecusa.ConteudoInvalido);

        var agora = _tempo.GetUtcNow();
        long agoraMs = agora.ToUnixTimeMilliseconds();
        if (Math.Abs(agoraMs - cmd.Ts) > (long)Tolerancia.TotalMilliseconds)
            return ResultadoValidacao.Recusa(MotivoRecusa.ForaDoHorario);

        if (!Acoes.EhValida(cmd.Acao))
            return ResultadoValidacao.Recusa(MotivoRecusa.AcaoDesconhecida);

        lock (_trava)
        {
            foreach (var velho in _vistos.Where(p => agora - p.Value > JanelaIds).Select(p => p.Key).ToList())
                _vistos.Remove(velho);
            if (!_vistos.TryAdd(cmd.Id, agora))
                return ResultadoValidacao.Recusa(MotivoRecusa.Repetido);
        }
        return ResultadoValidacao.Ok(cmd);
    }
}
