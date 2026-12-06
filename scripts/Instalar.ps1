<#
.SYNOPSIS
  Instala o agente do novo-app neste PC: publica, copia para %LOCALAPPDATA%\novo-app\bin e cria a tarefa
  agendada "novo-app agente" que inicia no logon.
.NOTES
  Pede elevação sozinho. Não mexe em config.dat nem em outros arquivos de %LOCALAPPDATA%\novo-app além de bin\.
#>
param(
    # Preenchidos pelo próprio script ao se relançar como administrador (mantém o usuário original).
    [string]$PastaDados,
    [string]$Usuario
)

$ErrorActionPreference = 'Stop'
$NomeTarefa = 'novo-app agente'

# --- Elevação -------------------------------------------------------------------------------------------------
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host 'Pedindo permissão de administrador...' -ForegroundColor Yellow
    $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"",
        '-PastaDados', "`"$(Join-Path $env:LOCALAPPDATA 'novo-app')`"",
        '-Usuario', "`"$env:USERDOMAIN\$env:USERNAME`"")
    Start-Process powershell.exe -Verb RunAs -ArgumentList $args2 -Wait
    exit
}

if (-not $PastaDados) { $PastaDados = Join-Path $env:LOCALAPPDATA 'novo-app' }
if (-not $Usuario)    { $Usuario = "$env:USERDOMAIN\$env:USERNAME" }
$PastaBin  = Join-Path $PastaDados 'bin'
$ExeFinal  = Join-Path $PastaBin 'Agente.exe'
$Config    = Join-Path $PastaDados 'config.dat'
$Projeto   = Join-Path (Split-Path $PSScriptRoot -Parent) 'src\Agente'

function Perguntar([string]$texto) {
    $r = Read-Host "$texto (s/n)"
    return $r -match '^[sSyY]'
}

