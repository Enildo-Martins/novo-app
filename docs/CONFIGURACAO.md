# Configuração (contas e serviços)

Passos feitos uma vez, fora do código. Nada daqui vai para o Git: senhas e chaves ficam só no PC (config protegida do
agente) e no celular (armazenamento seguro).

## 1. Broker MQTT — EMQX Cloud Serverless (grátis)
O HiveMQ Cloud Serverless foi descartado: o plano grátis acaba em 2026-12-31 e o Starter é pago (~US$ 249/mês).

1. Crie uma conta em https://cloud-intl.emqx.com (versão internacional).
2. Crie um deployment **Serverless**. Escolha a região mais próxima, por exemplo América do Norte. Confira na tela que o
   custo do plano grátis é **US$ 0** (cota de 1 milhão de minutos de sessão por mês) e configure o **limite de gasto em
   0**. Se o cadastro pedir cartão ou não deixar o limite em 0, **pare** e avise.
3. Na **Visão geral** do deployment, anote o **endereço** (algo como `xxxxxxxx.ala.us-east-1.emqxsl.com`) e a porta
   **MQTT over TLS: 8883**.
4. Em **Access Control → Authentication**, crie dois usuários com senhas fortes e diferentes:
   - `agente` — usado pelo PC;
   - `celular` — usado pelo app.
5. Guarde as senhas no seu gerenciador de senhas. Elas entram no agente no pareamento (T12), não em arquivos do projeto.

**Conferir:** no [MQTTX](https://mqttx.app) ou no cliente web do próprio console, conectar com cada usuário em
`mqtts://<endereço>:8883`. As duas devem conectar.

Uso esperado: o agente fica conectado só com o PC ligado e o app só com a tela aberta. Um mês inteiro com o PC ligado
24 h gasta ~43 mil minutos de sessão, menos de 5% da cota.

## 2. Nuvem da tomada — Tuya
Fica para a T23, depois de comprar a tomada. Os termos do plano grátis da Tuya precisam ser conferidos e anotados aqui.

## 3. PC voltar sozinho após queda de energia
1. **BIOS/UEFI:** "Restore on AC Power Loss" = **Power On** (o nome varia: "AC Back", "After Power Loss").
2. **Login automático:** [Sysinternals Autologon](https://learn.microsoft.com/sysinternals/downloads/autologon) →
   usuário, domínio (nome do PC) e a **senha** da conta (não o PIN) → Enable.
   - Se o Autologon disser que a senha está errada e a conta usa só PIN/Windows Hello, o Windows está no modo
     "somente Windows Hello", que bloqueia a senha. Desligue no PowerShell como administrador e tente de novo:
     `Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' -Name DevicePasswordLessBuildVersion -Value 0`
     (para voltar: `-Value 2`).
   - Não redefina a senha da conta local com `net user` ou por outro administrador: o Windows perde as chaves DPAPI e
     o pareamento do agente (`config.dat`) deixa de abrir. Troque a senha por Configurações → Contas → Opções de entrada.
