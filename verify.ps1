[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'
$failed = $false

function Fail([string]$Message) {
    Write-Host "[FAIL] $Message" -ForegroundColor Red
    $script:failed = $true
}

$python = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
if (Test-Path $python) {
    'import sys; print("Python", sys.version.split()[0]); sys.exit(0 if sys.version_info >= (3, 11) else 1)' | & $python -
    if ($LASTEXITCODE -ne 0) { Fail 'Python must be version 3.11 or newer.' }
    & $python -m pip check
    if ($LASTEXITCODE -ne 0) { Fail 'Python dependencies are inconsistent.' }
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

if (Get-Command node.exe -ErrorAction SilentlyContinue) {
    $node = & node.exe --version
    if ($LASTEXITCODE -eq 0 -and $node -match '^v(\d+)\.(\d+)\.(\d+)' -and
        [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3]) -ge [version]'22.19.0') {
        Write-Host "Node.js $node"
    } else { Fail 'Node.js 22.19 or newer is required.' }
} else { Fail 'Node.js not found on PATH.' }

if (Get-Command sqlite3.exe -ErrorAction SilentlyContinue) {
    & sqlite3.exe --version
    if ($LASTEXITCODE -ne 0) { Fail 'SQLite command failed.' }
} else { Fail 'sqlite3.exe not found on PATH.' }

if (Get-Command docker.exe -ErrorAction SilentlyContinue) {
    & docker.exe version --format '{{.Server.Version}}'
    if ($LASTEXITCODE -ne 0) { Fail 'Docker engine is not available. Start Docker Desktop and complete its setup.' }
} else { Fail 'Docker CLI not found on PATH.' }

if ([string]::IsNullOrWhiteSpace($env:OPENAI_API_KEY)) {
    Fail 'OPENAI_API_KEY is not set in this PowerShell session.'
} else {
    Write-Host 'OPENAI_API_KEY is set (not checked against the API).'
}

if ($failed) { exit 1 }
Write-Host 'All local checks passed.'
