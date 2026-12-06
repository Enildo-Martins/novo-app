# novo-app — instruções para agentes de IA (Claude Code, Antigravity)

Projeto novo (nome provisório). Stack: Flutter (app Android, src/mobile) + .NET 10 (agente do PC, src/Agente).

## Processo
Este projeto segue a metodologia **metodo-apps**. O estado do trabalho está em `docs/`:
`IDEIA.md` → `PESQUISA.md` → `SPEC.md` → `PLANO.md` (tarefas) e `docs/mudancas/` para funcionalidades novas.
Use `/processo` para saber a próxima etapa. Bug pequeno: plan mode → corrigir → testar → commit, sem documentos.

## Comandos
- Compilar: `dotnet build src/Agente.slnx` e `cd src/mobile; flutter build apk --debug`
- Testar: `dotnet test src/Agente.slnx` e `cd src/mobile; flutter test`
- Rodar: `cd src/mobile; flutter run`
- Instalar o agente localmente: `scripts\Instalar.ps1` (desinstalar: `scripts\Desinstalar.ps1`); modos do exe: `--parear`, `--mostrar-qr`, `--versao`, `--metricas`, `--testar`, `--conectar-teste`

## Regras do projeto
- Branch `feat/...` ou `fix/...`; merge na `main` só com testes passando.
- Commits em português, curtos, no imperativo.
- Nunca commitar segredos (.env, certificados, tokens). Saídas locais ficam em `app\`, `out\`, `bin\` (ignoradas).
