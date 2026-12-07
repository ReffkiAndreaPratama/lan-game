# Tic-Tac-Toe multiplayer LAN: state room di memori server

$script:Rooms = @{}
$script:WinningLines = @(
    @(0, 1, 2), @(3, 4, 5), @(6, 7, 8),
    @(0, 3, 6), @(1, 4, 7), @(2, 5, 8),
    @(0, 4, 8), @(2, 4, 6)
)

function New-GameRoom {
    $id = ([guid]::NewGuid().ToString('N').Substring(0, 5)).ToUpperInvariant()
    $room = [pscustomobject]@{
        id      = $id
        board   = @('', '', '', '', '', '', '', '', '')
        turn    = 'X'
        winner  = ''
        line    = @()
        players = @{ X = $false; O = $false }
        round   = 1
        updated = (Get-Date).ToString('HH:mm:ss')
    }
    $script:Rooms[$id] = $room
    return $room
}

function Get-Winner {
    param($Board)
    foreach ($line in $script:WinningLines) {
        $a = $Board[$line[0]]
        if ($a -and $a -eq $Board[$line[1]] -and $a -eq $Board[$line[2]]) {
            return @{ winner = $a; line = $line }
        }
    }
    if (@($Board | Where-Object { -not $_ }).Count -eq 0) {
        return @{ winner = 'seri'; line = @() }
    }
    return @{ winner = ''; line = @() }
}

function Get-RoomView {
    param($Room)
    return @{
        id      = $Room.id
        board   = @($Room.board)
        turn    = $Room.turn
        winner  = $Room.winner
        line    = @($Room.line)
        players = @{ X = [bool]$Room.players.X; O = [bool]$Room.players.O }
        round   = $Room.round
        updated = $Room.updated
    }
}
