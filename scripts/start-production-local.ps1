[CmdletBinding()]
param(
    [ValidateRange(1, 65535)][int]$Port = 8011,
    [switch]$Initialize
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$python = Join-Path $projectRoot '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    $workspaceRoot = Split-Path -Parent $projectRoot
    $python = Join-Path $workspaceRoot 'efetov\.venv\Scripts\python.exe'
}
if (-not (Test-Path -LiteralPath $python)) {
    throw 'Create the Python virtual environment and install backend/requirements.txt first.'
}
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'dist\index.html'))) {
    throw 'Build the UI with npm.cmd ci and npm.cmd run build before starting.'
}

$env:EFETOV_ENV = 'production'
$env:EFETOV_DATA_DIR = Join-Path $projectRoot '.cache\production-local'
$env:EFETOV_DB_PATH = Join-Path $env:EFETOV_DATA_DIR 'efetov.db'

$secretFile = Join-Path $env:EFETOV_DATA_DIR '.jwt-secret'
if (-not (Test-Path -LiteralPath $secretFile)) {
    $secret = & $python -c 'import secrets; print(secrets.token_urlsafe(32))'
    if ($LASTEXITCODE -ne 0) { throw 'Failed to generate the local signing key.' }
    New-Item -ItemType Directory -Force -Path $env:EFETOV_DATA_DIR | Out-Null
    Set-Content -LiteralPath $secretFile -Value $secret -Encoding ascii
}
$env:EFETOV_JWT_SECRET = (Get-Content -LiteralPath $secretFile -Raw).Trim()

if ($Initialize -or -not (Test-Path -LiteralPath $env:EFETOV_DB_PATH)) {
    $env:EFETOV_LEADER_LOGIN = Read-Host 'Leader login'
    $env:EFETOV_LEADER_NAME = Read-Host 'Leader name'
    $password = Read-Host 'Leader password' -AsSecureString
    $env:EFETOV_LEADER_PASSWORD = [System.Net.NetworkCredential]::new('', $password).Password
}

Push-Location -LiteralPath $projectRoot
try {
    Write-Host "Production preview: http://127.0.0.1:$Port"
    & $python -m uvicorn app.main:app --host 127.0.0.1 --port $Port --app-dir backend
    if ($LASTEXITCODE -ne 0) { throw "Uvicorn exited with status $LASTEXITCODE." }
} finally {
    Pop-Location
}
