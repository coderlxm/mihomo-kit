[CmdletBinding()]
param([switch]$PurgeConfig)

. (Join-Path $PSScriptRoot 'common.ps1')

try {
    Assert-Administrator
    if (!(Test-Path -LiteralPath $Marker)) {
        Write-Host '没有找到 Mihomo Kit 安装。'
        return
    }
    Stop-MihomoTask
    $Task = Get-MihomoTask
    if ($Task) { Unregister-ScheduledTask -InputObject $Task -Confirm:$false }
    if ($PurgeConfig) {
        Remove-Item -LiteralPath $InstallDir -Recurse -Force
    } else {
        foreach ($Directory in 'bin', 'ops') {
            $Path = Join-Path $InstallDir $Directory
            if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
        }
    }
    Write-Host 'Mihomo Kit 已卸载。'
} catch {
    [Console]::Error.WriteLine('Mihomo 卸载失败，请检查管理员权限和 MihomoCore 任务。')
    exit 1
}
