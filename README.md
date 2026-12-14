# Lacostanostra Releases

Repo rilis resmi ekstensi **Lacostanostra** (Chrome, dimuat sebagai unpacked extension).

Repo ini adalah server update sederhana untuk para user:

- **Releases** — setiap rilis berisi satu aset bernama persis `Lacostanostra.zip`, sehingga ZIP terbaru **selalu** bisa diambil dari URL stabil:
  `https://github.com/vidarhall/lacostanostra-releases/releases/latest/download/Lacostanostra.zip`
- **`update.json`** (branch `main`) — feed versi terbaru untuk installer dan pengecekan update di dalam ekstensi:
  `{"version":"<versi>","zipUrl":"...","sha256":"...","notes":"..."}`

## Isi repo

| File / bagian | Fungsi |
|---|---|
| Releases (`Lacostanostra.zip`) | Paket ekstensi terbaru, siap timpa ke folder ekstensi user |
| `update.json` | Versi terbaru + URL ZIP + hash SHA-256 + catatan rilis |
| `installer/` | Installer satu-klik Windows (`.bat`) dan macOS (`.command`) untuk user |

## Installer satu-klik

Unduh **`Lacostanostra-Installer.zip`** dari Release terbaru (berisi `Install-Lacostanostra.bat` untuk Windows, `Install-Lacostanostra.command` untuk macOS, dan `PANDUAN-UPDATE.txt`), ekstrak, lalu jalankan installer sesuai OS kamu. Installer memeriksa `update.json`, mengunduh ZIP terbaru dari URL stabil di atas, memverifikasi SHA-256, membackup folder ekstensi lama, memasangnya ke folder tujuan yang dicetak installer di awal dan akhir proses (selalu di dalam `Documents/Lacostanostra` milik akun yang menjalankan installer — beda akun user vs Administrator bisa beda lokasi), lalu membuka `chrome://extensions` untuk klik Reload terakhir.

## Cara update (untuk user)

1. Jalankan installer (`Install-Lacostanostra.bat` di Windows / `Install-Lacostanostra.command` di Mac) — script memeriksa versi, mengunduh ZIP terbaru, memverifikasi hash, membackup folder lama, lalu menggantinya.
2. Di `chrome://extensions`, klik tombol **Reload** pada Lacostanostra.

Data ekstensi (akun, Pass, Notes, WordFinder, dll.) tersimpan terpisah di profil Chrome dan **tidak ikut terganti** saat folder ekstensi diperbarui.

## Untuk maintainer

- Nama aset di setiap Release **harus** persis `Lacostanostra.zip` agar URL `latest/download` tetap stabil.
- Setelah Release dibuat, perbarui `update.json` dengan versi, URL, dan SHA-256 ZIP tersebut.
- Jangan commit file ZIP ke branch — ZIP hanya di-upload sebagai aset Release.
