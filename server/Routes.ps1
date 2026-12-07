# Routing HTTP LAN game

function Get-LanIpAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        if ($route) {
            $addr = Get-NetIPAddress -InterfaceIndex $route.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($addr -and $addr.IPAddress) { return $addr.IPAddress }
        }
    } catch { }
    return '127.0.0.1'
}

function Get-JsonBody {
    param($Request)
    $text = Read-BodyText -Request $Request
    if (-not $text.Trim()) { return $null }
    return ($text | ConvertFrom-Json)
}

function Invoke-LanGameRoute {
    param($Request, $Stream, [string]$Root, [int]$Port)

    $method = $Request.Method
    $path = $Request.Path

    try {
        if ($path -eq '/api/info') {
            Send-JsonResponse -Stream $Stream -Data @{ ip = Get-LanIpAddress; port = $Port; hostname = $env:COMPUTERNAME; rooms = $script:Rooms.Count }
            return
        }

        if ($path -eq '/api/room') {
            if ($method -eq 'POST') {
                $room = New-GameRoom
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; room = (Get-RoomView -Room $room) }
                return
            }
            if ($method -eq 'GET') {
                $id = ''
                if ($Request.Query.ContainsKey('id')) { $id = ([string]$Request.Query['id']).ToUpperInvariant() }
                $room = $script:Rooms[$id]
                if (-not $room) {
                    Send-JsonResponse -Stream $Stream -StatusCode 404 -Data @{ ok = $false; message = 'Room tidak ditemukan' }
                    return
                }
                Send-JsonResponse -Stream $Stream -Data @{ ok = $true; room = (Get-RoomView -Room $room) }
                return
            }
        }

        if ($path -eq '/api/join' -and $method -eq 'POST') {
            $payload = Get-JsonBody -Request $Request
            $id = ([string]$payload.id).ToUpperInvariant()
            $side = ([string]$payload.side).ToUpperInvariant()
            $room = $script:Rooms[$id]
            if (-not $room) {
                Send-JsonResponse -Stream $Stream -StatusCode 404 -Data @{ ok = $false; message = 'Room tidak ditemukan' }
                return
            }
            if ($side -notin @('X', 'O')) {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'side harus X atau O' }
                return
            }
            if ($room.players[$side]) {
                Send-JsonResponse -Stream $Stream -StatusCode 409 -Data @{ ok = $false; message = "Posisi $side sudah diambil" }
                return
            }
            $room.players[$side] = $true
            $room.updated = (Get-Date).ToString('HH:mm:ss')
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true; room = (Get-RoomView -Room $room) }
            return
        }

        if ($path -eq '/api/move' -and $method -eq 'POST') {
            $payload = Get-JsonBody -Request $Request
            $id = ([string]$payload.id).ToUpperInvariant()
            $side = ([string]$payload.side).ToUpperInvariant()
            $cell = [int]$payload.cell
            $room = $script:Rooms[$id]
            if (-not $room) {
                Send-JsonResponse -Stream $Stream -StatusCode 404 -Data @{ ok = $false; message = 'Room tidak ditemukan' }
                return
            }
            if ($room.winner) {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Ronde sudah selesai - tekan ulang' }
                return
            }
            if ($room.turn -ne $side) {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = "Bukan giliran $side (giliran $($room.turn))" }
                return
            }
            if ($cell -lt 0 -or $cell -gt 8) {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Cell tidak valid' }
                return
            }
            if ($room.board[$cell]) {
                Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Kotak sudah terisi' }
                return
            }
            $room.board[$cell] = $side
            $check = Get-Winner -Board $room.board
            if ($check.winner) {
                $room.winner = $check.winner
                $room.line = $check.line
            } else {
                $room.turn = $(if ($side -eq 'X') { 'O' } else { 'X' })
            }
            $room.updated = (Get-Date).ToString('HH:mm:ss')
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true; room = (Get-RoomView -Room $room) }
            return
        }

        if ($path -eq '/api/reset' -and $method -eq 'POST') {
            $payload = Get-JsonBody -Request $Request
            $id = ([string]$payload.id).ToUpperInvariant()
            $room = $script:Rooms[$id]
            if (-not $room) {
                Send-JsonResponse -Stream $Stream -StatusCode 404 -Data @{ ok = $false; message = 'Room tidak ditemukan' }
                return
            }
            $room.board = @('', '', '', '', '', '', '', '', '')
            $room.turn = 'X'
            $room.winner = ''
            $room.line = @()
            $room.round = [int]$room.round + 1
            $room.updated = (Get-Date).ToString('HH:mm:ss')
            Send-JsonResponse -Stream $Stream -Data @{ ok = $true; room = (Get-RoomView -Room $room) }
            return
        }

        # ---------- static ----------
        if ($path -eq '/') { $path = '/index.html' }
        if ($path -match '\.\.') {
            Send-JsonResponse -Stream $Stream -StatusCode 400 -Data @{ ok = $false; message = 'Path tidak valid' }
            return
        }
        $relative = $path.TrimStart('/') -replace '/', [System.IO.Path]::DirectorySeparatorChar
        $full = Join-Path (Join-Path $Root 'public') $relative
        if (Test-Path -LiteralPath $full -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
            $mime = 'application/octet-stream'
            if ($script:MimeTypes.ContainsKey($ext)) { $mime = $script:MimeTypes[$ext] }
            Send-HttpResponse -Stream $Stream -StatusCode 200 -ContentType $mime -Body ([System.IO.File]::ReadAllBytes($full))
            return
        }
        Send-HttpResponse -Stream $Stream -StatusCode 404 -ContentType 'text/plain; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes('Not found'))
    } catch {
        try { Send-JsonResponse -Stream $Stream -StatusCode 500 -Data @{ ok = $false; message = $_.Exception.Message } } catch { }
    }
}
