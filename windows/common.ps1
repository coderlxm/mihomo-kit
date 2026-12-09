$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$InstallDir = Join-Path $env:ProgramData 'mihomo'
$ProfileDir = Join-Path $InstallDir 'profile'
$TaskName = 'MihomoCore'
$Marker = Join-Path $InstallDir '.mihomo-kit'

function Assert-Administrator {
    $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)
    if (!$Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw '请以管理员身份打开 PowerShell。'
    }
}

function Get-MihomoTask {
    Get-ScheduledTask -TaskName $TaskName -TaskPath '\' -ErrorAction SilentlyContinue
}

function Stop-MihomoTask {
    $Task = Get-MihomoTask
    if ($Task -and $Task.State -in 'Running', 'Queued') {
        Stop-ScheduledTask -InputObject $Task
        for ($Attempt = 0; $Attempt -lt 30; $Attempt++) {
            if ((Get-MihomoTask).State -notin 'Running', 'Queued') { return }
            Start-Sleep -Seconds 1
        }
        throw '计划任务停止超时。'
    }
}
