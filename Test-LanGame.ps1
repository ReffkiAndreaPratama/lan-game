# Tes mandiri LAN Game
# Pakai: powershell -ExecutionPolicy Bypass -File .\Test-LanGame.ps1
# Menjalankan server di port bebas, memainkan satu game lewat API, lalu mematikan server.

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Pass = 0
$script:Fail = 0
$script:ServerFiles = @()
$script:RoomId = ''

function Get-FreePort {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try { return ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port }
    finally { $listener.Stop() }
}

function Test-Item {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        Write-Host "  PASS  $Name" -ForegroundColor Green
        $script:Pass++
    } catch {
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkRed
        $script:Fail++
    }
}

function Start-TestServer {
    param([int]$Port)
    $launcher = Join-Path $Root 'Start-LanGame.ps1'
    $argLine = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Port {1} -NoBrowser' -f $launcher, $Port
    $outFile = Join-Path $env:TEMP ('langame_selftest_' + [guid]::NewGuid().ToString('N') + '.out')
    $errFile = $outFile -replace '\.out$', '.err'
    $script:ServerFiles += $outFile, $errFile
    $proc = Start-Process powershell -ArgumentList $argLine -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    return @{ Proc = $proc; Out = $outFile; Err = $errFile }
}

function Wait-TestServer {
    param([int]$Port, $Server)
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        if ($Server.Proc.HasExited) { throw "Server tes berhenti terlalu cepat (exit code $($Server.Proc.ExitCode))" }
        $client = [System.Net.Sockets.TcpClient]::new()
        try {
            $async = $client.ConnectAsync('127.0.0.1', $Port)
            if ($async.Wait(1000) -and $client.Connected) { return }
        } catch { } finally { $client.Dispose() }
    }
    $diag = ''
    if (Test-Path $Server.Out) { $diag += "`n" + (Get-Content $Server.Out -Raw) }
    if (Test-Path $Server.Err) { $diag += "`n" + (Get-Content $Server.Err -Raw) }
    throw "Server tidak siap di port $Port$diag"
}

function Stop-TestServer {
    param($Server)
    if ($Server -and $Server.Proc -and -not $Server.Proc.HasExited) {
        Stop-Process -Id $Server.Proc.Id -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300
    }
}

function Expect-Status {
    param([int]$Status, [scriptblock]$Body)
    try {
        & $Body | Out-Null
        throw "seharusnya ditolak ($Status)"
    } catch {
        $resp = $_.Exception.Response
        if (-not ($resp -and [int]$resp.StatusCode -eq $Status)) { throw }
    }
}

Write-Host ''
Write-Host '  LAN Game - Tes Mandiri' -ForegroundColor Cyan
Write-Host '  ----------------------' -ForegroundColor Cyan
Write-Host ''

$Port = Get-FreePort
$Base = "http://localhost:$Port"
$server = $null

