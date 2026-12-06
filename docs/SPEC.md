# Especificação: controle do PC pelo celular (nome provisório: novo-app)

Status: aprovado <!-- rascunho | aprovado -->
Data: 2026-12-06
Base: biblioteca — agente do PC pronto (HASS.Agent.NET10, MIT) ou agente próprio; tomada inteligente Wi-Fi
(Tuya/Smart Life) com medidor; app Android do zero. Ver [PESQUISA.md](PESQUISA.md).

## Visão geral
App Android pessoal para ligar, acompanhar, desligar e preparar o PC de casa para uso remoto (Steam Remote Play ou
Claude), de qualquer lugar. Três partes: **app** no celular, **agente** no PC Windows e **tomada inteligente** no cabo
de força do PC. Ideia em [IDEIA.md](IDEIA.md).

## Requisitos

### Ligar
- **R1** — Quando o PC estiver desligado e eu tocar em "Ligar", o app deve religar a energia da tomada (desligar e
  ligar de novo, se ela já estiver ligada) para o PC iniciar.
- **R2** — Quando eu tocar em "Ligar", o app deve mostrar "Ligando…" até o agente do PC responder e então mostrar
  "Ligado".
- **R3** — Quando o agente não responder em até 3 minutos depois de "Ligar", o app deve mostrar "O PC não respondeu" com
  o consumo atual da tomada (para eu saber se ele ligou e travou ou nem ligou).
- **R4** — Quando o PC já estiver ligado, o botão "Ligar" deve ficar desabilitado.

### Status
- **R5** — Quando o app estiver aberto e o PC ligado, o app deve mostrar e atualizar a cada 10 s: temperatura da
  CPU e da GPU (°C), uso de CPU (%), uso de memória (%) e espaço livre de cada disco (GB e %).
- **R6** — Quando o agente parar de responder por mais de 60 s, o app deve mostrar "Sem contato desde HH:MM" no lugar
  das métricas.
- **R7** — O app deve mostrar o estado do PC combinando agente e tomada: **Desligado** (consumo abaixo do limite de
  "desligado"), **Ligando** (consumo alto, agente ainda não respondeu, até 3 min), **Ligado** (agente respondendo) ou
  **Travado?** (consumo alto e agente sem responder por mais de 3 min).
- **R8** — Quando a tomada estiver sem conexão com a internet, o app deve mostrar "Tomada sem conexão" e desabilitar
  "Ligar" e "Forçar reinício".
- **R9** — Quando o celular estiver sem internet, o app deve mostrar "Sem internet no celular" e não enviar comandos.

### Desligar e reiniciar
- **R10** — Quando eu tocar em "Desligar" ou "Reiniciar" com o PC ligado, o app deve pedir confirmação antes e então
  mandar o agente desligar/reiniciar o Windows normalmente.
- **R11** — Quando o Windows terminar de desligar por comando do app (consumo abaixo do limite de "desligado"), o app deve
  cortar a energia da tomada.
- **R12** — Quando o estado for "Travado?", o app deve oferecer "Forçar reinício", que corta a energia por 10 s e religa,
  só depois de uma confirmação explícita avisando que trabalho não salvo será perdido.
- **R13** — O app nunca deve cortar a energia com o agente respondendo, exceto pelo R11 (PC já desligado).

### Modos
- **R14** — Quando eu tocar em "Modo jogo", o app deve ligar o PC se estiver desligado (R1) e, assim que o agente
  responder, mandar abrir a Steam; se a Steam já estiver aberta, só confirmar.
- **R15** — Quando eu tocar em "Modo trabalho", idem ao R14 abrindo o app desktop do Claude.
- **R16** — Quando o modo terminar, o app deve mostrar "Steam aberta" / "Claude aberto"; se o app não abrir em 1 min,
  mostrar o erro.
- **R17** — Quando o PC terminar de ligar (por "Ligar" ou por um modo) e eu tiver saído do app nesse meio-tempo, o app deve me avisar com uma
  notificação ("PC pronto — Steam aberta" / "PC pronto — Claude aberto"); se der erro (R3, R16), a
  notificação deve dizer o erro.

### Segurança
- **R17a** — Quando eu sair do app sem ter mandado ligar o PC, o app não deve manter nenhuma atividade em segundo
  plano; depois de um "Ligar"/modo, a atividade em segundo plano deve terminar em no máximo 5 min.
