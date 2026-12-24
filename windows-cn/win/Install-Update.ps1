#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ZipPath,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-fA-F]{64}$')][string]$Sha256,
    [string]$TargetName
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression
$old = [IO.Path]::GetFullPath($PSScriptRoot)
$parent = [IO.Directory]::GetParent($old).FullName
$exe = 'PoB2 Bilingual.exe'
$profile = Join-Path $old 'Profile'

function Assert-SafeName([string]$Name) {
    if (!$Name -or $Name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or
        $Name -match '[. ]$|^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(\.|$)') {
        throw "路径包含不允许的文件名 $Name"
    }
}

function Assert-LocalSource([string]$Path) {
    if ($Path -notmatch '^[A-Za-z]:[\\/]' -or $Path.Substring(2).Contains(':') -or
        ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($Path))).DriveType -notin 'Fixed','Removable','Ram') {
        throw '只允许本地磁盘上的安装目录和压缩包'
    }
    for ($item = $Path; $item; $item = [IO.Path]::GetDirectoryName($item)) {
        if ([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) {
            throw "拒绝链接或重解析点 $item"
        }
    }
}

function Assert-Closed {
    foreach ($proc in (Get-Process -Name 'PoB2 Bilingual' -ErrorAction SilentlyContinue)) {
        if (!$proc.Path -or $proc.Path -eq (Join-Path $old $exe)) {
            throw '请先关闭当前目录运行中的 PoB2 双语版'
        }
    }
}

function Copy-ProfileTree([IO.DirectoryInfo]$Source, [string]$Dest) {
    if ($Source.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "资料目录含有链接 $Source"
    }
    [void][IO.Directory]::CreateDirectory($Dest)
    foreach ($item in $Source.EnumerateFileSystemInfos()) {
        $next = [IO.Path]::Combine($Dest, $item.Name)
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "资料目录含有链接 $item"
        }
        if ($item -is [IO.DirectoryInfo]) {
            Copy-ProfileTree $item $next
        } else {
            [IO.File]::Copy($item.FullName, $next, $false)
        }
    }
}

Assert-LocalSource $old
if (![IO.File]::Exists((Join-Path $old $exe)) -or ![IO.Directory]::Exists($profile)) {
    throw '请从已解压的旧版程序根目录执行本脚本'
}
Assert-Closed
if ($ZipPath -match '^[\\/]|::' -or [IO.Path]::GetExtension($ZipPath) -ine '.zip') {
    throw '请指定本地 ZIP 文件'
}
$zipFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ZipPath)
Assert-LocalSource $zipFile

# 校验和解压共用同一个只读文件句柄，避免中途换包。
$file = [IO.File]::Open($zipFile, 'Open', 'Read', 'Read')
$archive = $null
$stage = $null
try {
    if ((Get-FileHash -InputStream $file -Algorithm SHA256).Hash -ine $Sha256) {
        throw 'SHA-256 校验失败，未安装'
    }
    $file.Position = 0
    $archive = [IO.Compression.ZipArchive]::new($file, [IO.Compression.ZipArchiveMode]::Read, $true)
    $files = @{}
    foreach ($entry in $archive.Entries) {
        $name = $entry.FullName.Replace('\', '/')
        $directory = $name.EndsWith('/')
        if ($directory) { $name = $name.Substring(0, $name.Length - 1) }
        foreach ($part in $name.Split('/')) { Assert-SafeName $part }
        if (($entry.ExternalAttributes -band 0x400) -or (($entry.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000) {
            throw "压缩包不允许链接 $name"
        }
        if ($name -match '^Profile(/|$)' -and (!$directory -or $name -notin 'Profile','Profile/Builds')) {
            throw '升级包不得携带用户资料'
        }
        if (!$directory) {
            if ($files.ContainsKey($name)) { throw "重复路径 $name" }
            $files[$name] = $entry
        }
    }
    foreach ($required in ($exe, 'Launch.lua', 'cn/language.lua', 'cn/version.json', 'lua51.dll', 'SimpleGraphic.dll')) {
        if (!$files.ContainsKey($required) -or !$files[$required].Length) { throw "压缩包缺少 $required" }
    }
    if ($files['cn/version.json'].Length -gt 4096) { throw '版本文件过大' }
    $reader = [IO.StreamReader]::new($files['cn/version.json'].Open())
    try { $meta = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($meta.channel -cne 'windows-private' -or $meta.version -notmatch '^[0-9][0-9a-z.-]{0,63}$') {
        throw '版本文件或更新通道不匹配'
    }
    if (!$TargetName) { $TargetName = "PoB2-Bilingual-$($meta.version)" }
    Assert-SafeName $TargetName
    $target = [IO.Path]::Combine($parent, $TargetName)
    if (Test-Path -LiteralPath $target) { throw "目标已存在，拒绝覆盖 $target" }

    # 完成全部检查后才创建随机暂存目录。最后同盘改名，已存在的目的目录永不合并。
    $stageName = '.pob2-update-' + [Guid]::NewGuid().ToString('N')
    $stage = (New-Item -Path $parent -Name $stageName -ItemType Directory).FullName
    foreach ($name in $files.Keys) {
        $dest = [IO.Path]::GetFullPath([IO.Path]::Combine($stage, $name))
        if (!$dest.StartsWith($stage + '\', [StringComparison]::OrdinalIgnoreCase)) {
            throw "压缩包路径越界 $name"
        }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        $inputStream = $files[$name].Open()
        try {
            $outputStream = [IO.File]::Open($dest, 'CreateNew', 'Write', 'None')
            try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
        } finally { $inputStream.Dispose() }
    }
    Assert-Closed
    Copy-ProfileTree ([IO.DirectoryInfo]::new($profile)) (Join-Path $stage 'Profile')
    [void][IO.Directory]::CreateDirectory((Join-Path $stage 'Profile\Builds'))
    Assert-Closed
    [IO.Directory]::Move($stage, $target)
    $stage = $null
    Write-Output "新版已就绪，未自动启动 $(Join-Path $target $exe)"
    Write-Output "回退时关闭新版并打开 $(Join-Path $old $exe)"
} finally {
    if ($archive) { $archive.Dispose() }
    $file.Dispose()
    if ($stage -and $stage -ceq [IO.Path]::Combine($parent, $stageName) -and
        $stageName -cmatch '^\.pob2-update-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}
