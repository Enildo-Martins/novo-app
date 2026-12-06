# Ideia: controle do PC pelo celular (nome provisório: novo-app)

Status: aprovado <!-- rascunho | aprovado -->
Data: 2026-12-06 (revisada: ESP32 trocada por tomada inteligente)

## Problema
Quando estou longe de casa (até em outra cidade), não tenho como ligar meu PC, saber se ele está bem nem deixá-lo
pronto para uso remoto — por exemplo, abrir o Claude para ele trabalhar no PC ou abrir a Steam para jogar no notebook
pelo Remote Play — e depois desligá-lo.

## Para quem
Só para mim (Enildo). Uso pessoal, um PC e um celular.

## Como é resolvido hoje
Não é: o PC precisa ficar ligado o tempo todo ou alguém em casa tem que ligá-lo e abrir os apps.

## MVP — o mínimo para ser útil
1. Ligar o PC pelo celular, de casa ou de fora, por uma tomada inteligente Wi-Fi com medidor de consumo (BIOS em
   "ligar quando a energia voltar"). Desligar sempre pelo Windows antes de cortar a tomada.
2. Ver o status do PC: ligado/desligado/travado (também pelo consumo da tomada, ou "sem contato desde…"), temperatura,
   uso de CPU/memória e espaço em disco.
3. Desligar e reiniciar o PC pelo celular; forçar reinício cortando a tomada se ele travar.
4. Botões de modo: "Modo jogo" (garante PC ligado e Steam aberta) e "Modo trabalho" (garante PC ligado e Claude aberto).
5. Só o meu celular consegue controlar o PC.

## Fora do escopo desta versão
- Ver ou controlar a tela do PC pelo celular (já existem apps prontos para isso).
- O streaming do jogo em si (fica com o Steam Link/Remote Play).
- Controlar mais de um PC ou ter mais de um usuário.
- iPhone.

## Depois (ideias para versões futuras)
- Alertas no celular: temperatura alta, disco cheio, PC desligou sem eu mandar.
- Desligamento automático quando o PC ficar parado X minutos depois de ligado pelo app.
- Ligar por Wake-on-LAN com uma ESP32 (alternativa sem tomada).
- Ligar em horário agendado (BIOS/RTC).
- Se o PC ligar sozinho sem pedido do app (ex.: luz voltou), avisar e desligar após alguns minutos.
- Abrir outros apps escolhidos por mim.

## Plataforma e restrições
- Plataforma: app Android no celular + programa no PC Windows (cabo de rede) + tomada inteligente Wi-Fi (Tuya/Smart Life) no
  cabo de força do PC.
- Rede: roteador Wi-Fi 6 da Claro, sem configuração liberada e provavelmente com CGNAT — o celular não consegue
  entrar direto na rede de casa; a conexão tem que partir de dentro de casa para fora.
- Windows precisa entrar na conta sozinho depois de ligar, para os apps (Steam, Claude) poderem abrir.
- Hardware a comprar (depois do app pronto): tomada inteligente Wi-Fi 2,4 GHz com medidor de consumo (~R$ 35–50),
  com pino compatível com o filtro de linha iClamper (10 A ou 20 A) e formato que caiba no filtro cheio.
- Custo: sem mensalidade (usar só serviços gratuitos).
- Segurança: o PC fica acessível pela internet, então o controle tem que ser restrito ao meu celular.
- Idioma: português.
