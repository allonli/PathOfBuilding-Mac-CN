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
    # 离线执行新版辅助程序。使用相同的下载缓存、校验和安装入口，不访问用户目录。
    $candidate = Join-Path $dir '候选文件'
    $rollback = Join-Path $dir '回退文件'
    $version = '99.0.1'
    $repo = 'allonli/PoB2-Bilingual'
    $previous = '{"version":"1.1.0","core":"0.28.1","build":15,"repository":"' + $repo + '"}'
    $current = '{"version":"' + $version + '","core":"0.28.2","build":16,"repository":"' + $repo + '"}'
    $cn = Join-Path $old 'cn'
    [void][IO.Directory]::CreateDirectory($cn)
    [IO.File]::WriteAllText((Join-Path $cn 'release.json'), $previous)
    [IO.File]::WriteAllText((Join-Path $cn 'update-off'), '')
    Copy-Item -LiteralPath (Join-Path $tests '..\win\Update-Package.ps1') -Destination $old
    $helper = Join-Path $old 'Update-Package.ps1'
    $process = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

    function Invoke-Assistant([string]$Mode, [string]$Digest, [bool]$Success) {
        $len = ([IO.FileInfo]::new($zip)).Length
        $params = @('-NoLogo','-NoProfile','-NonInteractive','-ExecutionPolicy','RemoteSigned',
                    '-File', ('"'+$helper+'"'), '-Action', $Mode, '-Version', $version,
                    '-Sha256', $Digest, '-Size', $len, '-OwnerPid', '2147483647')
        $task = Start-Process -FilePath $process -ArgumentList $params -WorkingDirectory $old -PassThru -Wait -WindowStyle Hidden
        if (($task.ExitCode -eq 0) -ne $Success) { throw "更新器 $Mode 退出码异常 $($task.ExitCode)" }
    }

    function New-Candidate([int]$ExitCode, [string]$Folder) {
        [void][IO.Directory]::CreateDirectory((Join-Path $Folder 'cn'))
        if ($ExitCode -ne 0) {
            $src = "class Candidate$ExitCode { static int Main(){ return $ExitCode; } }"
        } else {
            $src = 'class Candidate0 { static void Main(){ System.IO.File.WriteAllText("cn/boot-" + System.Environment.GetEnvironmentVariable("POB_UPDATE_BOOT"), "99.0.1"); } }'
        }
        Add-Type -TypeDefinition $src -OutputAssembly (Join-Path $Folder $exe) -OutputType ConsoleApplication
        [IO.File]::WriteAllText((Join-Path $Folder 'cn/release.json'), $current)
        [IO.File]::WriteAllText((Join-Path $Folder 'cn/version.json'),
            ('{"channel":"windows-private","version":"' + $version + '"}'))
        foreach ($rel in @('Launch.lua','cn/language.lua','lua51.dll','SimpleGraphic.dll')) {
            [IO.File]::WriteAllText((Join-Path $Folder $rel), 'fixture')
        }
        [IO.File]::Delete($zip)
        [IO.Compression.ZipFile]::CreateFromDirectory($Folder, $zip, 'NoCompression', $false)
        return (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = Join-Path $dir '模拟更新包.zip'
    $failed = New-Candidate 3 $rollback
    $bad = Join-Path $cn ('package-' + ('0' * 64) + '.zip')
    Copy-Item -LiteralPath $zip -Destination $bad
    Invoke-Assistant 'prepare' ('0' * 64) $false
    if (Test-Path -LiteralPath $bad) { throw '损坏包仍在缓存中' }
    $prior = Get-TestDigest (Join-Path $old 'Profile')
    Copy-Item -LiteralPath $zip -Destination (Join-Path $cn "package-$failed.zip")
    Invoke-Assistant 'prepare' $failed $true
    Invoke-Assistant 'install' $failed $false
    if ([IO.File]::ReadAllText((Join-Path $cn 'release.json')) -cne $previous -or
        (Get-TestDigest (Join-Path $old 'Profile')) -cne $prior) { throw '失败后回退异常' }
    if (!(Get-ChildItem -LiteralPath $dir -Directory -Force -Filter '.pob2-verified-*')) {
        throw '未验证到启动失败后回退'
    }
    [IO.File]::Delete((Join-Path $cn "package-$failed.zip"))
    $ok = New-Candidate 0 $candidate
    Copy-Item -LiteralPath $zip -Destination (Join-Path $cn "package-$ok.zip")
    Invoke-Assistant 'prepare' $ok $true
    Invoke-Assistant 'install' $ok $true
    $backup = @(Get-ChildItem -LiteralPath $dir -Directory -Filter 'PoB2-Previous-*')
    if ($backup.Count -ne 1 -or [IO.File]::ReadAllText((Join-Path $cn 'release.json')) -cne $current -or
        !(Test-Path -LiteralPath (Join-Path $cn 'update-off')) -or
        (Get-TestDigest (Join-Path $old 'Profile')) -cne $prior -or
        (Get-TestDigest (Join-Path $backup[0].FullName 'Profile')) -cne $prior) { throw '更新结果或回退副本不完整' }
    Write-Output 'PASS 正确摘要重试、程序启动失败回退、正常换包和用户资料保留。'
} finally {
    if ($dir -ceq [IO.Path]::Combine($tests, $folderName) -and $folderName -cmatch '^update-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $dir -Recurse -Force
    }
}