try {
    $server = Start-TestServer -Port $Port
    Wait-TestServer -Port $Port -Server $server

    Test-Item 'API info merespons' {
        $info = Invoke-RestMethod "$Base/api/info"
        if ($info.port -ne $Port) { throw "port salah: $($info.port)" }
        if ([int]$info.rooms -ne 0) { throw "room awal harusnya 0, dapat $($info.rooms)" }
    }

    Test-Item 'Buat room baru' {
        $r = Invoke-RestMethod "$Base/api/room" -Method Post
        if (-not $r.ok) { throw 'room gagal dibuat' }
        if (-not $r.room.id -or $r.room.id.Length -ne 5) { throw "kode room harus 5 karakter: '$($r.room.id)'" }
        if ($r.room.turn -ne 'X') { throw "giliran awal harus X, dapat $($r.room.turn)" }
        if (@($r.room.board).Count -ne 9) { throw 'papan harus 9 kotak' }
        $script:RoomId = $r.room.id
    }

    Test-Item 'Room bisa dibaca ulang' {
        $r = Invoke-RestMethod "$Base/api/room?id=$($script:RoomId)"
        if ($r.room.id -ne $script:RoomId) { throw 'id room tidak cocok' }
        if ((Invoke-RestMethod "$Base/api/info").rooms -lt 1) { throw 'hitung room tidak bertambah' }
    }

    Test-Item 'Dua pemain bergabung (X lalu O)' {
        $x = Invoke-RestMethod "$Base/api/join" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'X' } | ConvertTo-Json)
        if (-not $x.room.players.X) { throw 'X tidak bergabung' }
        $o = Invoke-RestMethod "$Base/api/join" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O' } | ConvertTo-Json)
        if (-not $o.room.players.O) { throw 'O tidak bergabung' }
    }

    Test-Item 'Sisi yang sudah diambil ditolak (409)' {
        Expect-Status 409 { Invoke-RestMethod "$Base/api/join" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'X' } | ConvertTo-Json) }
    }

    Test-Item 'Sisi tidak dikenal ditolak (400)' {
        Expect-Status 400 { Invoke-RestMethod "$Base/api/join" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'Z' } | ConvertTo-Json) }
    }

    Test-Item 'Bukan giliran ditolak (400)' {
        Expect-Status 400 { Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O'; cell = 3 } | ConvertTo-Json) }
    }

    Test-Item 'X menang dengan tiga kotak berbaris' {
        foreach ($cell in 0, 1, 2) {
            Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'X'; cell = $cell } | ConvertTo-Json) | Out-Null
            if ($cell -lt 2) {
                Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O'; cell = ($cell + 3) } | ConvertTo-Json) | Out-Null
            }
        }
        $room = (Invoke-RestMethod "$Base/api/room?id=$($script:RoomId)").room
        if ($room.winner -ne 'X') { throw "pemenang harus X, dapat '$($room.winner)'" }
        if (@($room.line).Count -ne 3) { throw 'garis kemenangan tidak ada' }
    }

    Test-Item 'Langkah setelah menang ditolak (400)' {
        Expect-Status 400 { Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O'; cell = 5 } | ConvertTo-Json) }
    }

    Test-Item 'Ronde baru mereset papan' {
        $r = Invoke-RestMethod "$Base/api/reset" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId } | ConvertTo-Json)
        if ($r.room.winner) { throw 'winner tidak kosong setelah reset' }
        if ([int]$r.room.round -ne 2) { throw "round harus 2, dapat $($r.room.round)" }
        if (@($r.room.board | Where-Object { $_ }).Count -ne 0) { throw 'papan tidak kosong setelah reset' }
        if ($r.room.turn -ne 'X') { throw 'giliran harus X setelah reset' }
    }

    Test-Item 'Kotak terisi ditolak (400)' {
        Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'X'; cell = 0 } | ConvertTo-Json) | Out-Null
        Expect-Status 400 { Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O'; cell = 0 } | ConvertTo-Json) }
    }

    Test-Item 'Kotak di luar papan ditolak (400)' {
        Expect-Status 400 { Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = $script:RoomId; side = 'O'; cell = 9 } | ConvertTo-Json) }
    }

    Test-Item 'Room tidak dikenal ditolak (404)' {
        Expect-Status 404 { Invoke-RestMethod "$Base/api/room?id=ZZZZZ" }
        Expect-Status 404 { Invoke-RestMethod "$Base/api/move" -Method Post -ContentType 'application/json' -Body (@{ id = 'ZZZZZ'; side = 'X'; cell = 0 } | ConvertTo-Json) }
    }

    Test-Item 'UI & aset statis tersedia' {
        $html = (Invoke-WebRequest "$Base/" -UseBasicParsing).Content
        if ($html -notmatch 'Tic-Tac-Toe') { throw 'index.html tidak valid' }
        $css = (Invoke-WebRequest "$Base/css/style.css" -UseBasicParsing).Content
        if ($css -notmatch '--lime') { throw 'style.css tidak valid' }
        $js = (Invoke-WebRequest "$Base/js/app.js" -UseBasicParsing).Content
        if ($js -notmatch 'pollRoom') { throw 'app.js tidak valid' }
    }
} finally {
    Stop-TestServer $server
    foreach ($f in $script:ServerFiles) { Remove-Item $f -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host "  Hasil: $script:Pass lulus, $script:Fail gagal" -ForegroundColor $(if ($script:Fail -eq 0) { 'Green' } else { 'Red' })
Write-Host ''
if ($script:Fail -gt 0) { exit 1 }
