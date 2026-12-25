param(
    [switch]$OpenWebUI
)

$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$Logs = Join-Path $Root 'logs'
New-Item -ItemType Directory -Force -Path $Logs | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $Root 'data\rag_storage') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $Root 'data\inputs') | Out-Null

function Test-Health([string]$Url) {
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Uri $Url -TimeoutSec 2
        return ($response.StatusCode -eq 200)
    } catch {
        return $false
    }
}

function Test-PortListening([int]$Port) {
    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

function Wait-Health([string]$Url, [int]$TimeoutSec) {
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (Test-Health $Url) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

$embedHealth = 'http://127.0.0.1:8080/health'
if (-not (Test-Health $embedHealth)) {
    if (Test-PortListening 8080) {
        throw 'Port 8080 is already in use by another process. Cannot start the embedding server.'
    }
    $llamaExe = Join-Path $Root 'llama.cpp\llama-server.exe'
    $model = Join-Path $Root 'models\Qwen3-Embedding-0.6B-Q8_0.gguf'
    $llamaArgs = @(
        '-m', $model,
        '--embedding', '--pooling', 'last',
        '-ngl', '99', '-c', '8192', '-ub', '2048',
        '--host', '127.0.0.1', '--port', '8080'
    )
    $embedProcess = Start-Process -FilePath $llamaExe -ArgumentList $llamaArgs `
        -WorkingDirectory $Root `
        -RedirectStandardOutput (Join-Path $Logs 'llama-server.log') `
        -RedirectStandardError (Join-Path $Logs 'llama-server.err.log') `
        -WindowStyle Hidden -PassThru
    $embedProcess.Id | Set-Content -LiteralPath (Join-Path $Logs 'llama-server.pid') -Encoding ascii
    if (-not (Wait-Health $embedHealth 120)) {
        throw 'Embedding server did not become healthy. See logs\llama-server.err.log.'
    }
    Write-Host 'Embedding server started: http://127.0.0.1:8080'
} else {
    Write-Host 'Embedding server already running.'
}

$lightragHealth = 'http://127.0.0.1:9621/health'
if (-not (Test-Health $lightragHealth)) {
    if (Test-PortListening 9621) {
        throw 'Port 9621 is already in use by another process. Cannot start LightRAG.'
    }
    $pythonExe = Join-Path $Root '.venv\Scripts\python.exe'
    $entry = Join-Path $Root 'run_lightrag.py'
    $lightragProcess = Start-Process -FilePath $pythonExe -ArgumentList @($entry) `
        -WorkingDirectory $Root `
        -RedirectStandardOutput (Join-Path $Logs 'lightrag-server.log') `
        -RedirectStandardError (Join-Path $Logs 'lightrag-server.err.log') `
        -WindowStyle Hidden -PassThru
    $lightragProcess.Id | Set-Content -LiteralPath (Join-Path $Logs 'lightrag-server.pid') -Encoding ascii
    if (-not (Wait-Health $lightragHealth 120)) {
        throw 'LightRAG server did not become healthy. See logs\lightrag-server.err.log.'
    }
    Write-Host 'LightRAG started: http://127.0.0.1:9621'
} else {
    Write-Host 'LightRAG already running.'
}

Write-Host 'WebUI / API: http://127.0.0.1:9621'
if ($OpenWebUI) {
    Start-Process 'http://127.0.0.1:9621'
}
