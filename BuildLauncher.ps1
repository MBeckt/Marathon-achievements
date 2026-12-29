# Windows .NET Framework 4.x. Run from the source checkout or unpacked release.
[CmdletBinding()]
param([string]$OutputPath, [switch]$Test)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
if (Test-Path -LiteralPath "$root\Source\Launch.cs") { $src = Join-Path $root 'Source' } else { $src = $root }
$shared = Join-Path $src 'MarathonSession.cs'
if (Test-Path -LiteralPath "$root\..\Engine\Engine-source.zip") { $root = Split-Path -Parent $root }
if (!$OutputPath) {
    if ($Test) { throw 'Provide a test output path.' }
    $OutputPath = Join-Path $root 'Marathon Achievements.exe'
}
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$opts = @('/target:winexe','/define:GOALS_ONLY')
if ($Test) { $opts = @('/target:exe','/define:GOALS_ONLY,TEST_LAUNCHER') }
& $compiler /nologo /optimize+ /platform:x64 /codepage:65001 /warnaserror+ @opts "/win32manifest:$src\Launch.manifest" "/win32icon:$src\Medal.ico" /r:System.dll,System.Drawing.dll,System.Windows.Forms.dll,System.IO.Compression.dll,System.IO.Compression.FileSystem.dll "/out:$OutputPath" "$src\Launch.cs" "$shared"
if ($LASTEXITCODE) { throw 'Could not build the achievements launcher.' }
Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256
