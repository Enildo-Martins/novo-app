# novo-app

Projeto novo — ideia em definição.

![Print do app](docs/print.png)

## O que faz
- <funcionalidade>
- <funcionalidade>

## Como instalar
```powershell
git clone https://github.com/<usuario>/novo-app.git
cd novo-app
.\scripts\Instalar.ps1
```


Ou baixe a versão pronta em [Releases](https://github.com/<usuario>/novo-app/releases).

### Instalar o agente no PC (Windows)
Pré-requisitos: .NET SDK 10 e o broker MQTT configurado (`docs/CONFIGURACAO.md`).
```powershell
.\scripts\Instalar.ps1      # pede administrador; compila, copia para %LOCALAPPDATA%\novo-app\bin e cria a tarefa
.\scripts\Desinstalar.ps1   # remove tarefa, processo e bin\ (pergunta antes de apagar o pareamento)
```
O script cria a tarefa agendada "novo-app agente" (logon do usuário, privilégio elevado, reinicia se falhar),
oferece o pareamento e a instalação do driver PawnIO (`winget install --id namazso.PawnIO -e`), e mostra como ativar o
login automático (Sysinternals Autologon) e a opção da BIOS "Restore on AC Power Loss = Power On". O agente roda sem
janela; log em `%LOCALAPPDATA%\novo-app\agente.log`.

Modos de linha de comando (`%LOCALAPPDATA%\novo-app\bin\Agente.exe`): `--parear` e `--mostrar-qr` abrem uma janela
própria de console; `--versao`, `--metricas`, `--testar`, `--conectar-teste` escrevem no terminal de onde foram
chamados (o PowerShell não espera um WinExe: para esperar, use `Start-Process -Wait`).

## Como usar
<passos curtos>

## Estrutura do projeto
| Pasta/arquivo | O que tem |
|---|---|
| `src/` | Código-fonte |
| `tests/` | Testes automáticos |
| `scripts/` | Compilar e instalar |
| `docs/` | Ideia, pesquisa, especificação, plano e mudanças |

## Créditos
| Projeto / recurso | Autor | Link | Para que foi usado | Licença |
|---|---|---|---|---|
| <...> | <...> | <...> | <...> | <...> |

## Licença
[MIT](LICENSE)
