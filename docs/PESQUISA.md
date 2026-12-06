# Pesquisa de reaproveitamento: controle do PC pelo celular (novo-app)

Status: aprovado <!-- rascunho | aprovado -->
Data: 2026-12-06

## Veredito
**Usar como biblioteca** — agente do PC pronto ([HASS.Agent.NET10](https://github.com/v1k70rk4/HASS.Agent.NET10)
ou, se não servir, agente próprio com [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor)),
broker MQTT gratuito em nuvem, tomada inteligente Wi-Fi (Tuya/Smart Life) para ligar; **app Android criado do zero**.

Nenhum projeto cobre o MVP inteiro. O lado do PC (status, desligar, reiniciar, abrir apps) já existe pronto e com
licença MIT no HASS.Agent.NET10, que fala MQTT sem precisar de Home Assistant. O que falta é justamente o app Android
que funcione de fora de casa e a ESP32 que ligue o PC — e para isso só há projetos pequenos sem licença, que servem de
referência de arquitetura (ESP32 + Wake-on-LAN + MQTT na nuvem, que contorna o CGNAT da Claro).

**Revisão (2026-12-06):** o Enildo trocou a ESP32 por uma **tomada inteligente Wi-Fi com medidor de consumo**. A
tomada já fala com a nuvem do fabricante (contorna o CGNAT), mostra pelo consumo se o PC está desligado/ligado/travado e
permite forçar reinício. O PC liga com a BIOS em "Restore on AC Power Loss = Power On". A ESP32 fica como alternativa.

## Candidatos

| Projeto | O que faz | Cobre do MVP | Licença | Último commit | Stars | Stack | Observação |
|---|---|---|---|---|---|---|---|
| [v1k70rk4/HASS.Agent.NET10](https://github.com/v1k70rk4/HASS.Agent.NET10) | Agente Windows: sensores, comandos (desligar, reiniciar, abrir app) via MQTT | 3 de 5 (itens 2, 3, 4 no PC) | MIT | 2026-12 | 111 | C# .NET 10 | Fork ativo do original. Conferir no plano: temperatura/disco e segurança dos comandos. |
| [LAB02-Research/HASS.Agent](https://github.com/LAB02-Research/HASS.Agent) | Agente original | 3 de 5 | MIT | 2023-10 | 1,9k | C# | Parado; só documentação. |
| [m1vz/dsadwww](https://github.com/m1vz/dsadwww) | ESP32 + WoL + MQTT (HiveMQ grátis) + PWA, em português | 1 de 5 | **Sem licença** | 2026-09 | 2 | C++ / PWA | Só inspiração de arquitetura. |
| [seriousm4x/UpSnap](https://github.com/seriousm4x/UpSnap) | Painel web de WoL com status | 1–2 de 5 | MIT | 2026-11 | 6,5k | Go / Svelte | Precisa de servidor sempre ligado em casa — não cabe. |
| [zevnda/woland](https://github.com/zevnda/woland) | App Android de WoL | 1 de 5 | MIT | 2026-05 | 12 | TypeScript | Só funciona na rede local. |

## Ligar o PC sem comprar nada (pedido do Enildo)
Conclusão: **não há como ligar sob demanda de outra cidade sem algum aparelho sempre ligado em casa.** Com CGNAT, o
sinal precisa sair de dentro da rede, e o PC desligado não escuta a internet.
- WoL no roteador Claro: nenhum manual Claro encontrado cita a função; e mesmo se tivesse, não seria acessível de fora.
  Vale só uma olhada no painel (192.168.0.1 ou 192.168.1.1).
- PC em suspensão + Tailscale: não acorda o PC; quem manda o pacote ainda precisa estar na rede de casa.
- Intel AMT/vPro: só em PCs corporativos e exige servidor de relay.
- **Funciona sem comprar:** despertar agendado pela BIOS (RTC, "Power On By RTC") — liga em horário fixo, não quando
  eu quiser. Pode virar ideia "Depois" como reserva.
- **Funciona se já tiver:** celular Android velho sempre no carregador fazendo o papel da ESP32.
- Decisão final: tomada inteligente com medidor (~R$ 35–50), comprada depois do app pronto.

## O que muda no trabalho
- PC: avaliar o HASS.Agent.NET10 no plano; se atender, só configurar (sensores, comandos de desligar/reiniciar/abrir
  Steam e Claude). Se não, escrever um agente pequeno em .NET com LibreHardwareMonitor.
- Comunicação: broker MQTT gratuito na nuvem (ex.: HiveMQ Cloud, plano grátis), com TLS e usuário/senha por aparelho.
- Tomada: controlar pela nuvem Tuya (ligar/desligar, ler consumo). **A decidir no plano** como o app fala com ela —
  API de nuvem da Tuya (conta de desenvolvedor gratuita; verificar se o plano grátis expira e precisa renovar) ou
  bibliotecas como [tinytuya](https://github.com/jasonacox/tinytuya) (MIT). Plano B: usar o app Smart Life só para ligar.
- Regra de segurança: cortar a tomada só depois de o Windows desligar, ou quando o PC estiver travado (confirmação).
- Android: app próprio do zero — é o centro do projeto.
- Riscos: broker grátis e nuvem Tuya sem garantia; comandos remotos no PC precisam ficar restritos a uma lista fixa.

## Referências (entram nos créditos do README)
- HASS.Agent.NET10 — https://github.com/v1k70rk4/HASS.Agent.NET10 — v1k70rk4 (fork de LAB02-Research) — agente do PC — MIT
- LibreHardwareMonitor — https://github.com/LibreHardwareMonitor/LibreHardwareMonitor — LibreHardwareMonitor — sensores (se agente próprio) — MPL-2.0
- m1vz/dsadwww — https://github.com/m1vz/dsadwww — m1vz — inspiração de arquitetura ESP32 + MQTT — sem licença (nenhum código copiado)
- tinytuya — https://github.com/jasonacox/tinytuya — Jason Cox — referência para controlar a tomada Tuya — MIT (a confirmar no plano)
- Guia Tailscale + UpSnap — https://tailscale.com/blog/wake-on-lan-tailscale-upsnap — referência sobre WoL remoto

## Como foi buscado
GitHub (HASS.Agent, IOTLink, esp32 wake on lan mqtt/telegram, wake on lan android, UpSnap, LibreHardwareMonitor) e web
(CGNAT Claro, manuais de roteadores Claro, Modern Standby/Wake on Pattern, Tailscale e WoL, HiveMQ Cloud, Task
Scheduler WakeToRun, RTC alarm, Intel AMT). Agente pesquisador (Claude). A busca paralela pelo Gemini falhou por
permissão do agy e não contribuiu.
