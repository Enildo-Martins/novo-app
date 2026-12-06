# Plano: controle do PC pelo celular (novo-app)

Status: aprovado <!-- rascunho | aprovado -->
Data: 2026-12-06
Base: [SPEC.md](SPEC.md) (aprovada) e [PESQUISA.md](PESQUISA.md).

## Stack
| Parte | Escolha | Por quê |
|---|---|---|
| App do celular | **Flutter 3 / Dart**, só Android (minSdk 29 = Android 10) | Já é uma das stacks do Enildo; um código só, bom suporte a MQTT, biometria e notificações. |
| Agente do PC | **.NET 10**, app de console sem janela (`WinExe`) | Stack principal do Enildo; SDK já instalado. |
| Sensores do PC | [LibreHardwareMonitorLib](https://www.nuget.org/packages/LibreHardwareMonitorLib) 0.9.x (MPL-2.0) com driver **PawnIO** | Temperatura de CPU e GPU de qualquer fabricante. Versões novas usam PawnIO em vez do WinRing0, que o Defender bloqueia. |
| Discos e memória | `DriveInfo` e LibreHardwareMonitor | Nativo, sem dependência extra. |
| Mensagens | Broker **MQTT EMQX Cloud Serverless** (grátis: 1 milhão de minutos de sessão/mês, TLS na porta 8883, usuário/senha) | O PC conecta para fora (contorna o CGNAT da Claro); sem servidor próprio, sem custo. |
| MQTT nos dois lados | [MQTTnet](https://github.com/dotnet/MQTTnet) (MIT) no PC, [mqtt_client](https://pub.dev/packages/mqtt_client) (MIT) no app | Bibliotecas maduras, com TLS e "last will". |
| Criptografia ponta a ponta | AES-256-GCM: `System.Security.Cryptography.AesGcm` no PC, [cryptography](https://pub.dev/packages/cryptography) (Apache-2.0) no app | Garante o R19 mesmo se a senha do broker vazar (ver Decisões). |
| Tomada | **API de nuvem da Tuya** (OpenAPI v1, assinatura HMAC-SHA256) via `http` | Único jeito de ligar o PC de fora com a tomada Tuya. Fica atrás de uma interface para poder trocar. |
| App: outras libs | `flutter_secure_storage`, `local_auth`, `flutter_foreground_task`, `flutter_local_notifications`, `connectivity_plus`, `mobile_scanner` | Credenciais, digital/PIN, espera de até 5 min, avisos, "sem internet" e leitura do QR de pareamento. |
| Pareamento | QR gerado pelo agente com [QRCoder](https://github.com/codebude/QRCoder) (MIT) | Passa endereço do broker, credencial do celular e chave sem digitar nada. |
| Testes | xUnit (agente) e `flutter_test` + `fake_async` (app) | Padrão de cada stack; `fake_async` testa os tempos (3 min, 60 s, 10 s) sem esperar. |
| Empacotamento | Agente: `scripts\Instalar.ps1` (publish + tarefa agendada). App: APK de release instalado no S25 (depois, GitHub Release) | Uso pessoal; sem loja. |

## Arquitetura
```
 Celular (Flutter)                    Nuvem                         Casa
┌──────────────────┐   TLS    ┌───────────────────┐   TLS    ┌──────────────────────┐
│ UI (Início,      │◄────────►│ EMQX Serverless   │◄────────►│ Agente .NET (PC)     │
│ Configuração)    │  MQTT    │ pc/status (retido)│  MQTT    │ métricas a cada 10 s │
│ Núcleo (estado,  │          │ pc/online (LWT)   │          │ comandos da lista    │
│ regras, modos)   │          │ pc/cmd, pc/resp   │          │ fixa → log           │
│ TomadaService ───┼─HTTPS───►│ Nuvem Tuya        │◄─Wi-Fi──►│ Tomada (energia do PC)│
└──────────────────┘          └───────────────────┘          └──────────────────────┘
```
- **Repositório:** `src/Agente/` (+ `src/Agente.Tests/`) e `src/mobile/` (Flutter). Não usar a pasta `app/`, que é
  ignorada pelo Git para instalações locais.
- **Agente:** `Metricas` (LHM + discos) → `Publicador` (cifra e publica `pc/status` retido a cada 10 s, `pc/online` =
  "on" e "off" via last will) e `Comandos` (decifra `pc/cmd`, valida horário/id, executa só desligar, reiniciar,
  abrir_steam, abrir_claude, responde em `pc/resp`). Roda no logon do usuário, elevado (os sensores pedem admin), e abre
  Steam/Claude **sem elevação** via `explorer.exe`.
- **App:** camada `nucleo/` em Dart puro (máquina de estados do PC, regras de energia, orquestração dos modos), sem
  Flutter, testada com relógio falso. Em volta: `servicos/` (MQTT, Tuya, armazenamento seguro, notificações) e
  `telas/`. O mesmo núcleo roda na tela aberta e no serviço de segundo plano do R17.
- **Fluxo "Ligar":** app manda a Tuya ligar (ou desligar → 5 s → ligar) → consumo sobe → estado "Ligando" → agente
  conecta e publica `pc/online=on` → "Ligado". Se passar 3 min, "O PC não respondeu" com o consumo.
- **Bateria:** com o app fechado nada roda. MQTT e consultas à Tuya só com a tela em primeiro plano; ao ir para segundo
  plano, desconecta. Única exceção: serviço em primeiro plano de no máximo 5 min depois de Ligar/modo/Forçar reinício.

## Decisões
| Decisão | Alternativa descartada | Motivo |
|---|---|---|
| Agente próprio pequeno em .NET | HASS.Agent.NET10 configurado | O HASS.Agent é grande, configurado por tela (não fica no Git), tem comandos personalizáveis (lista não fixa) e formato do Home Assistant. Um agente de ~4 comandos é mais simples de auditar (R18). |
| Cifrar e autenticar toda mensagem com AES-GCM e chave compartilhada (pareada por QR) | Confiar só no usuário/senha do broker | Não depende de permissão por tópico no broker; com a chave, só o meu celular manda comando válido (R19), e o broker não lê o conteúdo. |
| Comando com horário e id; agente recusa > 60 s ou id repetido | Comando sem proteção contra repetição | Evita reenviar um "desligar" capturado. |
| Estado "ligado" pelo `pc/online` com last will | Só pelo horário do último status | O broker avisa na hora quando o agente cai; o horário cobre o "Sem contato desde" (R6). |
| Status publicado sempre a cada 10 s, retido | Agente só publica quando o app pede | Mais simples; ~130 MB/mês, longe dos 10 GB. O app mostra o último na hora em que abre. |
| Tomada atrás de `TomadaService` com `TomadaSimulada` | Codar direto na Tuya | A tomada ainda não foi comprada e a conta de desenvolvedor da Tuya pode expirar. Desenvolve tudo com a simulada; troca de fornecedor sem mexer no núcleo. |
| Nuvem Tuya com conta de desenvolvedor própria | Credenciais da integração do Home Assistant (QR do Smart Life) | Usar a chave de outro produto viola os termos. **Risco:** o plano grátis da Tuya expira e precisa ser renovado (relatos de 1 a 6 meses). Plano B: tomada Shelly (API de nuvem grátis) ou ESP32. |
| R11 (cortar a tomada após desligar) feito com o app aberto; se eu sair antes, o app corta na próxima vez que abrir | Serviço em segundo plano também após "Desligar" | O R17a só permite segundo plano depois de Ligar/modo. PC desligado com a tomada ligada é seguro, e o "Ligar" já faz o ciclo (R1). |
| Forçar reinício (corta 10 s e religa) roda no serviço de segundo plano | Só na tela | Se o app fechar no meio, o PC ficaria sem energia. Conta como "ligar" para o R17a. |
| Agente roda no logon, elevado, por tarefa agendada | Serviço do Windows | Serviço roda na sessão 0 e não abre Steam/Claude na área de trabalho; logon automático garante a sessão. |
| Abrir Claude por `shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude` e Steam por `steam://open/main`, via `explorer.exe` | Caminho do .exe | Claude é pacote MSIX (sem caminho fixo); `explorer.exe` abre sem herdar a elevação do agente. IDs configuráveis. |
| Broker EMQX Serverless (decidido em 2026-12-06) | HiveMQ Cloud Serverless | O plano grátis do HiveMQ é encerrado em 2026-12-31 e o Starter custa ~US$ 249/mês. O protocolo é MQTT puro: trocar de broker só muda endereço e senhas. |
| Estado da tela com `ChangeNotifier` | Riverpod/Bloc | Duas telas; menos dependência. |

## Direção visual
- Referências: painel de instrumentos de carro e apps de roteador/no-break — um estado grande que se lê de longe,
  números alinhados, ações perto do polegar.
- Paleta (tema escuro padrão; claro segue o sistema):
  - Fundo `#141619`, superfície `#1E2125`, linha `#2C3036`, texto `#ECEDEE`, texto secundário `#9BA1A6`.
  - Estados: Ligado `#4CC38A`, Ligando `#E8A33D` (âmbar, também cor da ação principal), Travado?/erro `#E5484D`,
    Desligado `#6B7280`, Sem contato `#8E7CC3` só no texto do aviso.
  - Claro: fundo `#F6F7F8`, superfície `#FFFFFF`, texto `#16181B`, mesmas cores de estado um tom mais escuras.
- Tipografia: **IBM Plex Sans** (texto) e **IBM Plex Mono** (W, °C, %, GB — números tabulares), embutidas como
  assets (OFL). Estado 40 sp semibold; números 20 sp; rótulos 13 sp.
- Espaçamento e forma: grade de 8 dp, margens de 16 dp, raio 12 dp só nos botões, sem sombras; separação por linhas
  finas. Métricas em lista densa (rótulo à esquerda, valor à direita), não em cards.
- Tela Início: faixa de estado no topo (palavra grande + consumo em W + "atualizado às HH:MM:SS"), lista de métricas,
  e embaixo, na zona do polegar, a ação principal larga (Ligar / Modo jogo / Modo trabalho) e as secundárias
  (Desligar, Reiniciar) como botões de contorno. "Forçar reinício" vermelho, só em "Travado?".
- Tom: sóbrio e técnico, frases curtas em português ("O PC não respondeu", "Steam aberta").
- Evitar: gradiente roxo, cards iguais com ícone em cima, tudo centralizado, sombra em tudo, emoji como ícone,
  animações decorativas. Ícones só do Material Symbols, poucos.

## Tarefas
<!-- (T) = teste antes do código. (G) = pode ir para o Gemini. Cada tarefa diz como conferir. -->

### A. Ambiente e esqueleto
- [x] **T1** — Instalar Flutter SDK e Android SDK (Android Studio ou command-line tools), ativar depuração USB no S25.
  *Conferir:* `flutter doctor` sem erro em Flutter/Android e `flutter devices` lista o S25. (R—)
- [x] **T2** (G) — Esqueleto do agente: `src/Agente.slnx`, `src/Agente` (.NET 10, `WinExe`), `src/Agente.Tests`
  (xUnit), `.gitignore` de .NET. *Conferir:* `dotnet build src/Agente.slnx` e `dotnet test src/Agente.slnx` passam. (R—)
- [x] **T3** — Esqueleto Flutter em `src/mobile` (Android só, `applicationId` definido, minSdk 29, pt-BR, tema e
  fontes IBM Plex da direção visual), `.gitignore` de Flutter; atualizar comandos no `AGENTS.md`.
  *Conferir:* `flutter test` passa e `flutter run` abre a tela vazia no S25. (R—)
- [x] **T4** (G) — CI no GitHub Actions: build + testes do agente (windows-latest) e `flutter analyze` + `flutter test`
  (ubuntu). *Conferir:* workflow verde num push de branch. (R—)

### B. Protocolo e segurança
- [x] **T5** (T) — Protocolo em `docs/PROTOCOLO.md` (tópicos, JSON de status/comando/resposta, envelope AES-256-GCM
  com horário e id) e implementação no agente. *Conferir:* testes — cifra/decifra; recusa chave errada, mensagem
  adulterada, horário > 60 s e id repetido. (R19, R21)
- [x] **T6** (T) — Mesmo envelope em Dart (`nucleo/protocolo.dart`). *Conferir:* testes com vetores gerados pelo
  agente (o Dart decifra o que o .NET cifrou e vice-versa). (R19, R21)
- [x] **T7** — Guia `docs/CONFIGURACAO.md` e criação (pelo Enildo) do deployment EMQX Serverless grátis com duas
  credenciais: `agente` e `celular`. *Conferir:* MQTTX (ou o agente da T11) conecta nas duas com TLS. (R21)

### C. Agente do PC
- [x] **T8** (T) — Comandos: lista fixa (desligar, reiniciar, abrir_steam, abrir_claude) com executor injetável;
  desconhecido ou inválido é ignorado e vai para o log (`%LOCALAPPDATA%\novo-app\agente.log`).
  *Conferir:* testes de cada comando e de um comando desconhecido. (R18)
- [x] **T9** (T) — Abrir Steam e Claude sem elevação via `explorer.exe`; se o processo já existe, só confirmar;
  responder "aberto" ou erro se não aparecer em 1 min. *Conferir:* testes com processo falso + teste manual neste PC
  (`Agente --testar abrir_steam`). (R14, R15, R16, N3)
- [x] **T10** — Coleta de métricas: temperatura CPU/GPU, CPU %, memória %, discos (livre GB e %).
  *Conferir:* `Agente --metricas` (elevado) imprime valores coerentes com o LibreHardwareMonitor. (R5)
- [x] **T11** — Conexão MQTT (MQTTnet, TLS 8883): reconexão, last will `pc/online=off`, publica `pc/online=on` e
  `pc/status` retido a cada 10 s cifrado, assina `pc/cmd` e responde em `pc/resp`. *Conferir:* MQTTX vê os tópicos
  (conteúdo cifrado); matar o agente muda `pc/online` para `off`. (R5, R6, R21)
- [x] **T12** — Configuração e pareamento: `Agente --parear` gera a chave, guarda a config protegida com DPAPI e
  mostra o QR (broker, credencial do celular, chave). *Conferir:* QR aparece e o arquivo de config não tem a chave em
  texto puro. (R19, R22)
- [x] **T13** — `scripts\Instalar.ps1` (UTF-8 com BOM): publica, copia para `%LOCALAPPDATA%\novo-app`, cria tarefa
  agendada no logon com privilégio elevado, confere/instala o PawnIO, e mostra como ativar o login automático
  (Sysinternals Autologon) e "Restore on AC Power Loss = Power On". *Conferir:* reiniciar o PC → agente aparece
  online no MQTTX sem abrir nada. (R23)
  *Pendência da T12:* o agente virou `Exe` para o `--parear` ter console; voltar a `WinExe` e abrir console só no
  `--parear` (`AllocConsole`), senão aparece uma janela preta a cada logon.

### D. App Android — núcleo
- [x] **T14** (T) — Máquina de estados do PC: Desligado / Ligando / Ligado / Travado? / Sem contato desde HH:MM /
  Tomada sem conexão / Sem internet no celular, a partir de consumo, limite, `pc/online`, horário do último status e
  conectividade. *Conferir:* testes com `fake_async` para cada transição (3 min, 60 s). (R2, R3, R4, R6, R7, R8, R9)
- [x] **T15** (T) — Regras de energia: Ligar (ligar, ou ciclo se já ligada), Desligar/Reiniciar só com confirmação,
  cortar a tomada após consumo abaixo do limite, Forçar reinício (corta 10 s e religa), nunca cortar com o agente
  respondendo. *Conferir:* testes, incluindo tentativa de cortar com agente online (deve recusar). (R1, R10–R13, N1, N2)
- [x] **T16** (T) — Orquestração dos modos: liga se preciso → espera o agente → manda abrir → "Steam aberta" /
  "Claude aberto" ou erro em 1 min. *Conferir:* testes com agente e tomada falsos. (R14, R15, R16, N3)

### E. App Android — serviços e telas
- [x] **T17** — `TomadaService` + `TomadaSimulada` (consumo e online controláveis numa tela de depuração só no build
  debug). *Conferir:* na tela de depuração, ligar/desligar a simulada muda o estado no núcleo. (R1, R8)
- [x] **T18** — Cliente MQTT do app (TLS, envelope da T6): recebe status/online, envia comandos; conecta só com a
  tela em primeiro plano e desconecta ao sair. *Conferir:* com o agente real, métricas aparecem e atualizam a cada
  10 s; `adb shell dumpsys activity services` sem nada do app após sair. (R5, R9, R21, RNF bateria)
- [x] **T19** — Tela Início conforme a direção visual: faixa de estado, consumo, métricas, botões habilitados pelo
  estado, "Forçar reinício" só em "Travado?", diálogos de confirmação (aviso de trabalho não salvo no forçar).
  *Conferir:* percorrer todos os estados com a tomada simulada e o agente real; abrir em até 2 s. (R1–R16)
- [x] **T20** — Bloqueio com digital/PIN (`local_auth`) ao abrir e ao voltar após 5 min em segundo plano.
  *Conferir:* no S25, abrir pede digital; voltar em < 5 min não pede; após 5 min pede. (R20)
- [x] **T21** — Acompanhamento em segundo plano após Ligar/modo/Forçar reinício: serviço em primeiro plano
  (`dataSync`) com notificação fixa "Ligando o PC…", para sozinho ao terminar, dar erro ou em 5 min; notificação final
  "PC pronto — Steam aberta" ou o erro. *Conferir:* sair do app logo após "Modo jogo" → notificação chega; depois,
  `dumpsys` sem serviço. (R17, R17a)
- [x] **T22** — Assistente de primeira configuração: ler o QR do agente, credencial da Tuya e id da tomada, calibrar
  o limite "desligado" (média de 30 s com o PC desligado + margem), tempos editáveis; tudo no armazenamento seguro.
  *Conferir:* app recém-instalado abre no assistente; ao final, Início funciona. (R22, N4)

### F. Tomada real e fechamento
- [ ] **T23** — `TomadaTuya`: projeto na Tuya IoT Platform (data center das Américas), token e assinatura HMAC,
  ligar/desligar (`switch_1`), consumo (`cur_power`), online. Confirmar no site da Tuya os termos e a renovação do
  plano grátis e anotar em `docs/CONFIGURACAO.md`. **Depende da tomada comprada** (com medidor e compatível com o
  iClamper). *Conferir:* com a tomada real, o app liga/desliga e mostra o consumo; o PC liga pelo "Ligar". (R1, R8,
  R11, R12)
- [ ] **T24** — Teste ponta a ponta fora de casa (4G): Ligar, Modo jogo, Modo trabalho, Desligar, Forçar reinício,
  tomada desconectada, celular sem internet. Medir comando ≤ 5 s e abertura ≤ 2 s; conferir bateria (nada rodando com
  o app fechado). *Conferir:* checklist anotado em `docs/TESTE-E2E.md`. (R1–R23, RNF)

## Cobertura da SPEC
R1 T15/T17/T23 · R2–R4 T14 · R5 T10/T11/T18 · R6–R9 T14 · R10–R13 T15/T19 · R14–R16 T9/T16 · R17/R17a T21 ·
R18 T8 · R19 T5/T6/T12 · R20 T20 · R21 T5–T7/T11/T18 · R22 T12/T22 · R23 T13 · N1–N2 T15 · N3 T9/T16 · N4 T22 ·
RNF T18/T19/T24.

## Revisão (preenchido por /revisar)
- [x] Build e testes automáticos (77 testes do agente e 141 do app passando)
- [x] Critérios da SPEC conferidos pelo verificador (R17 corrigido; ponta a ponta em 4G fica na T24)
- [x] /code-review sem pendência importante (8 achados corrigidos)
- [x] /security-review e gitleaks sem pendência (gitleaks no CI; sem pacotes vulneráveis; allowBackup desligado)
- [x] Revisão visual (S25: tela inicial, ícone do app; o ícone da notificação usa o mesmo recurso)
