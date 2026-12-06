# novo-app — instruções para agentes de IA (Claude Code, Antigravity)

Projeto novo (nome provisório; ideia em definição). Stack: a definir (depois do /plano).

## Processo
Este projeto segue a metodologia **metodo-apps**. O estado do trabalho está em `docs/`:
`IDEIA.md` → `PESQUISA.md` → `SPEC.md` → `PLANO.md` (tarefas) e `docs/mudancas/` para funcionalidades novas.
Use `/processo` para saber a próxima etapa. Bug pequeno: plan mode → corrigir → testar → commit, sem documentos.

## Comandos
- Compilar: `<comando>`
- Testar: `<comando>`
- Rodar: `<comando>`
- Instalar localmente: `scripts\Instalar.ps1`

## Regras do projeto
- Branch `feat/...` ou `fix/...`; merge na `main` só com testes passando.
- Commits em português, curtos, no imperativo.
- Nunca commitar segredos (.env, certificados, tokens). Saídas locais ficam em `app\`, `out\`, `bin\` (ignoradas).
- <regras específicas deste projeto>
