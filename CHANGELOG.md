# Changelog

All notable changes to LAN Game are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-07

### Added

- Multiplayer Tic-Tac-Toe over LAN with 5-character room codes.
- Join as X or O, turn validation and occupied-cell checks.
- Win/draw detection with highlighted winning line and round counter.
- "Ronde Baru" reset without leaving the room.
- HTTP API: `/api/info`, `/api/room`, `/api/join`, `/api/move`, `/api/reset`.
- LAN-friendly launcher (`-Port`, `-NoBrowser`).
- `Test-LanGame.ps1` smoke test and GitHub Actions CI workflow.
- English and Indonesian documentation.
