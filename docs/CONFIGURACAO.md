# Configuração (contas e serviços)

Passos feitos uma vez, fora do código. Nada daqui vai para o Git: senhas e chaves ficam só no PC (config protegida do
agente) e no celular (armazenamento seguro).

## 1. Broker MQTT — HiveMQ Cloud (grátis)
1. Crie uma conta em https://console.hivemq.cloud e escolha o plano **Serverless — Free**
   (100 conexões, 10 GB/mês, sem cartão).
2. Crie um cluster. Anote o **endereço** (algo como `xxxxxxxx.s1.eu.hivemq.cloud`); a porta TLS é **8883**.
3. Em **Access Management → Credentials**, crie duas credenciais com senhas fortes e diferentes:
   - `agente` — usada pelo PC;
   - `celular` — usada pelo app.
   Permissão: publicar e assinar (o plano grátis não restringe por tópico; quem garante o R19 é a chave do protocolo).
4. Guarde as senhas no seu gerenciador de senhas. Elas entram no agente no pareamento (T12), não em arquivos do projeto.

**Conferir:** no cliente web do próprio console (aba *Web Client*) ou no [MQTTX](https://mqttx.app), conectar com cada
credencial em `mqtts://<endereço>:8883`. As duas devem conectar.

Observações do plano grátis: sem SLA; mensagens retidas expiram em 3 dias (o status é republicado a cada 10 s, então
não afeta).

## 2. Nuvem da tomada — Tuya
Fica para a T23, depois de comprar a tomada. Os termos do plano grátis da Tuya precisam ser conferidos e anotados aqui.
