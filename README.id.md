# LAN Game - Tic-Tac-Toe

Main Tic-Tac-Toe dengan siapa saja di jaringan rumah: PC menjalankan server
kecil, semua HP, tablet atau TV membuka halamannya di browser. Tanpa aplikasi,
tanpa internet, tanpa akun.

![Platform: Windows](https://img.shields.io/badge/platform-Windows%2010%2F11-0078D6)
![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![License: MIT](https://img.shields.io/badge/license-MIT-green)

English: [README.md](README.md)

## Fitur

- Buat room dan bagikan kode 5 huruf, atau gabung dengan kode.
- Dua pemain (X dan O), server menyimpan papan dan menjaga giliran.
- Deteksi menang / seri dengan garis kemenangan disorot.
- Tombol main ulang mengosongkan papan.
- Room disimpan di memori - restart server menghapusnya.

## Pemakaian

```powershell
.\Start-LanGame.ps1               # port 8769 + buka browser
.\Start-LanGame.ps1 -Port 9000    # port lain
.\Start-LanGame.ps1 -NoBrowser    # server saja (tes / CI)
```

Lalu buka `http://IP-PC:8769/` di setiap perangkat.

## API

| Endpoint | Method | Body / query | Kegunaan |
| --- | --- | --- | --- |
| `/api/info` | GET | - | IP, port, hostname, jumlah room |
| `/api/room` | POST | `{}` | Buat room |
| `/api/room?id=<id>` | GET | - | Ambil room |
| `/api/join` | POST | `{"id":"ABC12","side":"X"}` | Gabung sebagai X atau O |
| `/api/move` | POST | `{"id":"ABC12","side":"X","cell":0}` | Main di kotak 0-8 |
| `/api/reset` | POST | `{"id":"ABC12"}` | Ronde baru |

## Kebutuhan

- PowerShell 5.1+ (sudah ada di Windows 10/11)
- Tanpa dependensi eksternal

## Tes

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-LanGame.ps1
```

9 pemeriksaan: buat/ambil room, room tidak dikenal, join dan join ganda,
gerakan di luar giliran, satu permainan penuh sampai menang, gerakan setelah
menang, reset, halaman statis.

## Lisensi

[MIT](LICENSE) © Reffki Andrea Pratama
