# Controle do PC (novo-app)

Liga, acompanha e desliga o PC de casa pelo celular Android, de qualquer lugar. Um agente no Windows conversa com o
app por um broker MQTT na nuvem (TLS e mensagens cifradas com AES-256-GCM); uma tomada inteligente Tuya com medidor
liga o PC cortando e devolvendo a energia.

<img src="docs/print.png" alt="Tela inicial do app no celular" width="300">

> **Versão 0.1.0:** tudo funciona com o PC ligado, mas a tomada ainda é **simulada** no app (T23 e T24 do plano).
> Até ela chegar, o botão "Ligar" não liga o PC de verdade.

## O que faz
- **Status do PC:** ligado, desligado, ligando, travado ou "sem contato desde…", com temperatura de CPU e GPU, uso de
  CPU e memória, espaço livre no disco C: e consumo da tomada.
- **Ligar, desligar e reiniciar** pelo celular; forçar reinício cortando a tomada quando o PC trava (com trava contra
  cortar a energia com o Windows ligado).
- **Modo jogo** (garante o PC ligado e a Steam aberta) e **Modo trabalho** (PC ligado e Claude aberto).
- **Acompanhamento com o app fechado:** ao ligar, uma notificação avisa quando o PC fica pronto (até 5 min).
- **Segurança:** só o celular pareado por QR controla o PC; comandos cifrados, com validade de 60 s e sem repetição;
  digital ou PIN ao abrir o app e depois de 5 min fora dele.
- **Assistente de configuração:** credenciais da tomada, calibração do limite de consumo e tempos de espera.

## Como instalar

### 1. Broker MQTT
Crie um broker gratuito no EMQX Serverless e anote endereço, usuário e senha (passo a passo em
[docs/CONFIGURACAO.md](docs/CONFIGURACAO.md)).

### 2. Agente no PC (Windows)
Pré-requisito: [.NET SDK 10](https://dotnet.microsoft.com/download).
```powershell
git clone https://github.com/Enildo-Martins/novo-app.git
```
```powershell
.
ovo-app\scripts\Instalar.ps1
```
O script pede administrador, compila, copia para `%LOCALAPPDATA%
ovo-appin` e cria a tarefa agendada
"novo-app agente" (no logon, sem janela, reinicia se falhar). Ele também oferece o pareamento e o driver PawnIO
(`winget install --id namazso.PawnIO -e`) e mostra como ativar o login automático (Sysinternals Autologon) e a opção
da BIOS "Restore after AC Power Loss = Power On". Para remover: `.\scripts\Desinstalar.ps1`.

Log do agente: `%LOCALAPPDATA%
ovo-appgente.log`. Modos de linha de comando (`Agente.exe`): `--parear` e
`--mostrar-qr` abrem uma janela própria; `--versao`, `--metricas`, `--testar` e `--conectar-teste` escrevem no
terminal de onde foram chamados.

### 3. App no celular (Android 10 ou mais novo)
Baixe o `controle-pc-vX.Y.Z.apk` em [Releases](https://github.com/Enildo-Martins/novo-app/releases) e instale
(permita "instalar apps desconhecidos"). Para compilar você mesmo, com o Flutter instalado:
```powershell
cd src\mobile; flutter build apk --release
```

## Como usar
1. No PC, rode o pareamento (o instalador oferece; depois, `Agente.exe --mostrar-qr` mostra o QR de novo).
2. Abra o app: na primeira vez ele mostra a tela "Parear com o PC"; leia o QR com a câmera. O QR dá controle total do PC: não compartilhe nem tire print.
3. Siga o assistente (tomada, calibração e tempos). Ele pode ser aberto de novo pelo menu ⋮ → Configuração; "Parear de novo" fica no mesmo menu.
4. Na tela inicial, use **Ligar**, **Modo jogo**, **Modo trabalho**, **Desligar** e **Reiniciar**.

## Estrutura do projeto
| Pasta/arquivo | O que tem |
|---|---|
| `src/Agente/` | Agente do PC em .NET 10: MQTT, protocolo cifrado, comandos, métricas, configuração e pareamento |
| `src/Agente.Tests/` | Testes do agente (xUnit) |
| `src/mobile/` | App Android em Flutter: `lib/nucleo` (regras), `lib/servicos` (MQTT, cofre, notificações), `lib/telas` |
| `src/mobile/test/` | Testes do app |
| `scripts/` | `Instalar.ps1`, `Desinstalar.ps1` e `gerar_icones.py` |
| `docs/` | Ideia, pesquisa, especificação, plano, protocolo e guia de configuração |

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