try {
    Write-Host "== Instalação do agente novo-app ==" -ForegroundColor Cyan
    Write-Host "Usuário: $Usuario"
    Write-Host "Destino: $PastaBin"

    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
        throw 'O .NET SDK não foi encontrado. Instale em https://dotnet.microsoft.com/download e rode de novo.'
    }

    # --- 1. Publicar -----------------------------------------------------------------------------------------
    $temp = Join-Path ([IO.Path]::GetTempPath()) ("novo-app-publish-" + [guid]::NewGuid().ToString('N'))
    Write-Host "`n[1/6] Compilando o agente..." -ForegroundColor Cyan
    & dotnet publish $Projeto -c Release -r win-x64 --self-contained false -o $temp
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar (dotnet publish).' }

    # --- 2. Parar o agente em execução e copiar --------------------------------------------------------------
    Write-Host "`n[2/6] Copiando arquivos..." -ForegroundColor Cyan
    if (Get-ScheduledTask -TaskName $NomeTarefa -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $NomeTarefa -ErrorAction SilentlyContinue
    }
    Get-Process -Name 'Agente' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($PastaBin, [StringComparison]::OrdinalIgnoreCase) } |
        ForEach-Object { $_ | Stop-Process -Force; $_.WaitForExit(10000) | Out-Null }

    if (Test-Path $PastaBin) { Remove-Item $PastaBin -Recurse -Force }
    New-Item -ItemType Directory -Path $PastaBin -Force | Out-Null
    Copy-Item (Join-Path $temp '*') $PastaBin -Recurse -Force
    Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue

    # --- 3. Tarefa agendada ----------------------------------------------------------------------------------
    Write-Host "`n[3/6] Criando a tarefa agendada '$NomeTarefa'..." -ForegroundColor Cyan
    $acao = New-ScheduledTaskAction -Execute $ExeFinal -WorkingDirectory $PastaBin
    $gatilho = New-ScheduledTaskTrigger -AtLogOn -User $Usuario
    $principal = New-ScheduledTaskPrincipal -UserId $Usuario -LogonType Interactive -RunLevel Highest
    $config = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
        -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
        -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $NomeTarefa -Action $acao -Trigger $gatilho -Principal $principal `
        -Settings $config -Description 'Agente do novo-app: liga o PC ao app do celular (MQTT).' -Force | Out-Null
    Write-Host 'Tarefa criada (inicia no logon, com privilégio elevado).'

    # --- 4. Pareamento ---------------------------------------------------------------------------------------
    Write-Host "`n[4/6] Pareamento com o celular" -ForegroundColor Cyan
    if (Test-Path $Config) {
        Write-Host 'Já pareado (config.dat existe); mantido como está. Para mostrar o QR de novo: Agente.exe --mostrar-qr'
    }
    else {
        Write-Host 'Este PC ainda NÃO está pareado: o agente não conecta antes disso.' -ForegroundColor Yellow
        Write-Host 'O pareamento abre uma janela própria; tenha em mãos os dados do broker (docs\CONFIGURACAO.md).'
        if (Perguntar 'Rodar o pareamento agora?') {
            # Sem -Wait: no PowerShell 5.1 ele espera a árvore inteira (inclusive o visualizador de imagem do QR).
            $p = Start-Process -FilePath $ExeFinal -ArgumentList '--parear' -WorkingDirectory $PastaBin -PassThru
            $p.WaitForExit()
            if ($p.ExitCode -ne 0) { Write-Host "O pareamento terminou com erro (código $($p.ExitCode))." -ForegroundColor Yellow }
        }
        else {
            Write-Host "Depois, rode:  & '$ExeFinal' --parear"
        }
    }

    # --- 5. PawnIO -------------------------------------------------------------------------------------------
    Write-Host "`n[5/6] Driver PawnIO (leitura de temperatura/consumo)" -ForegroundColor Cyan
    if (Get-Service -Name 'PawnIO' -ErrorAction SilentlyContinue) {
        Write-Host 'PawnIO já instalado.'
    }
    else {
        Write-Host 'PawnIO não encontrado. Sem ele, algumas métricas de CPU/placa podem não aparecer.' -ForegroundColor Yellow
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            if (Perguntar 'Instalar o PawnIO pelo winget (namazso.PawnIO)?') {
                & winget install --id namazso.PawnIO -e --accept-source-agreements --accept-package-agreements
                if ($LASTEXITCODE -ne 0) { Write-Host 'O winget não concluiu. Instale manualmente: https://pawnio.eu' -ForegroundColor Yellow }
            }
        }
        else {
            Write-Host 'winget indisponível. Baixe o instalador oficial em https://pawnio.eu'
        }
    }

    # --- 6. Iniciar ------------------------------------------------------------------------------------------
    Write-Host "`n[6/6] Iniciando o agente..." -ForegroundColor Cyan
    if (Test-Path $Config) {
        Start-ScheduledTask -TaskName $NomeTarefa
        Write-Host 'Agente iniciado.'
    }
    else {
        Write-Host 'Não iniciei porque falta o pareamento. Depois de parear, rode: Start-ScheduledTask -TaskName "novo-app agente"'
    }

    Write-Host @"

== Como conferir ==
- Log do agente:  Get-Content "$PastaDados\agente.log" -Tail 30
- Tarefa:         Get-ScheduledTask -TaskName "$NomeTarefa" | Get-ScheduledTaskInfo
- No app do celular: o PC aparece como "Ligado" e as métricas atualizam a cada 10 s.

== Para o PC voltar sozinho depois de uma queda de energia ==
1) Login automático do Windows (sem ele o agente só inicia após alguém entrar):
   Sysinternals Autologon: https://learn.microsoft.com/sysinternals/downloads/autologon
   (baixe, abra, informe usuário/senha e clique em Enable)
2) BIOS/UEFI: ative "Restore on AC Power Loss" = "Power On" (o nome varia: "AC Back", "After Power Loss").
"@ -ForegroundColor Green
}
catch {
    Write-Host "`nErro: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    Read-Host "`nAperte Enter para fechar"
}
