#Requires -Version 7.2
# Build a local x64 Aleph One fork. Steam, the SDK and game files are never accessed.
[CmdletBinding()]
param(
    [string]$EnginePath,
    [string]$Dependencies = (Join-Path $env:TEMP 'MA20-Windows-x64'),
    [string]$OutputPath,
    [string]$Python = 'py',
    [string]$Vcpkg,
    [string]$MSBuild,
    [switch]$SkipDependencies,
    [switch]$Patched
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$project = $PSScriptRoot
if (Test-Path -LiteralPath "$PSScriptRoot\..\Engine\Engine-source.zip") { $project = Split-Path -Parent $PSScriptRoot }
$pin = 'fc4c274359088614b58c91af5daa541504cb50cf'
$triplet = 'x64-windows-static'
$Dependencies = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Dependencies)
if (!$OutputPath) { $OutputPath = Join-Path $project 'Engine\Marathon Goals.exe' }
$OutputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
if ([IO.Path]::GetFileName($OutputPath) -ne 'Marathon Goals.exe') { throw 'Build to a separate Marathon Goals.exe file.' }
if (!$MSBuild) {
    $vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
    $vs = & $vswhere -latest -products '*' -version '[17.0,18.0)' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$vs) { throw 'Use Visual Studio 2022 with the Desktop development with C++ workload.' }
    $MSBuild = Join-Path $vs 'MSBuild\Current\Bin\amd64\MSBuild.exe'
}
if (!$EnginePath) {
    $EnginePath = Join-Path $Dependencies 'alephone'
    if (Test-Path -LiteralPath $EnginePath) {
        throw "Build directory exists. To reuse a patched tree pass -EnginePath '$EnginePath' -Patched."
    }
    $archive = Join-Path $project 'Engine\Engine-source.zip'
    if (Test-Path -LiteralPath $archive -PathType Leaf) {
        Expand-Archive -LiteralPath $archive -DestinationPath $EnginePath
        $Patched = $true
    } else {
        if (!(Test-Path -LiteralPath "$PSScriptRoot\apply.py")) { throw 'Extract the full download, including Engine\Engine-source.zip.' }
        & git clone --depth 1 --branch release-20260930 https://github.com/Aleph-One-Marathon/alephone.git $EnginePath
        if ($LASTEXITCODE) { throw 'Aleph One checkout failed.' }
    }
}
$EnginePath = (Resolve-Path -LiteralPath $EnginePath).Path
if (!$Patched) {
    if ((& git -C $EnginePath rev-parse HEAD) -ne $pin -or (& git -C $EnginePath status --porcelain)) {
        throw 'Use an unmodified, dedicated release-20260930 checkout or the supplied -Patched archive.'
    }
    if (!(Test-Path -LiteralPath "$PSScriptRoot\apply.py")) { throw 'Specify -Patched for the provided sources, or omit -EnginePath to unpack them automatically.' }
    & $Python (Join-Path $PSScriptRoot 'apply.py') $EnginePath
    if ($LASTEXITCODE) { throw 'Aleph One patch failed.' }
}
if (!(Test-Path -LiteralPath "$EnginePath\Source_Files\standalone.hpp") -or
    !(Select-String -LiteralPath "$EnginePath\Source_Files\Misc\achievements.cpp" -SimpleMatch 'ba::campaign.earned_now' -Quiet) -or
    !(Select-String -LiteralPath "$EnginePath\Source_Files\Lua\lua_script.cpp" -SimpleMatch 'ba::local_event' -Quiet) -or
    (Test-Path -LiteralPath "$EnginePath\Source_Files\ba_aim.hpp")) {
    throw 'Use the dedicated Marathon Achievements source.'
}
$prefix = Join-Path $Dependencies "vcpkg_installed\$triplet"
$prior = @{}
foreach ($key in @('BA_STATIC_LIBS','VCPKG_MAX_CONCURRENCY','VCPKG_DISABLE_METRICS','VCPKG_FEATURE_FLAGS')) {
    $prior[$key] = [Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    if (!$SkipDependencies) {
        if (!$Vcpkg) {
            $Vcpkg = if ($env:VCPKG_ROOT) { Join-Path $env:VCPKG_ROOT 'vcpkg.exe' } else { (Get-Command vcpkg.exe).Source }
        }
        $Vcpkg = (Resolve-Path -LiteralPath $Vcpkg).Path
        $spec = Get-Content "$EnginePath\vcpkg.json" -Raw | ConvertFrom-Json
        $spec.dependencies = @($spec.dependencies | Where-Object { $_.name -notin @('steamworks-sdk','catch2') })
        $spec | Add-Member -NotePropertyName 'builtin-baseline' -NotePropertyValue '49d19a16f0c6a637ba4c649e3ad6d0639cde466b'
        $specText = $spec | ConvertTo-Json -Depth 15
        $tripText = @'
set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE static)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_BUILD_TYPE release)
'@
        foreach ($file in @("$Dependencies\vcpkg.json","$Dependencies\trip\$triplet.cmake")) {
            $body = if ($file.EndsWith('.json')) { $specText } else { $tripText }
            if (Test-Path -LiteralPath $file) {
                if (([IO.File]::ReadAllText($file).Trim() -replace '\r\n',"`n") -cne ($body.Trim() -replace '\r\n',"`n")) {
                    throw "Choose a fresh dependency directory. Existing build configuration differs at $file"
                }
            } else {
                [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
                Set-Content -LiteralPath $file -Value $body -Encoding utf8NoBOM
            }
        }
        $env:VCPKG_MAX_CONCURRENCY='6'
        $env:VCPKG_DISABLE_METRICS='1'
        $env:VCPKG_FEATURE_FLAGS='manifests'
        Push-Location -LiteralPath $Dependencies
        try {
            $install = @('install',"--triplet=$triplet","--overlay-triplets=$Dependencies\trip",
                "--x-buildtrees-root=$Dependencies\bt","--x-packages-root=$Dependencies\packages",
                "--downloads-root=$Dependencies\downloads",'--clean-buildtrees-after-build','--clean-packages-after-build')
            & $Vcpkg @install
            if ($LASTEXITCODE) { throw 'vcpkg install failed.' }
        } finally { Pop-Location }
    }
    $libs = @(Get-ChildItem -LiteralPath "$prefix\lib" -File -Filter '*.lib')
    if (!$libs.Count) { throw 'No static libraries found.' }
    $env:BA_STATIC_LIBS=($libs.Name -join ';')
    $buildArgs = @("$EnginePath\VisualStudio\AlephOne.sln",'/m:2','/t:AlephOne','/p:Configuration=Release',
        '/p:Platform=x64','/p:VcpkgEnabled=false','/p:VcpkgEnableManifest=false','/p:VcpkgManifestInstall=false',
        "/p:ForceImportBeforeCppTargets=$PSScriptRoot\Goals.targets","/p:BaRoot=$prefix",'/p:CL_MPCount=6','/v:minimal','/nologo')
    & $MSBuild @buildArgs
    if ($LASTEXITCODE) { throw 'Aleph One build failed.' }
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $OutputPath))
    [IO.File]::Copy("$EnginePath\VisualStudio\x64\Release\Aleph One.exe",$OutputPath,$true)
    Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256
} finally {
    foreach ($key in $prior.Keys) { [Environment]::SetEnvironmentVariable($key,$prior[$key],'Process') }
}
