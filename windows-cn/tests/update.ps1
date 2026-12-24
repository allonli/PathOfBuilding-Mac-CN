#requires -Version 5.1
param([string]$AppFolder)
# 只在项目 tests 下创建模拟应用，完全离线。PowerShell 5.1 运行真实更新命令。
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression
$tests = [IO.Path]::GetFullPath($PSScriptRoot)
$folderName = 'update-' + [Guid]::NewGuid().ToString('N')
$dir = (New-Item -Path $tests -Name $folderName -ItemType Directory).FullName
$old = Join-Path $dir '旧版本 test'
$script = Join-Path $old 'Install-Update.ps1'
$zip = Join-Path $dir '新版 test.zip'
$exe = 'PoB2 Bilingual.exe'
$target = Join-Path $dir 'PoB2-Bilingual-1.0-win.2'

function New-TestPackage([string]$Extra = '', [string]$Channel = 'windows-private') {
    $source = [IO.File]::Open($zip, 'Create', 'Write', 'None')
    $archive = [IO.Compression.ZipArchive]::new($source, [IO.Compression.ZipArchiveMode]::Create)
    try {
        $names = @($exe, 'Launch.lua', 'cn/language.lua', 'cn/version.json', 'lua51.dll', 'SimpleGraphic.dll',
                   'Profile/', 'Profile/Builds/', 'cn/测试.txt')
        if ($Extra) { $names += $Extra }
        foreach ($name in $names) {
            $entry = $archive.CreateEntry($name)
            if ($name.EndsWith('/')) { continue }
            $writer = [IO.StreamWriter]::new($entry.Open())
            try {
                if ($name -eq 'cn/version.json') {
                    $writer.Write((@{channel=$Channel; version='1.0-win.2'; core='0.28.0'} | ConvertTo-Json))
                } else {
                    $writer.Write("new $name")
                }
            } finally { $writer.Dispose() }
        }
    } finally { $archive.Dispose(); $source.Dispose() }
}

function Invoke-TestUpdate([string]$Expected, [string]$Digest = '', [string]$Name = '') {
    if (!$Digest) { $Digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash }
    $arguments = @{ZipPath=$zip; Sha256=$Digest}
    if ($Name) { $arguments.TargetName = $Name }
    $errorMessage = ''
    try { $message = & $script @arguments } catch { $errorMessage = $_.Exception.Message }
    if ($Expected) {
        if (!$errorMessage.Contains($Expected)) { throw "预期 $Expected，得到 $errorMessage" }
        Write-Output "PASS 拒绝 $Expected"
    } else {
        if ($errorMessage) { throw $errorMessage }
        Write-Output $message
    }
}

function Get-TestDigest([string]$Root) {
    $rows = foreach ($f in (Get-ChildItem -LiteralPath $Root -File -Recurse -Force | Sort-Object FullName)) {
        $f.FullName.Substring($Root.Length) + ' ' + (Get-FileHash -LiteralPath $f.FullName).Hash
    }
    return $rows -join [Environment]::NewLine
}

try {
    [void][IO.Directory]::CreateDirectory((Join-Path $old 'Profile\Builds\副本'))
    Copy-Item -LiteralPath (Join-Path $tests '..\win\Install-Update.ps1') -Destination $script
    [IO.File]::WriteAllText((Join-Path $old 'Profile\Builds\副本\05.xml'), '<sample/>')
    [IO.File]::WriteAllText((Join-Path $old 'Profile\Settings.xml'), '<Settings mcpEnabled="false"/>')
    [IO.File]::WriteAllText((Join-Path $old 'Profile\language'), 'both_tw')
    # 用短暂等待的独立进程模拟运行状态，不打开桌面窗口或读用户档。
    $testExe = Join-Path $old $exe
    Add-Type -TypeDefinition 'class Stub { static void Main(){ System.Threading.Thread.Sleep(2000); } }' -OutputAssembly $testExe -OutputType ConsoleApplication
    $before = Get-TestDigest $old
    New-TestPackage
    $stub = Start-Process -FilePath $testExe -WindowStyle Hidden -PassThru
    try { Invoke-TestUpdate '运行中' } finally { [void]$stub.WaitForExit(5000) }
    Invoke-TestUpdate 'SHA-256' ('0' * 64)
    Invoke-TestUpdate '路径' -Name '..\越界'
    New-TestPackage '../outside.txt'
    Invoke-TestUpdate '路径'
    New-TestPackage 'cn\..\..\outside.txt'
    Invoke-TestUpdate '路径'
    New-TestPackage 'Profile/Settings.xml'
    Invoke-TestUpdate '用户资料'
    New-TestPackage -Channel 'invalid'
    Invoke-TestUpdate '通道'
    if ((Test-Path -LiteralPath $target) -or (Test-Path -LiteralPath (Join-Path $dir 'outside.txt'))) {
        throw '失败后不应创建输出'
    }
    New-TestPackage
    Invoke-TestUpdate ''
    if ((Get-TestDigest (Join-Path $old 'Profile')) -cne (Get-TestDigest (Join-Path $target 'Profile'))) {
        throw '设置或存档未完整复制'
    }
    if ([IO.File]::ReadAllText((Join-Path $target 'cn\测试.txt')) -cne 'new cn/测试.txt') {
        throw '新版内容缺失'
    }
    $installed = Get-TestDigest $target
    Invoke-TestUpdate '已存在'
    if ($before -cne (Get-TestDigest $old) -or $installed -cne (Get-TestDigest $target)) {
        throw '旧版或已安装目标被覆盖'
    }
    Write-Output 'PASS 独立安装、原目录不变、Profile 逐文件一致，可回到旧目录。'
    if ($AppFolder) {
        # 可选的完整安装包回归只接受没有任何个人资料的新构建目录。
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $app = (Resolve-Path -LiteralPath $AppFolder).Path
        if (Get-ChildItem -LiteralPath (Join-Path $app 'Profile') -File -Force -Recurse) {
            throw '完整包测试要求未运行过的干净构建目录'
        }
        $zip = Join-Path $dir '完整包.zip'
        [IO.Compression.ZipFile]::CreateFromDirectory($app, $zip, 'NoCompression', $false)
        Invoke-TestUpdate '' -Name '完整包复测'
        $installed = Join-Path $dir '完整包复测'
        $count = 0
        foreach ($source in (Get-ChildItem -LiteralPath $app -File -Force -Recurse)) {
            $dest = $installed + $source.FullName.Substring($app.Length)
            if ((Get-FileHash -LiteralPath $source.FullName).Hash -cne (Get-FileHash -LiteralPath $dest).Hash) {
                throw "文件校验不一致 $dest"
            }
            $count++
        }
        if ($before -cne (Get-TestDigest $old) -or
            (Get-TestDigest (Join-Path $old 'Profile')) -cne (Get-TestDigest (Join-Path $installed 'Profile'))) {
            throw '完整包旧版或用户资料发生变化'
        }
        Write-Output "PASS 完整包 $count 个文件摘要一致，旧版及资料完整"
    }
} finally {
    if ($dir -ceq [IO.Path]::Combine($tests, $folderName) -and $folderName -cmatch '^update-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
}
