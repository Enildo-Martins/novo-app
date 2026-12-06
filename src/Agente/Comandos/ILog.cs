namespace Agente.Comandos;

public interface ILog
{
    void Info(string mensagem);
    void Aviso(string mensagem);
    void Erro(string mensagem);
}
