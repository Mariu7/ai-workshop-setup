[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'
$failed = $false

function Fail([string]$Message) {
    Write-Host "[FAIL] $Message" -ForegroundColor Red
    $script:failed = $true
}

$python = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
Write-Host "`nChecking Python virtual environment and version..."
if (Test-Path $python) {
    'import sys; print("Python", sys.version.split()[0]); sys.exit(0 if sys.version_info >= (3, 11) else 1)' | & $python -
    if ($LASTEXITCODE -ne 0) { Fail 'Python must be version 3.11 or newer.' }
    Write-Host "`nChecking Python dependency consistency..."
    & $python -m pip check
    if ($LASTEXITCODE -ne 0) { Fail 'Python dependencies are inconsistent.' }
    Write-Host "`nChecking required Python packages..."
    $checkPackages = @'
from importlib.metadata import PackageNotFoundError, distribution
from pathlib import Path
import sys

missing = []
for name in Path(sys.argv[1]).read_text(encoding="utf-8").splitlines():
    name = name.strip()
    if not name or name.startswith("#"):
        continue
    try:
        distribution(name)
    except PackageNotFoundError:
        missing.append(name)
print("Missing packages: " + ", ".join(missing) if missing else "All required Python distributions are installed.")
sys.exit(bool(missing))
'@
    $checkPackages | & $python - (Join-Path $PSScriptRoot 'requirements.txt')
    if ($LASTEXITCODE -ne 0) { Fail 'One or more required Python packages are missing.' }
} else {
    Fail 'Virtual environment not found. Run setup.ps1 first.'
}

Write-Host "`nChecking Node.js..."
if (Get-Command node.exe -ErrorAction SilentlyContinue) {
    $node = & node.exe --version
    if ($LASTEXITCODE -eq 0 -and $node -match '^v(\d+)\.(\d+)\.(\d+)' -and
        [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3]) -ge [version]'22.19.0') {
        Write-Host "Node.js $node"
    } else { Fail 'Node.js 22.19 or newer is required.' }
} else { Fail 'Node.js not found on PATH.' }

Write-Host "`nChecking SQLite command-line tool..."
if (Get-Command sqlite3.exe -ErrorAction SilentlyContinue) {
    & sqlite3.exe --version
    if ($LASTEXITCODE -ne 0) { Fail 'SQLite command failed.' }
} else { Fail 'sqlite3.exe not found on PATH.' }

Write-Host "`nChecking DB Browser for SQLite..."
if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
    $browserId = 'DBBrowserForSQLite.DBBrowserForSQLite'
    $browserList = & winget.exe list --id $browserId --exact --accept-source-agreements --disable-interactivity
    $browserListExitCode = $LASTEXITCODE
    if ($browserListExitCode -eq 0) {
        Write-Host 'DB Browser for SQLite is installed.'
    } elseif ($browserListExitCode -eq -1978335212) {
        Fail 'DB Browser for SQLite is not installed. Run setup.ps1 to install it.'
    } else {
        Fail "WinGet could not check DB Browser for SQLite (exit code $browserListExitCode): $($browserList -join ' ')"
    }
} else { Fail 'WinGet not found; cannot check whether DB Browser for SQLite is installed.' }

Write-Host "`nChecking Docker engine..."
if (Get-Command docker.exe -ErrorAction SilentlyContinue) {
    & docker.exe version --format '{{.Server.Version}}'
    if ($LASTEXITCODE -ne 0) { Fail 'Docker engine is not available. Start Docker Desktop and complete its setup.' }
} else { Fail 'Docker CLI not found on PATH.' }

Write-Host "`nChecking OpenAI API key..."
if ([string]::IsNullOrWhiteSpace($env:OPENAI_API_KEY)) {
    Fail 'OPENAI_API_KEY is not set in this PowerShell session.'
} else {
    Write-Host 'OPENAI_API_KEY is set (not checked against the API).'
}

if ($failed) { exit 1 }
Write-Host "`nAll local checks passed."
