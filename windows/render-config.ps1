[CmdletBinding()]
param(
    [ValidateSet('windows', 'ios', 'android')]
    [string]$Target = 'windows',
    [string]$SecretsFile,
    [string]$OutputDir
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Repo = Split-Path -Parent $PSScriptRoot
if (!$SecretsFile) { $SecretsFile = Join-Path $Repo 'secrets.env' }
if (!$OutputDir) { $OutputDir = Join-Path (Join-Path $Repo 'output') $Target }
$Encoding = [Text.UTF8Encoding]::new($false, $true)
$Temporary = $null

function Stop-Render([string]$Message) {
    [Console]::Error.WriteLine($Message)
    exit 1
}

function Test-SubscriptionUrl([string]$Value) {
    $Uri = $null
    return ($Value -notmatch '\s' -and
        [Uri]::TryCreate($Value, [UriKind]::Absolute, [ref]$Uri) -and
        $Uri.Scheme -in 'https', 'http' -and $Uri.Host)
}

try {
    if (!(Test-Path -LiteralPath $SecretsFile -PathType Leaf)) {
        Stop-Render '找不到 secrets.env，请先从示例复制并填写。'
    }
    $SecretsFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($SecretsFile)
    $Values = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    foreach ($Line in [IO.File]::ReadLines($SecretsFile, $Encoding)) {
        $Line = $Line.Trim()
        if (!$Line -or $Line.StartsWith('#')) { continue }
        if ($Line -cnotmatch '^([A-Z][A-Z0-9_]*)\s*=(.*)$' -or $Values.ContainsKey($Matches[1])) {
            Stop-Render 'secrets.env 每行须为唯一的 KEY=VALUE。'
        }
        $Key = $Matches[1]
        $Value = $Matches[2].Trim()
        if ($Value.Length -ge 2 -and $Value[0] -in '"', "'" -and $Value[-1] -eq $Value[0]) {
            $Value = $Value.Substring(1, $Value.Length - 2)
        }
        if ($Value -match '[\x00-\x1f\x7f]') { Stop-Render 'secrets.env 的值含控制字符。' }
        $Values.Add($Key, $Value)
    }

    $Primary = if ($Values.ContainsKey('PRIMARY_SUB_URL')) { $Values['PRIMARY_SUB_URL'] } else { $Values['XMYUN_SUB_URL'] }
    $Secondary = if ($Values.ContainsKey('SECONDARY_SUB_URL')) { $Values['SECONDARY_SUB_URL'] } else { $Values['AIRPORT_EXT_SUB_URL'] }
    if (!(Test-SubscriptionUrl $Primary)) { Stop-Render '请在 secrets.env 填写有效的 PRIMARY_SUB_URL（HTTP 或 HTTPS）。' }
    if ($Secondary -and !(Test-SubscriptionUrl $Secondary)) {
        Stop-Render '请在 secrets.env 填写有效的 SECONDARY_SUB_URL（HTTP 或 HTTPS）。'
    }

    $Mode = if ($Secondary) { 'dual' } else { 'single' }
    $Template = switch ($Target) {
        'windows' { "win-$Mode" }
        'ios' { 'ios-clashlite' }
        'android' { 'android-clashmeta' }
    }
    $TemplatePath = Join-Path (Join-Path $Repo 'templates') "$Template.template.yaml"
    $Content = [IO.File]::ReadAllText($TemplatePath, $Encoding).Replace(([string][char]13 + [char]10), [string][char]10)
    if ($Target -ne 'windows') {
        if ($Secondary) {
            $Content = [regex]::Replace($Content, '(?m)^[ \t]*# mihomo-kit:single .*\n', '')
            $Content = $Content.Replace(' # mihomo-kit:dual', '')
            $Content = [regex]::Replace($Content, '(?m)^# mihomo-kit:dual-(?:begin|end)\n', '')
        } else {
            $Content = [regex]::Replace($Content, '(?m)^([ \t]*)# mihomo-kit:single (.*\n)', '$1$2')
            $Content = [regex]::Replace($Content, '(?m)^.* # mihomo-kit:dual\n', '')
            $Content = [regex]::Replace($Content, '(?ms)^# mihomo-kit:dual-begin\n.*?^# mihomo-kit:dual-end\n', '')
        }
    }

    $Secret = $Values['CONTROLLER_SECRET']
    if (!$Secret) {
        $Bytes = New-Object byte[] 24
        $Random = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $Random.GetBytes($Bytes) } finally { $Random.Dispose() }
        $Secret = [BitConverter]::ToString($Bytes).Replace('-', '').ToLowerInvariant()
    }
    $Replacements = @{
        PRIMARY_SUB_URL = [string]$Primary
        SECONDARY_SUB_URL = [string]$Secondary
        CONTROLLER_SECRET = [string]$Secret
    }
    $Content = [regex]::Replace($Content, '"__(PRIMARY_SUB_URL|SECONDARY_SUB_URL|CONTROLLER_SECRET)__"', {
        param($Match)
        ConvertTo-Json -InputObject $Replacements[$Match.Groups[1].Value] -Compress
    })

    $OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
    [IO.Directory]::CreateDirectory($OutputDir) | Out-Null
    $Temporary = Join-Path $OutputDir ('.config-' + [guid]::NewGuid().ToString('N'))
    $Output = Join-Path $OutputDir 'config.yaml'
    [IO.File]::WriteAllText($Temporary, $Content, $Encoding)
    if ([IO.File]::Exists($Output)) {
        [IO.File]::Replace($Temporary, $Output, [NullString]::Value)
    } else {
        [IO.File]::Move($Temporary, $Output)
    }
    Write-Host "已生成 $Target-$Mode 的 config.yaml。"
} catch {
    Stop-Render '渲染失败，请检查 UTF-8 编码、模板、输入文件和输出目录权限。'
} finally {
    if ($Temporary -and [IO.File]::Exists($Temporary)) { [IO.File]::Delete($Temporary) }
}
