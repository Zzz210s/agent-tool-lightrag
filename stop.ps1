$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$Logs = Join-Path $Root 'logs'

$targets = Get-CimInstance Win32_Process | Where-Object {
    $cl = $_.CommandLine
    if (-not $cl) { return $false }
    $isLlama = ($_.Name -eq 'llama-server.exe') -and ($cl -like "*$Root\llama.cpp\llama-server.exe*")
    $isLightrag = ($_.Name -match '^python(w)?\.exe$') -and ($cl -like "*$Root\run_lightrag.py*")
    return ($isLlama -or $isLightrag)
}

if ($targets.Count -eq 0) {
    Write-Host 'No running LightRAG or embedding processes found.'
} else {
    foreach ($proc in $targets) {
        try {
            Stop-Process -Id $proc.ProcessId -Force -ErrorAction Stop
            Write-Host ("Stopped {0} (PID {1})" -f $proc.Name, $proc.ProcessId)
        } catch {
            Write-Host ("Already exited {0} (PID {1})" -f $proc.Name, $proc.ProcessId)
        }
    }
}

$deadline = (Get-Date).AddSeconds(5)
do {
    $left = Get-CimInstance Win32_Process | Where-Object {
        $cl = $_.CommandLine
        if (-not $cl) { return $false }
        (($_.Name -eq 'llama-server.exe') -and ($cl -like "*$Root\llama.cpp\llama-server.exe*")) -or
        (($_.Name -match '^python(w)?\.exe$') -and ($cl -like "*$Root\run_lightrag.py*"))
    }
    if (-not $left) { break }
    Start-Sleep -Milliseconds 300
} while ((Get-Date) -lt $deadline)

if (Test-Path -LiteralPath $Logs) {
    Get-ChildItem -LiteralPath $Logs -Filter '*.pid' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
}
Write-Host 'LightRAG and embedding server are stopped.'
