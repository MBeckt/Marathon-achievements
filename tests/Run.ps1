#Requires -Version 7.2
# No game is launched. -GamePath enables the additional file-only launcher tests.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$EnginePath,[string]$GamePath)
$ErrorActionPreference='Stop'
$source=Split-Path -Parent $PSScriptRoot
$root=if (Test-Path -LiteralPath "$source\Marathon Achievements.exe") { $source } else { Split-Path -Parent $source }
$engine=(Resolve-Path -LiteralPath "$EnginePath\Source_Files").Path
$scratch=Join-Path ([IO.Path]::GetTempPath()) ("MA-checks-"+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($scratch)
if ($GamePath) { $GamePath=(Resolve-Path -LiteralPath $GamePath).Path }
Push-Location -LiteralPath $source
try {
    $lua=(Get-ChildItem -LiteralPath "$engine\Lua" -File -Filter '*.c').FullName
    & clang -I "$engine\Lua" -I "$engine\Misc" -D_CRT_SECURE_NO_WARNINGS -D__WIN32__ @lua "tests\rules.cpp" -o "$scratch\rules.exe"
    if ($LASTEXITCODE) { throw 'Cannot compile the Lua fixture' }
    & clang++ -std=c++17 "tests\policy.cpp" -o "$scratch\policy.exe"
    if ($LASTEXITCODE) { throw 'Cannot compile the policy checks' }
    & "$scratch\policy.exe"
    if ($LASTEXITCODE) { throw 'Check campaign policy' }
    foreach ($file in 'rules.lua','scenario_test.lua') {
        & "$scratch\rules.exe" "tests\$file"
        if ($LASTEXITCODE) { throw "Check $file" }
    }
    if ($GamePath) {
        [void][IO.Directory]::CreateDirectory("$scratch\Engine")
        [void][IO.Directory]::CreateDirectory("$scratch\Plugins")
        Copy-Item -LiteralPath "$root\Engine\Marathon Goals.exe" -Destination "$scratch\Engine"
        Copy-Item -LiteralPath "$root\Plugins\Marathon Achievements.zip" -Destination "$scratch\Plugins"
        & "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /optimize+ /platform:x64 /codepage:65001 /warnaserror+ /target:exe /main:MarathonGoals.TestLauncher "/win32manifest:Launch.manifest" /r:System.dll,System.Drawing.dll,System.Windows.Forms.dll,System.IO.Compression.dll,System.IO.Compression.FileSystem.dll "/out:$scratch\TestLauncher.exe" Launch.cs MarathonSession.cs tests\launcher.cs
        if ($LASTEXITCODE) { throw 'Cannot compile launcher fixture' }
        & "$scratch\TestLauncher.exe" "$GamePath" "$scratch"
        if ($LASTEXITCODE) { throw 'Check launcher routing' }
    }
} finally {
    Pop-Location
    foreach ($name in 'policy.exe','rules.exe','TestLauncher.exe','Engine\Marathon Goals.exe','Plugins\Marathon Achievements.zip') {
        [IO.File]::Delete((Join-Path $scratch $name))
    }
    foreach ($dir in "$scratch\Engine","$scratch\Plugins",$scratch) {
        if ([IO.Directory]::Exists($dir) -and [IO.Directory]::GetFileSystemEntries($dir).Length -eq 0) {
            [IO.Directory]::Delete($dir,$false)
        }
    }
}
