# AI workshop setup for Windows

Installs the workshop prerequisites on 64-bit Windows using WinGet, and installs the Python packages in a local virtual environment. It does not create an OpenAI account, buy credits, or create an API key.

## Requirements

- Windows with [WinGet / App Installer](https://learn.microsoft.com/windows/package-manager/winget/), internet access, and sufficient disk space for Python packages and Docker.
- Permission to install software. WinGet or installers may request administrator approval.
- [Docker Desktop system requirements](https://docs.docker.com/desktop/setup/install/windows-install/) (including virtualization and, where required, WSL 2). Docker's license terms may require a paid subscription for some organizations.

## Install

Download and extract this repository, or clone it, then open PowerShell in its folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
```

The script asks for confirmation before installing software. It accepts WinGet's package and source agreements and installs:

- Python 3.12 through WinGet, alongside other Python installations if necessary. A `.venv` is created in this folder.
- Node.js LTS if Node.js 22.19 or newer is not already on PATH.
- The SQLite command-line tool if `sqlite3.exe` is not on PATH.
- [DB Browser for SQLite](https://sqlitebrowser.org/) for a graphical interface, if not already installed.
- Docker Desktop if it is not installed in its standard location.
- All packages in `requirements.txt` inside `.venv`.

The Python packages are not pinned, so their versions can change. Installations can take considerable time and disk space. Rerun the script after resolving any reported errors; it does not remove existing environments or software. A new terminal or Windows restart may be needed after installing system tools. If an existing `.venv` uses another Python version, move or remove it yourself before rerunning.

If WinGet cannot install DB Browser for SQLite, setup pauses so you can install it manually and confirm. Setup checks the installation through WinGet before continuing.

Start Docker Desktop and finish its initial prompts. You may need to enable virtualization, install WSL 2, or restart Windows. Docker must be running for the sandbox labs.

Open DB Browser for SQLite from the Start menu to create or open SQLite database files.

## OpenAI account

Create an [OpenAI platform account](https://platform.openai.com/signup), set up billing or credits as required, and create an [API key](https://platform.openai.com/api-keys). API use can incur charges.

In the PowerShell session where you will run the labs, enter:

```powershell
$key = Read-Host 'OpenAI API key' -AsSecureString
$env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new('', $key).Password
Remove-Variable key
```

This sets the key only for the current process and its children. Do not paste keys into source files, commits, or chat. For longer-term storage use a suitable secrets manager.

## Verify and use

Setup runs verification automatically after installation. It will report failures if Docker is not running or the API key is not set in the PowerShell session that launched setup. After restarting your terminal if necessary, starting Docker Desktop, and setting the key, rerun verification:

```powershell
powershell -ExecutionPolicy Bypass -File .\verify.ps1
.\.venv\Scripts\Activate.ps1
```

The verifier checks Python package metadata and dependency consistency, Node's version, the SQLite CLI, DB Browser for SQLite via WinGet, Docker engine connectivity, and whether the key is present. It does not validate the key, billing, model downloads, or run the labs. If activation is blocked, use `.\.venv\Scripts\python.exe` directly, or run `Set-ExecutionPolicy -Scope Process Bypass` before activation.
