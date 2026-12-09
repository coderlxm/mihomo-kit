[CmdletBinding()]
param(
    [ValidateSet('Start', 'Stop', 'Restart', 'Status', 'Panel', 'UI')]
    [string]$Action = 'Status'
)

. (Join-Path $PSScriptRoot 'common.ps1')

try {
    if ($Action -in 'Panel', 'UI') {
        Start-Process 'http://127.0.0.1:9090/ui/'
        return
    }
    Assert-Administrator
    if (!(Test-Path -LiteralPath $Marker)) { throw '请先安装 Mihomo Kit。' }
    $Task = Get-MihomoTask
    if (!$Task) { throw 'MihomoCore 计划任务不存在。' }
    switch ($Action) {
        'Start' {
            Start-ScheduledTask -InputObject $Task
            Write-Host 'Mihomo 启动请求已提交。'
        }
        'Stop' {
            Stop-MihomoTask
            Write-Host 'Mihomo 已停止。'
        }
        'Restart' {
            Stop-MihomoTask
            Start-ScheduledTask -InputObject $Task
            Write-Host 'Mihomo 重启请求已提交。'
        }
        'Status' {
            $Info = Get-ScheduledTaskInfo -InputObject $Task
            Write-Host ('MihomoCore 状态 {0}，上次结果 0x{1:X8}。' -f $Task.State, $Info.LastTaskResult)
        }
    }
} catch {
    [Console]::Error.WriteLine('Mihomo 操作失败，请检查管理员权限和 MihomoCore 任务。')
    exit 1
}
