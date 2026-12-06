# Protocolo de mensagens (app ↔ agente)

Versão 1. Atende R5, R6, R18, R19 e R21. Decisões no [PLANO.md](PLANO.md).

## Transporte
- Broker MQTT (EMQX Cloud Serverless) com TLS na porta 8883 e usuário/senha próprios para o agente e para o celular.
- O conteúdo de toda mensagem, exceto `online`, vai cifrado e autenticado com uma **chave compartilhada** de 32 bytes
  (AES-256-GCM). Quem não tem a chave não lê nem forja mensagens, mesmo com a senha do broker.

## Tópicos
Prefixo: `controlepc/<pcId>/`, onde `pcId` são 16 caracteres hexadecimais aleatórios gerados no pareamento.

| Tópico | Sentido | Retido | QoS | Conteúdo |
|---|---|---|---|---|
| `online` | agente → app | sim | 1 | Texto puro `on` ou `off`. O agente publica `on` ao conectar; `off` é o *last will*. |
| `status` | agente → app | sim | 0 | Envelope com o status, a cada 10 s. |
| `cmd` | app → agente | não | 1 | Envelope com um comando. |
| `resp` | agente → app | não | 1 | Envelope com a resposta a um comando. |

`online` vai sem cifra porque o *last will* é fixo, definido na conexão. Ele serve só de **dica** para mostrar o estado
na hora. Decisões de segurança (cortar energia, R13) usam o horário do último `status` válido, que é autenticado.

## Envelope
JSON em UTF-8:
```json
{ "v": 1, "n": "<nonce, 12 bytes em base64>", "c": "<texto cifrado + tag de 16 bytes, em base64>" }
```
- Algoritmo: AES-256-GCM, nonce aleatório de 12 bytes por mensagem, tag de 16 bytes anexada ao fim do texto cifrado.
- Dados associados (AAD): o **nome completo do tópico** em UTF-8 (ex.: `controlepc/0123456789abcdef/cmd`). Uma mensagem
  copiada de um tópico para outro não abre.
- `v` diferente de 1, base64 inválido, nonce com tamanho errado ou tag que não confere → mensagem descartada.

## Conteúdo (texto claro, JSON em UTF-8)
Campos comuns: `id` (UUID v4, texto) e `ts` (horário de envio, milissegundos desde 1970 em UTC).

**Status** (`status`):
```json
{ "id": "…", "ts": 1765030000000, "cpuTempC": 52.5, "gpuTempC": 47.0, "cpuUsoPct": 12.3, "memUsoPct": 41.0,
  "discos": [ { "nome": "C:", "livreGB": 120.4, "totalGB": 476.3 } ] }
```
Temperaturas podem ser `null` se o sensor não estiver disponível.

**Comando** (`cmd`):
```json
{ "id": "…", "ts": 1765030000000, "acao": "desligar" }
```
`acao` só pode ser `desligar`, `reiniciar`, `abrir_steam` ou `abrir_claude` (R18). Qualquer outra é ignorada e
registrada no log.

**Resposta** (`resp`):
```json
{ "id": "…", "ts": 1765030000000, "ref": "<id do comando>", "acao": "abrir_steam",
  "resultado": "ok | ja_aberto | erro", "mensagem": "texto opcional para o erro" }
```

## Validação na chegada
| Quem recebe | Regra |
|---|---|
| Agente (`cmd`) | Envelope abre com a chave; \|agora − `ts`\| ≤ 60 s; `id` não visto nos últimos 5 min (cache em memória); `acao` na lista fixa. Qualquer falha → descarta e registra no log, sem responder. |
| App (`resp`) | Envelope abre; \|agora − `ts`\| ≤ 60 s; `ref` é de um comando enviado por este app. |
| App (`status`) | Envelope abre. Não há limite de idade: um status antigo retido é exibido com o horário dele ("Sem contato desde HH:MM", R6). O app ignora um status com `ts` menor que o último já exibido. |

Os relógios do PC e do celular são sincronizados pela internet; 60 s de tolerância cobre a diferença normal.

## Pareamento (QR)
O agente mostra um QR com este JSON. Ele é segredo: quem fotografar o QR controla o PC.
```json
{ "v": 1, "host": "xxxx.s1.eu.hivemq.cloud", "porta": 8883, "usuario": "celular", "senha": "…",
  "pcId": "0123456789abcdef", "chave": "<32 bytes em base64>" }
```
O celular guarda tudo no armazenamento seguro. Para trocar a chave, roda-se o pareamento de novo, e a chave antiga para
de funcionar.
