# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e versões em [SemVer](https://semver.org/lang/pt-BR/).

## [Não lançado]

## [0.1.0] - 2026-12-06
Primeira versão utilizável. A tomada inteligente ainda é simulada no app (T23 e T24 pendentes).

### Adicionado
- Agente do PC em .NET 10: conexão MQTT com TLS (EMQX Serverless), protocolo cifrado AES-256-GCM com validade de
  60 s e proteção contra repetição, status e métricas (temperatura, uso de CPU e memória, disco), desligar, reiniciar,
  abrir Steam e Claude, configuração cifrada com DPAPI e pareamento por QR.
- Instalador (`Instalar.ps1`) com tarefa agendada no logon, sem janela, pareamento e driver PawnIO; `Desinstalar.ps1`.
- App Android em Flutter: tela inicial com status ao vivo, ligar/desligar/reiniciar, forçar reinício, modos jogo e
  trabalho, pareamento por QR, cofre do Android para a chave.
- Bloqueio por digital ou PIN ao abrir o app e após 5 min fora dele.
- Acompanhamento com o app fechado (até 5 min) com notificação "PC pronto" ou do erro.
- Assistente de configuração: credenciais da tomada, calibração do limite de consumo e tempos de espera.
- Ícone próprio do app e das notificações.
- CI do agente e do app, com varredura de segredos (gitleaks).

### Corrigido
- Reconexão automática do app ao broker (2 s a 30 s) e aviso de "PC não respondeu" também com o app fechado.
- Fila limitada de comandos no agente e reconexão sem sessão duplicada.
