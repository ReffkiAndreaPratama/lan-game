# LAN Game

**Tic-Tac-Toe dua pemain lewat jaringan lokal - tanpa aplikasi, cukup browser.**

Buka halaman di dua perangkat pada Wi-Fi yang sama (HP, browser TV, PC), buat room di satu
perangkat, gabung dengan kode 5 karakter di perangkat lain, lalu main. Seluruh server game
adalah satu skrip Windows PowerShell.

![Platform: Windows 10/11](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

## Fitur

- **Room dengan kode pendek** - buat room, bagikan kode 5 huruf, gabung dari perangkat lain.
- **Pilih sisi** - X atau O; pemain pertama yang bergabung memegang sisinya.
- **Papan sinkron** - halaman melakukan polling ke server tiap 1,2 detik, jadi kedua layar selalu sama.
- **Deteksi pemenang** - garis kemenangan disorot, seri terdeteksi, dan "Ronde Baru" memulai ronde berikutnya.
- **Tanpa dependensi** - tampilan HTML/CSS/JS biasa dan server HTTP PowerShell di atas `TcpListener`.

Room hanya tersimpan di memori server: restart server menghapus semua room. Antarmuka web
berbahasa Indonesia; kode dan dokumentasi berbahasa Inggris.

## Kebutuhan

- Windows 10 atau 11 dengan Windows PowerShell 5.1 (sudah terpasang).
- Dua perangkat di jaringan Wi-Fi yang sama.

## Mulai cepat

```powershell
powershell -ExecutionPolicy Bypass -File .\Start-LanGame.ps1
```

Browser terbuka di `http://localhost:8769/` dan terminal menampilkan alamat LAN
(mis. `http://192.168.1.10:8769/`) untuk dibuka di perangkat kedua.

### Opsi launcher

| Opsi | Arti |
| --- | --- |
| `-Port 8770` | Pakai port lain (default `8769`). |
| `-NoBrowser` | Jangan buka browser saat start. |

Kalau perangkat lain tidak bisa terhubung, izinkan port tersebut di Windows Firewall.

## Cara bermain

1. Di perangkat A: **Buat Room Baru** - Anda menjadi X dan mendapat kode room seperti `A1B2C`.
2. Di perangkat B: masukkan kode, pilih **O**, lalu **Gabung Room**.
3. Bergiliran menekan papan 3x3; X selalu jalan pertama.
4. Setelah menang atau seri, tekan **Ronde Baru** untuk bermain lagi.

## HTTP API

| Metode | Path | Keterangan |
| --- | --- | --- |
| GET | `/api/info` | IP LAN, port, hostname dan jumlah room terbuka. |
| POST | `/api/room` | Buat room, mengembalikan tampilan room. |
| GET | `/api/room?id=CODE` | Baca room (dipakai untuk polling). |
| POST | `/api/join` | Gabung: `{ "id": "CODE", "side": "X"\|"O" }`. |
| POST | `/api/move` | Jalan: `{ "id": "CODE", "side": "X", "cell": 0 }` (cell 0-8). |
| POST | `/api/reset` | Ronde baru: `{ "id": "CODE" }`. |

## Struktur proyek

```
lan-game/
|-- Start-LanGame.ps1     # launcher: browser + loop server
|-- server/
|   |-- HttpServer.ps1    # server HTTP minimal di atas TcpListener
|   |-- Game.ps1         # state room, deteksi pemenang
|   `-- Routes.ps1       # API + file statis
|-- public/               # UI web (HTML/CSS/JS)
|-- Test-LanGame.ps1      # smoke test (menjalankan server di port bebas)
`-- .github/workflows/ci.yml
```

## Pengujian

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-LanGame.ps1
```

Smoke test menjalankan server di port bebas dan memainkan satu game penuh lewat API:
buat room, gabungkan kedua pemain, tolak giliran salah dan kotak terisi, menang dengan satu
baris, reset, lalu periksa UI statis. Skrip yang sama dijalankan di CI pada `windows-latest`.

## Lisensi

[MIT](LICENSE) - Copyright (c) 2026 Reffki Andrea Pratama
