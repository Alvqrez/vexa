# Enciende o apaga Vexa Intelligence. Se usa con doble clic en
# "Vexa Intelligence.bat": si está apagado lo inicia, si está encendido lo apaga.
param(
    [int]$Port = 8000,
    [switch]$SinTailscale   # Solo para pruebas: no revisa ni publica nada.
)

$ErrorActionPreference = 'Stop'
$raiz    = Split-Path -Parent $PSScriptRoot
$python  = Join-Path $raiz '.venv\Scripts\python.exe'
$var     = Join-Path $raiz 'var'
$token   = Join-Path $var 'token.txt'
$log     = Join-Path $var 'servicio.log'
$salida  = Join-Path $var 'servicio.out.log'

function Escribir-Ok($t)    { Write-Host "  $t" -ForegroundColor Green }
function Escribir-Aviso($t) { Write-Host "  $t" -ForegroundColor Yellow }
function Escribir-Error($t) { Write-Host "  $t" -ForegroundColor Red }

function Get-Dueno {
    $c = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($c) { Get-CimInstance Win32_Process -Filter "ProcessId=$($c.OwningProcess)" }
}

function Test-EsVexa($p) { $p -and $p.CommandLine -like '*vexa_intel.api*' }

function Test-Salud {
    try {
        $r = Invoke-RestMethod "http://127.0.0.1:$Port/v1/health" -TimeoutSec 3
        return $r.status -eq 'ok'
    } catch { return $false }
}

function Stop-Servicio($p) {
    # En Windows, el Python del entorno virtual lanza otro proceso: cierra ambos.
    $padre = Get-CimInstance Win32_Process -Filter "ProcessId=$($p.ParentProcessId)"
    Stop-Process -Id $p.ProcessId -Force
    if (Test-EsVexa $padre) {
        Stop-Process -Id $padre.ProcessId -Force -ErrorAction SilentlyContinue
    }
    for ($i = 0; $i -lt 20 -and (Get-Dueno); $i++) { Start-Sleep -Milliseconds 250 }
    return -not (Get-Dueno)
}

function Show-Tailscale {
    $ts = (Get-Command tailscale -ErrorAction SilentlyContinue).Source
    if (-not $ts) { $ts = Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe' }
    if (-not (Test-Path $ts)) {
        Escribir-Aviso 'No encontré Tailscale. El teléfono no podrá conectarse.'
        return
    }
    $estado = $null
    try { $estado = (& $ts status --json) -join "`n" | ConvertFrom-Json } catch {}
    if (-not $estado -or $estado.BackendState -ne 'Running') {
        Escribir-Aviso 'Tailscale está desconectado. Ábrelo desde la barra de tareas,'
        Escribir-Aviso 'conéctalo, y luego apaga y enciende este servicio otra vez.'
        return
    }
    if (((& $ts serve status) -join "`n") -notlike "*127.0.0.1:$Port*") {
        Write-Host '  Publicando la dirección en tu red de Tailscale...'
        & $ts serve --bg $Port | Out-Host
        if ($LASTEXITCODE -ne 0) {
            Escribir-Aviso 'Tailscale no pudo publicar la dirección (ver arriba).'
            return
        }
    }
    Write-Host "  Dirección para la app: https://$($estado.Self.DNSName.TrimEnd('.'))"
}

Write-Host ''
Write-Host '  Vexa Intelligence' -ForegroundColor Cyan
Write-Host ''

$actual = Get-Dueno
if ($actual) {
    if (-not (Test-EsVexa $actual)) {
        Escribir-Error "Otro programa usa el puerto ${Port}: $($actual.Name). No lo toqué."
        exit 1
    }
    if (Stop-Servicio $actual) { Escribir-Ok 'APAGADO'; exit 0 }
    Escribir-Error 'No se pudo apagar el servicio.'
    exit 1
}

if (-not (Test-Path $python)) {
    Escribir-Error 'Falta el entorno de Python (.venv). Mira el paso 2 de la guía:'
    Escribir-Error 'docs\intelligence\GUIA_APK_RELEASE.md'
    exit 1
}
$secreto = if (Test-Path $token) { ([string](Get-Content $token -Raw)).Trim() } else { '' }
if (-not $secreto) {
    Escribir-Error 'Falta el token (var\token.txt). Mira el paso 3 de la guía:'
    Escribir-Error 'docs\intelligence\GUIA_APK_RELEASE.md'
    exit 1
}

Write-Host '  Iniciando...'
$env:VEXA_INTEL_TOKEN = $secreto
$proceso = Start-Process $python -WorkingDirectory $raiz -WindowStyle Hidden -PassThru `
    -ArgumentList '-m', 'uvicorn', 'vexa_intel.api:app', '--port', $Port `
    -RedirectStandardError $log -RedirectStandardOutput $salida

$listo = $false
for ($i = 0; $i -lt 120 -and -not $proceso.HasExited; $i++) {
    if (Test-Salud) { $listo = $true; break }
    Start-Sleep -Milliseconds 500
}
if (-not $listo) {
    $p = Get-Dueno
    if (Test-EsVexa $p) { [void](Stop-Servicio $p) }
    elseif (-not $proceso.HasExited) { Stop-Process -Id $proceso.Id -Force }
    Escribir-Error 'No pudo iniciar. Últimas líneas del registro:'
    Get-Content $log -Tail 8 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "    $_" }
    exit 1
}

Escribir-Ok 'ENCENDIDO'
if (-not $SinTailscale) { Show-Tailscale }
Write-Host ''
Write-Host '  Ya puedes cerrar esta ventana: el servicio sigue corriendo.'
Write-Host '  Para apagarlo, haz doble clic en el mismo archivo.'
exit 0
