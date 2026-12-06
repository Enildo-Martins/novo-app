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
| [MQTTnet](https://github.com/dotnet/MQTTnet) | .NET Foundation e colaboradores (Christian Kratky) | https://github.com/dotnet/MQTTnet | Cliente MQTT do agente do PC | MIT |
| [LibreHardwareMonitorLib](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) | Colaboradores do LibreHardwareMonitor (derivado do Open Hardware Monitor, de Michael Möller) | https://github.com/LibreHardwareMonitor/LibreHardwareMonitor | Leitura de temperatura e uso de CPU/GPU e memória | MPL-2.0 |
| [QRCoder](https://github.com/codebude/QRCoder) | Raffael Herrmann | https://github.com/codebude/QRCoder | Gerar o QR de pareamento no PC | MIT |
| [System.Security.Cryptography.ProtectedData](https://www.nuget.org/packages/System.Security.Cryptography.ProtectedData) | Microsoft (dotnet/runtime) | https://github.com/dotnet/runtime | Proteger o `config.dat` com DPAPI | MIT |
| [PawnIO](https://github.com/namazso/PawnIO) | namazso | https://github.com/namazso/PawnIO | Driver que o LibreHardwareMonitorLib usa para ler sensores; instalado à parte (winget), não vem no repositório | GPL-2.0 no repositório (ver link para o driver) |
| [mqtt_client](https://pub.dev/packages/mqtt_client) | Steve Hamblett | https://github.com/shamblett/mqtt_client | Cliente MQTT do app do celular | MIT |
| [cryptography](https://pub.dev/packages/cryptography) | dint.dev | https://github.com/dint-dev/cryptography | Criptografia dos comandos e do status (AES-GCM) no app | Apache-2.0 |
| [connectivity_plus](https://pub.dev/packages/connectivity_plus) | Flutter Community | https://github.com/fluttercommunity/plus_plugins | Detectar se o celular está sem rede | BSD-3-Clause |
| [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) | Julian Steenbakker e colaboradores | https://github.com/mogol/flutter_secure_storage | Guardar a chave e as credenciais no cofre do Android | BSD-3-Clause |
| [mobile_scanner](https://pub.dev/packages/mobile_scanner) | Julian Steenbakker | https://github.com/juliansteenbakker/mobile_scanner | Ler o QR de pareamento com a câmera | BSD-3-Clause |
| [local_auth](https://pub.dev/packages/local_auth) | Equipe do Flutter | https://github.com/flutter/packages/tree/main/packages/local_auth/local_auth | Pedir digital ou PIN ao abrir o app e após 5 min fora dele | BSD-3-Clause |
| [flutter_foreground_task](https://pub.dev/packages/flutter_foreground_task) | Dev-hwang | https://github.com/Dev-hwang/flutter_foreground_task | Serviço em primeiro plano enquanto o PC liga com o app fechado (até 5 min) | MIT |
| [flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications) | Michael Bui | https://github.com/MaikuB/flutter_local_notifications | Notificação final "PC pronto" ou do erro ao ligar | BSD-3-Clause |
| [IBM Plex](https://github.com/IBM/plex) (Sans e Mono) | IBM Corp. | https://github.com/IBM/plex | Fontes do app | SIL OFL 1.1 |
| Ícone do app (monitor com botão de ligar e Wi-Fi) | Enildo Martins | `src/mobile/assets/icone/icone.png` | Ícone do app e das notificações (gerados por `scripts/gerar_icones.py`) | Do autor do projeto |
| [EMQX Cloud](https://www.emqx.com/en/cloud) | EMQX | https://www.emqx.com/en/cloud | Broker MQTT na nuvem (serviço, não é código incluído) | Termos de serviço do EMQX Cloud |

## Licença
[MIT](LICENSE)
