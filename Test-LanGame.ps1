$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSCommandPath

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('lan_game_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
Copy-Item (Join-Path $Root 'Start-LanGame.ps1') $tmp
Copy-Item (Join-Path $Root 'server') $tmp -Recurse
Copy-Item (Join-Path $Root 'public') $tmp -Recurse

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
$listener.Stop()

$base = "http://127.0.0.1:$port"
$proc = Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $tmp 'Start-LanGame.ps1'), '-Port', $port, '-NoBrowser' -PassThru -WindowStyle Hidden

$script:Pass = 0
$script:Fail = 0
function Test-Item {
    param([string]$Name, [scriptblock]$Block)
    try {
        & $Block
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor Red
        $script:Fail++
    }
}

function Post-Json {
    param([string]$Path, [string]$Body)
    Invoke-RestMethod "$base$Path" -Method Post -Body $Body -ContentType 'application/json'
}

try {
    Write-Host ''
    Write-Host '  LAN Game - Self Test' -ForegroundColor Cyan
    Write-Host '  --------------------' -ForegroundColor Cyan
    Write-Host ''

    $ready = $false
    for ($i = 0; $i -lt 40; $i++) {
        try { Invoke-WebRequest "$base/api/info" -UseBasicParsing -TimeoutSec 2 | Out-Null; $ready = $true; break } catch { Start-Sleep -Milliseconds 250 }
    }
    if (-not $ready) { throw "Server tidak merespons di port $port." }

    $roomId = $null
    Test-Item 'POST /api/room membuat room baru' {
        $res = Post-Json '/api/room' '{}'
        if (-not $res.ok) { throw 'ok bukan true' }
        $script:roomId = [string]$res.room.id
        if ($script:roomId.Length -ne 5) { throw "id tidak wajar: $($script:roomId)" }
        if ($res.room.turn -ne 'X') { throw "giliran awal: $($res.room.turn)" }
    }

    Test-Item 'GET /api/room mengembalikan room' {
        $res = Invoke-RestMethod "$base/api/room?id=$roomId"
        if (-not $res.ok) { throw 'ok bukan true' }
        if ($res.room.id -ne $roomId) { throw "id: $($res.room.id)" }
    }

    Test-Item 'room tidak dikenal dijawab 404' {
        try {
            Invoke-WebRequest "$base/api/room?id=ZZZZZ" -UseBasicParsing | Out-Null
            throw 'seharusnya 404'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 404)) { throw }
        }
    }

    Test-Item 'join X dan O, join ulang ditolak (409)' {
        Post-Json '/api/join' ('{"id":"' + $roomId + '","side":"X"}') | Out-Null
        Post-Json '/api/join' ('{"id":"' + $roomId + '","side":"O"}') | Out-Null
        try {
            Invoke-WebRequest "$base/api/join" -Method Post -Body ('{"id":"' + $roomId + '","side":"X"}') -ContentType 'application/json' -UseBasicParsing | Out-Null
            throw 'join ulang diterima'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 409)) { throw }
        }
    }

    Test-Item 'giliran salah ditolak (400)' {
        try {
            Invoke-WebRequest "$base/api/move" -Method Post -Body ('{"id":"' + $roomId + '","side":"O","cell":4}') -ContentType 'application/json' -UseBasicParsing | Out-Null
            throw 'gerakan di luar giliran diterima'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 400)) { throw }
        }
    }

    Test-Item 'X menang dengan tiga baris' {
        $moves = @(
            @{ side = 'X'; cell = 0 }, @{ side = 'O'; cell = 3 },
            @{ side = 'X'; cell = 1 }, @{ side = 'O'; cell = 4 },
            @{ side = 'X'; cell = 2 }
        )
        foreach ($m in $moves) {
            $res = Post-Json '/api/move' ('{"id":"' + $roomId + '","side":"' + $m.side + '","cell":' + $m.cell + '}')
        }
        if ($res.room.winner -ne 'X') { throw "winner: $($res.room.winner)" }
        if (@($res.room.line).Count -ne 3) { throw "line: $(@($res.room.line) -join ',')" }
    }

    Test-Item 'gerakan setelah selesai ditolak (400)' {
        try {
            Invoke-WebRequest "$base/api/move" -Method Post -Body ('{"id":"' + $roomId + '","side":"O","cell":5}') -ContentType 'application/json' -UseBasicParsing | Out-Null
            throw 'gerakan setelah menang diterima'
        } catch {
            $resp = $_.Exception.Response
            if (-not ($resp -and [int]$resp.StatusCode -eq 400)) { throw }
        }
    }

    Test-Item 'reset mengosongkan papan' {
        $res = Post-Json '/api/reset' ('{"id":"' + $roomId + '"}')
        if (-not $res.ok) { throw 'ok bukan true' }
        if ((@($res.room.board) | Where-Object { $_ }).Count -ne 0) { throw 'papan masih terisi' }
        if ($res.room.turn -ne 'X') { throw "giliran: $($res.room.turn)" }
    }

    Test-Item 'halaman utama tersedia' {
        $html = (Invoke-WebRequest "$base/" -UseBasicParsing).Content
        if ($html -notmatch 'Tic') { throw 'index.html tidak berisi Tic' }
    }
} finally {
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    Write-Host "  Hasil: $($script:Pass) lulus, $($script:Fail) gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
    Write-Host ''
}

if ($script:Fail -gt 0) { exit 1 }
