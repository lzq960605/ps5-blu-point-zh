# PS5Upload / Prospero Sender standby guard v2:
# - PS5 in rest/off (9120/9021 all closed ~6s): stop PS5Upload clients so they don't probe the sleeping console
# - PS5 back online + jailbroken (9120/9021 open): auto-relaunch PS5Upload desktop if guard was the one that closed it
# - If user closed PS5Upload manually, guard does not relaunch it.
$ErrorActionPreference = 'SilentlyContinue'
$targets = @('10.77.0.2','192.168.10.134','192.168.10.250')
$ports   = @(9120, 9021)
$procNames = @('ps5upload-desktop','ps5upload-engine','Prospero Sender Ultra','prospero-sender-ultra','prospero-sender')
$exe = Join-Path $env:LOCALAPPDATA 'PS5Upload\ps5upload-desktop.exe'
$log = Join-Path $env:LOCALAPPDATA 'ps5upload-standby-guard.log'
function Test-TcpPort([string]$ip, [int]$port) {
    $c = New-Object System.Net.Sockets.TcpClient
    $ok = $false
    try {
        $ar = $c.BeginConnect($ip, $port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne(250)) {
            $c.EndConnect($ar)
            $ok = $c.Connected
        }
    } catch { $ok = $false }
    try { $c.Close() } catch {}
    return $ok
}
function Log([string]$msg) { Add-Content -Path $log -Value ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $msg) }
$dead = 0
$stoppedByGuard = $false
while ($true) {
    $alive = $false
    foreach ($ip in $targets) {
        foreach ($p in $ports) {
            if (Test-TcpPort $ip $p) { $alive = $true; break }
        }
        if ($alive) { break }
    }
    if ($alive) {
        $dead = 0
        if ($stoppedByGuard) {
            $running = Get-Process -Name 'ps5upload-desktop' -ErrorAction SilentlyContinue
            if (-not $running -and (Test-Path $exe)) {
                Start-Process -FilePath $exe
                Log "PS5 online/jailbroken -> relaunched PS5Upload ($exe)"
                $stoppedByGuard = $false
            } elseif ($running) {
                $stoppedByGuard = $false
            }
        }
    }
    else {
        $dead++
        if ($dead -ge 4) {
            foreach ($n in $procNames) {
                $ps = Get-Process -Name $n -ErrorAction SilentlyContinue
                if ($ps) {
                    $ps | Stop-Process -Force -ErrorAction SilentlyContinue
                    $stoppedByGuard = $true
                    Log "PS5 ports closed ($dead checks) -> stopped $n"
                }
            }
        }
    }
    Start-Sleep -Milliseconds 1500
}