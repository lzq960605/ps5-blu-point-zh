# PS5Upload / Prospero Sender standby guard: stop clients probing PS5 while PS5 is in rest/powered off
$ErrorActionPreference = 'SilentlyContinue'
$targets = @('10.77.0.2','192.168.10.134','192.168.10.250')
$ports   = @(9120, 9021)
$procNames = @('ps5upload-desktop','ps5upload-engine','Prospero Sender Ultra','prospero-sender-ultra','prospero-sender')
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
$dead = 0
while ($true) {
    $alive = $false
    foreach ($ip in $targets) {
        foreach ($p in $ports) {
            if (Test-TcpPort $ip $p) { $alive = $true; break }
        }
        if ($alive) { break }
    }
    if ($alive) { $dead = 0 }
    else {
        $dead++
        if ($dead -ge 4) {
            foreach ($n in $procNames) {
                $ps = Get-Process -Name $n -ErrorAction SilentlyContinue
                if ($ps) {
                    $ps | Stop-Process -Force -ErrorAction SilentlyContinue
                    Add-Content -Path $log -Value ("{0} PS5 ports closed ({1} checks) -> stopped {2}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $dead, $n)
                }
            }
        }
    }
    Start-Sleep -Milliseconds 1500
}