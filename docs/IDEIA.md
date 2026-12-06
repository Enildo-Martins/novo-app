# Ideia: controle do PC pelo celular (nome provisório: novo-app)

Status: aprovado <!-- rascunho | aprovado -->
Data: 2026-12-06

## Problema
Quando estou longe de casa (até em outra cidade), não tenho como ligar meu PC, saber se ele está bem nem deixá-lo
pronto para uso remoto — por exemplo, abrir o Claude para ele trabalhar no PC ou abrir a Steam para jogar no notebook
pelo Remote Play — e depois desligá-lo.

## Para quem
Só para mim (Enildo). Uso pessoal, um PC e um celular.

## Como é resolvido hoje
Não é: o PC precisa ficar ligado o tempo todo ou alguém em casa tem que ligá-lo e abrir os apps.

## MVP — o mínimo para ser útil
1. Ligar o PC pelo celular, de casa ou de fora (Wake-on-LAN por uma plaquinha ESP32 que fica sempre ligada em casa).
2. Ver o status do PC: ligado/desligado (ou "sem contato desde…"), temperatura, uso de CPU/memória e espaço em disco.
3. Desligar e reiniciar o PC pelo celular.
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
- Tomada inteligente de reserva para forçar reinício quando o PC travar.
- Abrir outros apps escolhidos por mim.

## Plataforma e restrições
- Plataforma: app Android no celular + programa no PC Windows (cabo de rede) + plaquinha ESP32 em casa.
- Rede: roteador Wi-Fi 6 da Claro, sem configuração liberada e provavelmente com CGNAT — o celular não consegue
  entrar direto na rede de casa; a conexão tem que partir de dentro de casa para fora.
- Windows precisa entrar na conta sozinho depois de ligar, para os apps (Steam, Claude) poderem abrir.
- Hardware a comprar: ESP32 DevKit + cabo USB + carregador (~R$ 30–60).
- Custo: sem mensalidade (usar só serviços gratuitos).
- Segurança: o PC fica acessível pela internet, então o controle tem que ser restrito ao meu celular.
- Idioma: português.
