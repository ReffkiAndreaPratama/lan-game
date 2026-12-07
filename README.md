# LAN Game - Tic-Tac-Toe

Main Tic-Tac-Toe berdua lewat Wi-Fi rumah: satu orang buka di HP, satu lagi di TV/
laptop. Server kecil di PC menyimpan state room.

## Jalankan

```powershell
.\Start-LanGame.bat
# atau
powershell -ExecutionPolicy Bypass -File .\Start-LanGame.ps1
```

Buka `http://IP-PC:8769/` di kedua perangkat:
- Perangkat 1: **Buat Room Baru** (jadi X), lalu bagikan kode room (5 huruf).
- Perangkat 2: masukkan kode, pilih O, **Gabung Room**.

Room tersimpan di memori server (hilang saat server restart). Room terakhir
diingat browser masing-masing.

## API

| Endpoint | Method | Body |
| --- | --- | --- |
| `/api/room` | POST | buat room baru |
| `/api/room?id=` | GET | state room |
| `/api/join` | POST | `{id, side: "X"\|"O"}` |
| `/api/move` | POST | `{id, side, cell: 0-8}` |
| `/api/reset` | POST | `{id}` - ronde baru |

## Sudah diuji

Dengan room sungguhan: X menang lewat urutan X0 O3 X1 O4 X2 (winner terdeteksi),
langkah setelah selesai ditolak 400, bukan giliran ditolak 400, kotak terisi
ditolak 400, room tidak ada 404, reset mengosongkan papan.

## Batasan

- Tanpa autentikasi; kode room 5 huruf cukup untuk keluarga.
- Refresh 1,2 detik (bukan real-time), cukup untuk game bergiliran.
