#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('prepare','install')][string]$Action,
    [Parameter(Mandatory)][ValidatePattern('^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$')][string]$Version,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$Sha256,
    [Parameter(Mandatory)][ValidateRange(1,2147483647)][long]$Size,
    [Parameter(Mandatory)][int]$OwnerPid
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$old = [IO.Path]::GetFullPath($PSScriptRoot)
$parent = [IO.Directory]::GetParent($old).FullName
$exe = 'PoB2 Bilingual.exe'
$installed = [IO.File]::ReadAllText((Join-Path $old 'cn/release.json')) | ConvertFrom-Json
if ($installed.repository -cnotmatch '^allonli/[A-Za-z0-9-]+$' -or [version]$Version -le [version]$installed.version) {
    throw '更新来源或版本不符'
}
$zip = Join-Path $old "cn/package-$Sha256.zip"
if ([IO.File]::Exists($zip) -and ([IO.File]::GetAttributes($zip) -band [IO.FileAttributes]::ReparsePoint)) {
    throw '拒绝下载到链接'
}
# 运行时不依赖开发者机器的 Python、交接目录或编译工具。
if ($Action -eq 'prepare') {
    $url = "https://github.com/$($installed.repository)/releases/download/cn-v$Version/PoB2-Bilingual-Windows-x64.zip"
    if (![IO.File]::Exists($zip) -or [IO.FileInfo]::new($zip).Length -lt $Size) {
        $curl = "$env:SystemRoot\System32\curl.exe"
        $options = @('-fsSL', '--proto', '=https', '--proto-redir', '=https', '--connect-timeout', '15',
                     '--max-time', '1800', '--speed-limit', '1024', '--speed-time', '45',
                     '--output', $zip, $url)
        $resume = [IO.File]::Exists($zip) -and [IO.FileInfo]::new($zip).Length -gt 0
        if ($resume) {
            & $curl -q --continue-at '-' @options
            # 仅在代理拒绝 Range 时重新下载，普通断网保留已有部分。
            if ($LASTEXITCODE -eq 33) { $resume = $false }
        }
        if (!$resume) { & $curl -q @options }
        if ($LASTEXITCODE -or [IO.FileInfo]::new($zip).Length -lt $Size) { throw '下载中断，可以重试' }
    }
}
if ([IO.FileInfo]::new($zip).Length -ne $Size -or (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $Sha256) {
    [IO.File]::Delete($zip)
    throw '更新包长度或摘要不符，请重试'
}
if ($Action -eq 'prepare') { return }

# 等待用户自己保存并退出。应用关掉后才读取最终 Profile。
$owner = Get-Process -Id $OwnerPid -ErrorAction SilentlyContinue
if ($owner) {
    if ($owner.Path -ine (Join-Path $old $exe)) { throw '启动程序不匹配' }
    $owner.WaitForExit()
}
Set-Location -LiteralPath $parent
[Environment]::CurrentDirectory = $parent
$id = [guid]::NewGuid().ToString('N')
$backup = Join-Path $parent "PoB2-Previous-$id"
$name = ".pob2-verified-$id"
$new = Join-Path $parent $name
& (Join-Path $old 'Install-Update.ps1') -ZipPath $zip -Sha256 $Sha256 -TargetName $name
$info = [IO.File]::ReadAllText((Join-Path $new 'cn/release.json')) | ConvertFrom-Json
if ($info.version -cne $Version -or $info.repository -cne $installed.repository -or
    $info.build -le $installed.build -or [version]$info.core -lt [version]$installed.core) {
    throw '程序版本或更新通道错误'
}
if (Test-Path -LiteralPath (Join-Path $old 'cn/update-off')) {
    [IO.File]::WriteAllText((Join-Path $new 'cn/update-off'), '')
}
$marker = Join-Path $old "cn/boot-$id"
$app = $null
$activated = $false
[IO.Directory]::Move($old, $backup)
try {
    [IO.Directory]::Move($new, $old)
    $activated = $true
    $env:POB_UPDATE_BOOT = $id
    try {
        $app = Start-Process -FilePath (Join-Path $old $exe) -WorkingDirectory $old -PassThru
    } finally {
        Remove-Item Env:POB_UPDATE_BOOT -ErrorAction SilentlyContinue
    }
    # 新进程出现不等于 UI 已可用。首帧确认后才完成安装。
    $ready = $false
    for ($i = 0; $i -lt 180; $i++) {
        if ([IO.File]::Exists($marker) -and [IO.File]::ReadAllText($marker) -ceq $Version) {
            $ready = $true
            break
        }
        if ($app.HasExited) { break }
        Start-Sleep -Milliseconds 500
    }
    if (!$ready) { throw '新版未完成启动' }
} catch {
    # 无响应的窗口可能已有未保存的构筑，保留旧目录并让用户自行退出。
    if ($app -and !$app.HasExited) { throw }
    if ($activated) { [IO.Directory]::Move($old, $new) }
    [IO.Directory]::Move($backup, $old)
    Start-Process -FilePath (Join-Path $old $exe) -WorkingDirectory $old
    throw
} finally {
    if ([IO.File]::Exists($marker)) { [IO.File]::Delete($marker) }
}
[IO.File]::Delete((Join-Path $backup "cn/package-$Sha256.zip"))