- **R18** — O agente do PC só deve aceitar uma lista fixa de comandos: desligar, reiniciar, abrir Steam, abrir Claude.
  Qualquer outro comando é ignorado e registrado em log.
- **R19** — Só o meu celular (credencial própria, guardada no aparelho) deve conseguir mandar comandos ou ler o status.
  Comandos vindos de outra credencial são rejeitados.
- **R20** — Quando eu abrir o app (ou voltar a ele depois de 5 min em segundo plano), ele deve pedir a digital/PIN do celular antes de mostrar os controles.
- **R21** — Toda comunicação entre app, agente e nuvem deve ser criptografada (TLS).

### Configuração inicial
- **R22** — Quando o app for aberto pela primeira vez, ele deve guiar a configuração: conectar a conta da tomada,
  conectar ao agente do PC e calibrar o limite de "desligado" (medindo o consumo com o PC desligado).
- **R23** — O instalador do agente no PC deve configurar: iniciar com o Windows, e mostrar como ativar o login automático
  do Windows e a opção da BIOS "Restore on AC Power Loss = Power On".

## Telas e fluxos
1. **Início** — estado do PC (Desligado/Ligando/Ligado/Travado?/Sem contato), consumo da tomada em W, métricas (R5) e
   botões: Ligar, Desligar, Reiniciar, Modo jogo, Modo trabalho; "Forçar reinício" só aparece em "Travado?".
2. **Configuração** — conta da tomada, conexão com o agente, calibração do consumo, limites (3 min, 60 s).
3. **Fluxo "Modo jogo" com PC desligado** — Ligar → Ligando… → Ligado → Abrindo Steam… → Steam aberta → (eu abro o
   Steam Link no notebook).

## Dados
| Entidade | Campos (tipo) | Onde fica |
|---|---|---|
| Configuração do app | credencial do servidor de mensagens (texto, protegida), credencial da tomada (texto, protegida), id da tomada (texto), limite "desligado" (W, número), tempos (s) | Armazenamento seguro do celular |
| Status do PC | horário (data/hora), temperatura CPU e GPU (°C), CPU (%), memória (%), discos (nome, livre GB, total GB) | Enviado pelo agente; só o último fica no celular |
| Status da tomada | ligada (sim/não), consumo (W), online (sim/não) | Nuvem da tomada; lido pelo app |
| Comando | tipo (desligar/reiniciar/abrir_steam/abrir_claude), horário, origem | Mensagem app → agente; log no PC |

## Regras de negócio
- **N1** — A energia só é cortada com o PC já desligado (R11) ou em "Forçar reinício" confirmado (R12).
- **N2** — "Ligar" sempre funciona por ciclo de energia da tomada; o PC precisa da BIOS em "Restore on AC Power Loss =
  Power On".
- **N3** — Os modos só abrem programas; não fecham nada que esteja aberto.
- **N4** — O limite de "desligado" é calibrado na configuração (consumo medido com o PC desligado + margem).

## Requisitos não funcionais
- Desempenho: comando chega ao PC em até 5 s com os dois lados na internet; tela inicial abre em até 2 s.
- Segurança/privacidade: só o meu celular controla; lista fixa de comandos; TLS; credenciais no armazenamento seguro.
- Custo: nenhum serviço pago.
- Idioma: português (Brasil). Celular do Enildo: Samsung Galaxy S25 Ultra, Android 17. Mínimo suportado:
  Android 10.
- **Bateria (prioridade):** o app quase não pode gastar bateria — uso raro.
  - Fechado, o app não roda nada em segundo plano: sem serviço, sem conexão aberta, sem consultas periódicas.
  - Status e atualização a cada 10 s (R5) só acontecem com a tela do app aberta e em primeiro plano.
  - A única exceção é a espera do R17: depois de um "Ligar"/modo, o app acompanha em segundo plano por no máximo 5 min,
    com uma notificação fixa "Ligando o PC…", e para sozinho ao terminar ou dar erro.
  - Não precisa tirar o app da otimização de bateria da Samsung.
- Consciente: login automático do Windows deixa o PC sem senha para quem estiver em casa (aceito pelo Enildo).

## Dúvidas
<!-- [?] pendentes. A spec só é aprovada com esta lista vazia. -->
