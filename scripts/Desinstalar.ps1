<#
.SYNOPSIS
  Remove o agente do novo-app: tarefa agendada, processo e a pasta bin\. Pergunta antes de apagar a configuração.
#>
param(
    [string]$PastaDados
)

$ErrorActionPreference = 'Stop'
$NomeTarefa = 'novo-app agente'

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host 'Pedindo permissão de administrador...' -ForegroundColor Yellow
    $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"",
        '-PastaDados', "`"$(Join-Path $env:LOCALAPPDATA 'novo-app')`"")
    Start-Process powershell.exe -Verb RunAs -ArgumentList $args2 -Wait
    exit
}

if (-not $PastaDados) { $PastaDados = Join-Path $env:LOCALAPPDATA 'novo-app' }
$PastaBin = Join-Path $PastaDados 'bin'

try {
    if (Get-ScheduledTask -TaskName $NomeTarefa -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $NomeTarefa -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $NomeTarefa -Confirm:$false
        Write-Host 'Tarefa agendada removida.'
    }
    else { Write-Host 'Tarefa agendada não existia.' }

    Get-Process -Name 'Agente' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($PastaBin, [StringComparison]::OrdinalIgnoreCase) } |
        ForEach-Object { $_ | Stop-Process -Force; $_.WaitForExit(10000) | Out-Null }

    if (Test-Path $PastaBin) {
        Remove-Item $PastaBin -Recurse -Force
        Write-Host 'Pasta bin apagada.'
    }

    $config = Join-Path $PastaDados 'config.dat'
    if (Test-Path $config) {
        $r = Read-Host 'Apagar também a configuração do pareamento (config.dat)? Será preciso parear de novo (s/n)'
        if ($r -match '^[sSyY]') {
            Remove-Item $config -Force
            Write-Host 'config.dat apagado.'
        }
        else { Write-Host 'config.dat mantido.' }
    }
    Write-Host 'Desinstalação concluída. (O driver PawnIO não é removido; use "winget uninstall namazso.PawnIO" se quiser.)'
}
catch {
    Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
}
finally {
    Read-Host "`nAperte Enter para fechar"
}
