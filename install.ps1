# Install or update the native Windows x64 CLI for the current user.
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\Blood Browser'),
    [string]$FromDirectory,
    [switch]$AddToPath
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Use x64 PowerShell on Windows with an x86-64-v3 CPU (AVX2).'
}
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
if ($AddToPath -and $InstallDir.Contains(';')) { throw 'PATH entries cannot contain semicolons.' }
$asset = 'blood-browser-windows-x64.exe'
$target = Join-Path $InstallDir 'blood-browser.exe'
$repo = 'rohan-patra/blood-browser'
$base = "https://github.com/$repo/releases/latest/download"
# GitHub sends releases/latest to the newest tag, or to the empty list when there is none.
function Test-Unreleased {
    try {
        $request = [Net.WebRequest]::Create("https://github.com/$repo/releases/latest")
        $request.AllowAutoRedirect = $false
        $response = $request.GetResponse()
        $location = $response.Headers['Location']
        $response.Close()
        return $location -and $location -notmatch '/releases/tag/'
    } catch { return $false }
}
$stage = Join-Path $InstallDir ([guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($stage) | Out-Null
try {
    foreach ($file in @('SHA256SUMS', $asset, 'NOTICES.txt')) {
        $path = Join-Path $stage $file
        if ($FromDirectory) {
            Copy-Item -LiteralPath (Join-Path $FromDirectory $file) -Destination $path
        } else {
            try {
                Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $path
            } catch {
                if ($file -eq 'SHA256SUMS' -and (Test-Unreleased)) {
                    throw "$repo has no releases yet, so there is no finished program to download. Nothing was installed. Build it from source in a Linux checkout (git clone --recurse-submodules https://github.com/$repo): ./install.sh build for Linux or WSL, or the Windows steps under 'Build and test' in docs/WINDOWS.md."
                }
                throw
            }
        }
    }
    $sums = Get-Content -LiteralPath (Join-Path $stage 'SHA256SUMS')
    foreach ($file in @($asset, 'NOTICES.txt')) {
        $hash = (Get-FileHash -LiteralPath (Join-Path $stage $file) -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($sums -notcontains "$hash  $file") { throw "SHA-256 mismatch for $file" }
    }
    $exe = Join-Path $stage $asset
    $version = & $exe version
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^blood-browser \d+\.\d+\.\d+$') {
        throw 'The new browser could not start. Check that the processor supports x86-64-v3.'
    }
    [IO.File]::Copy((Join-Path $stage 'NOTICES.txt'), (Join-Path $InstallDir 'NOTICES.txt'), $true)
    if ([IO.File]::Exists($target)) {
        [IO.File]::Replace($exe, $target, (Join-Path $stage 'previous.exe'))
    } else {
        [IO.File]::Move($exe, $target)
    }
} finally {
    Remove-Item -Recurse -Force -LiteralPath $stage
}
if ($AddToPath) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($userPath -split ';') -notcontains $InstallDir) {
        $entries = @($userPath, $InstallDir) | Where-Object { $_ }
        [Environment]::SetEnvironmentVariable('Path', ($entries -join ';'), 'User')
    }
    if (($env:Path -split ';') -notcontains $InstallDir) { $env:Path += ";$InstallDir" }
}
Write-Output "Installed $version at $target"
