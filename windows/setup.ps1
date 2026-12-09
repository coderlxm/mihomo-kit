[CmdletBinding()]
param([string]$ConfigFile, [switch]$CheckOnly)

. (Join-Path $PSScriptRoot 'common.ps1')
$Repo = Split-Path -Parent $PSScriptRoot
if (!$ConfigFile) { $ConfigFile = Join-Path $Repo 'output\windows\config.yaml' }
$Version = 'v1.19.34'
$DashboardVersion = 'v3.30.0'
$Temp = $null
$Stage = '初始化'

function Save-ReleaseAsset([string]$Uri, [string]$Destination, [string]$Sha256) {
    Invoke-WebRequest -UseBasicParsing -Uri $Uri -OutFile $Destination -TimeoutSec 180
    if ((Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash -ne $Sha256) {
        throw 'SHA-256 校验失败。'
    }
}

function Set-MihomoDirectoryAcl([string]$Directory) {
    $Acl = [Security.AccessControl.DirectorySecurity]::new()
    $Acl.SetAccessRuleProtection($true, $false)
    foreach ($Sid in 'S-1-5-18', 'S-1-5-32-544') {
        $Identity = [Security.Principal.SecurityIdentifier]::new($Sid)
        $Rule = [Security.AccessControl.FileSystemAccessRule]::new(
            $Identity, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
        $Acl.AddAccessRule($Rule)
    }
    Set-Acl -LiteralPath $Directory -AclObject $Acl
}

try {
    if (!$CheckOnly) {
        $Stage = '检查管理员权限和现有计划任务'
        Assert-Administrator
        if (!(Test-Path -LiteralPath $Marker) -and
            ((Get-MihomoTask) -or (Test-Path -LiteralPath $InstallDir))) {
            throw '安装位置或任务名已被占用。'
        }
    }
    $Stage = '准备待校验配置'
    $Temp = Join-Path ([IO.Path]::GetTempPath()) ('mihomo-kit-' + [guid]::NewGuid().ToString('N'))
    $TempProfile = Join-Path $Temp 'profile'
    New-Item -ItemType Directory -Path $TempProfile -Force | Out-Null
    $TempConfig = Join-Path $TempProfile 'config.yaml'
    Copy-Item -LiteralPath $ConfigFile -Destination $TempConfig
    $Stage = '下载并校验 Mihomo 核心'
    $CoreZip = Join-Path $Temp 'mihomo.zip'
    $CoreDir = Join-Path $Temp 'core'
    Save-ReleaseAsset "https://github.com/MetaCubeX/mihomo/releases/download/$Version/mihomo-windows-amd64-$Version.zip" $CoreZip 'f6b855de8722781caea62686f0301f89625fc558d48c1103ffdd98dad7f7f488'
    Expand-Archive -LiteralPath $CoreZip -DestinationPath $CoreDir
    $Executables = @(Get-ChildItem -LiteralPath $CoreDir -Filter 'mihomo*.exe' -File -Recurse)
    if ($Executables.Count -ne 1) { throw '核心发布包缺少唯一的可执行文件。' }

    $Stage = '校验配置'
    & $Executables[0].FullName '-t' '-d' $TempProfile '-f' $TempConfig *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Mihomo 配置校验失败。' }
    if ($CheckOnly) {
        Write-Host "Mihomo $Version 配置校验通过。"
        return
    }

    $Stage = '下载并校验离线面板'
    $DashboardZip = Join-Path $Temp 'zashboard.zip'
    $DashboardDir = Join-Path $Temp 'panel'
    Save-ReleaseAsset "https://github.com/Zephyruso/zashboard/releases/download/$DashboardVersion/dist.zip" $DashboardZip '1f91c014e61e768240a86ad0a9bd565b247ec5a0e26b125fb5d19076682905b7'
    Expand-Archive -LiteralPath $DashboardZip -DestinationPath $DashboardDir
    $Dashboard = Join-Path $DashboardDir 'dist'
    if (!(Test-Path -LiteralPath (Join-Path $Dashboard 'index.html'))) { throw '面板发布包缺少入口。' }

    $Stage = '写入安装目录'
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Set-MihomoDirectoryAcl $InstallDir
    New-Item -ItemType File -Path $Marker -Force | Out-Null
    $BinDir = Join-Path $InstallDir 'bin'
    $OpsDir = Join-Path $InstallDir 'ops'
    New-Item -ItemType Directory -Path $BinDir, $OpsDir, $ProfileDir -Force | Out-Null
    Stop-MihomoTask
    $Core = Join-Path $BinDir 'mihomo.exe'
    $Config = Join-Path $ProfileDir 'config.yaml'
    if (Test-Path -LiteralPath $Config) {
        Copy-Item -LiteralPath $Config -Destination (Join-Path $ProfileDir 'config.previous.yaml') -Force
    }
    Copy-Item -LiteralPath $Executables[0].FullName -Destination $Core -Force
    Copy-Item -LiteralPath $TempConfig -Destination $Config -Force
    foreach ($Name in 'geoip.dat', 'geosite.dat', 'country.mmdb') {
        $Geo = Join-Path $TempProfile $Name
        if ((Test-Path -LiteralPath $Geo) -and !(Test-Path -LiteralPath (Join-Path $ProfileDir $Name))) {
            Copy-Item -LiteralPath $Geo -Destination $ProfileDir
        }
    }
    $InstalledDashboard = Join-Path $ProfileDir 'ui'
    if (Test-Path -LiteralPath $InstalledDashboard) {
        Remove-Item -LiteralPath $InstalledDashboard -Recurse -Force
    }
    Copy-Item -LiteralPath $Dashboard -Destination $InstalledDashboard -Recurse
    foreach ($Name in 'common.ps1', 'mihomo-ctl.ps1', 'uninstall.ps1') {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $Name) -Destination $OpsDir -Force
    }

    $Stage = '注册并启动 MihomoCore'
    $Arguments = '-d "{0}" -f "{1}"' -f $ProfileDir, $Config
    $Action = New-ScheduledTaskAction -Execute $Core -Argument $Arguments -WorkingDirectory $ProfileDir
    $Principal = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    $Trigger = New-ScheduledTaskTrigger -AtStartup
    $TaskSettings = @{
        StartWhenAvailable = $true
        ExecutionTimeLimit = [TimeSpan]::Zero
        AllowStartIfOnBatteries = $true
        DontStopIfGoingOnBatteries = $true
        RestartCount = 3
        RestartInterval = [TimeSpan]::FromMinutes(1)
        MultipleInstances = 'IgnoreNew'
    }
    $Settings = New-ScheduledTaskSettingsSet @TaskSettings
    $Task = Register-ScheduledTask -TaskName $TaskName -TaskPath '\' -Action $Action -Principal $Principal -Trigger $Trigger -Settings $Settings -Force
    Start-ScheduledTask -InputObject $Task
    Write-Host '已注册 MihomoCore 开机任务并提交启动请求。可用 mihomo-ctl.ps1 Status 确认状态。'
} catch {
    [Console]::Error.WriteLine("Mihomo 安装或校验失败。阶段 $Stage。")
    exit 1
} finally {
    if ($Temp -and (Test-Path -LiteralPath $Temp)) {
        Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
