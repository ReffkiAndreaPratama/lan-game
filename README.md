# LAN Game - Tic-Tac-Toe

Play Tic-Tac-Toe with anyone on your home network: the PC runs a tiny server,
every phone, tablet or TV opens the page in its browser. No app, no internet,
no account.

![Platform: Windows](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

Bahasa Indonesia: [README.id.md](README.id.md)

## Features

- Create a room and share the 5-letter code, or join with a code.
- Two players (X and O), server keeps the board and enforces the turns.
- Win / draw detection with the winning line highlighted.
- Rematch button resets the board.
- Rooms live in memory - restarting the server clears them.

## Usage

```powershell
.\Start-LanGame.ps1               # port 8769 + open the browser
.\Start-LanGame.ps1 -Port 9000    # custom port
.\Start-LanGame.ps1 -NoBrowser    # server only (tests / CI)
```

Then open `http://<PC-IP>:8769/` on every device.

## API

| Endpoint | Method | Body / query | Purpose |
| --- | --- | --- | --- |
| `/api/info` | GET | - | IP, port, hostname, room count |
| `/api/room` | POST | `{}` | Create a room |
| `/api/room?id=<id>` | GET | - | Fetch a room |
| `/api/join` | POST | `{"id":"ABC12","side":"X"}` | Join as X or O |
| `/api/move` | POST | `{"id":"ABC12","side":"X","cell":0}` | Play cell 0-8 |
| `/api/reset` | POST | `{"id":"ABC12"}` | Start a new round |

## Requirements

- PowerShell 5.1+ (built into Windows 10/11)
- No external dependencies

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-LanGame.ps1
```

9 checks: create/fetch room, unknown room, join and duplicate join, out-of-turn
move, a full winning game, move after the win, reset, static page.

## License

[MIT](LICENSE) © Reffki Andrea Pratama
