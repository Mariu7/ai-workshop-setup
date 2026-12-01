[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

function Refresh-ProcessPath {
    $paths = @(
        $env:PATH
        [Environment]::GetEnvironmentVariable('Path', 'Machine')
        [Environment]::GetEnvironmentVariable('Path', 'User')
        (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
    )
    $env:PATH = ($paths | Where-Object { $_ }) -join ';'
}

function Install-WingetPackage([string]$Id) {
    Write-Host "`nInstalling $Id with WinGet..."
    & winget install --id $Id --exact --source winget --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        throw "WinGet failed for $Id (exit code $LASTEXITCODE). Resolve the error and rerun setup."
    }
    Refresh-ProcessPath
}

function Has-Python312 {
    if (-not (Get-Command py.exe -ErrorAction SilentlyContinue)) { return $false }
    $versions = & py.exe -0p 2>&1
    return ($LASTEXITCODE -eq 0 -and (($versions -join "`n") -match '(?m)^\s*-V:3\.12(?:\s|-)'))
}

function Has-Node {
    if (-not (Get-Command node.exe -ErrorAction SilentlyContinue)) { return $false }
    $version = & node.exe --version
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^v(\d+)\.(\d+)\.(\d+)') { return $false }
    return ([version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3]) -ge [version]'22.19.0')
}

try {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        throw 'WinGet is required. Install or update App Installer from Microsoft Store and rerun setup.'
    }
    Write-Host 'This installs Python 3.12, Node.js LTS, SQLite, DB Browser for SQLite and Docker Desktop when needed.'
    Write-Host 'WinGet package and source agreements will be accepted. Installers may request administrator approval.'
    Write-Host 'Python packages will be installed into .venv in this folder.'
    $answer = Read-Host 'Continue? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host 'Setup cancelled.'
        exit 1
    }

    Refresh-ProcessPath
    if (-not (Has-Python312)) {
        Install-WingetPackage 'Python.Python.3.12'
    }
    if (-not (Has-Python312)) {
        throw 'Python 3.12 is not available through the py launcher. Restart Windows or open a new PowerShell and rerun setup.'
    }
    if (-not (Has-Node)) {
        Install-WingetPackage 'OpenJS.NodeJS.LTS'
        if (-not (Has-Node)) {
            throw 'Node.js 22.19 or newer is not on PATH. Open a new PowerShell, check for conflicting older Node installations, and rerun setup.'
        }
    }
    if (-not (Get-Command sqlite3.exe -ErrorAction SilentlyContinue)) {
        Install-WingetPackage 'SQLite.SQLite'
        if (-not (Get-Command sqlite3.exe -ErrorAction SilentlyContinue)) {
            throw 'sqlite3.exe is not on PATH. Open a new PowerShell or add the WinGet links directory to PATH, then rerun setup.'
        }
    }
    $browserId = 'DBBrowserForSQLite.DBBrowserForSQLite'
    $browserList = & winget list --id $browserId --exact --accept-source-agreements --disable-interactivity
    $browserListExitCode = $LASTEXITCODE
    if ($browserListExitCode -eq -1978335212) {
        try {
            Install-WingetPackage $browserId
        } catch {
            Write-Warning "Automatic installation of DB Browser for SQLite failed: $_"
            Write-Host 'Install DB Browser for SQLite manually from https://sqlitebrowser.org/dl/ and finish its installer.'
            $answer = Read-Host 'Has the installation finished? [y/N]'
            if ($answer -notmatch '^(y|yes)$') {
                throw 'DB Browser for SQLite installation was not confirmed. Complete it and rerun setup.'
            }
            $browserList = & winget list --id $browserId --exact --accept-source-agreements --disable-interactivity
            $browserListExitCode = $LASTEXITCODE
            if ($browserListExitCode -eq -1978335212) {
                throw 'WinGet did not detect DB Browser for SQLite after manual installation. Check the installation and rerun setup.'
            } elseif ($browserListExitCode -ne 0) {
                throw "WinGet could not check the manual installation (exit code $browserListExitCode): $($browserList -join ' ')"
            }
        }
    } elseif ($browserListExitCode -ne 0) {
        throw "WinGet could not check whether DB Browser for SQLite is installed (exit code $browserListExitCode): $($browserList -join ' ')"
    }
    if (-not (Test-Path (Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'))) {
        Install-WingetPackage 'Docker.DockerDesktop'
    }

    $venvPython = Join-Path $root '.venv\Scripts\python.exe'
    if (Test-Path (Join-Path $root '.venv')) {
        if (-not (Test-Path $venvPython)) {
            throw 'The existing .venv is not a usable Windows virtual environment. Move or remove it manually and rerun setup.'
        }
        & $venvPython -c 'import sys; sys.exit(0 if sys.version_info[:2] == (3, 12) else 1)'
        if ($LASTEXITCODE -ne 0) {
            throw 'The existing .venv does not use Python 3.12. Move or remove it manually and rerun setup.'
        }
    } else {
        & py.exe -3.12 -m venv (Join-Path $root '.venv')
        if ($LASTEXITCODE -ne 0) { throw 'Creating the virtual environment failed.' }
    }
    & $venvPython -m pip install -r (Join-Path $root 'requirements.txt')
    if ($LASTEXITCODE -ne 0) { throw 'Python package installation failed. Review the pip output and rerun setup.' }
    & $venvPython -m pip check
    if ($LASTEXITCODE -ne 0) { throw 'Installed Python dependencies are inconsistent. Review the pip output.' }

    Write-Host "`nInstallation finished. Running verification..."
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'verify.ps1')
    if ($LASTEXITCODE -ne 0) {
        throw 'Installation finished, but verification failed. Resolve the reported checks, then rerun verify.ps1.'
    }
} catch {
    Write-Error $_
    exit 1
}
