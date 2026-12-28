@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Update Lacostanostra
set "UPDATE_JSON_URL=https://raw.githubusercontent.com/vidarhall/lacostanostra-releases/main/update.json"
set "ZIP_URL=https://github.com/vidarhall/lacostanostra-releases/releases/latest/download/Lacostanostra.zip"
set "INSTALL_DIR=%USERPROFILE%\Documents\Lacostanostra"
set "BACKUP_ROOT=%USERPROFILE%\Documents\Lacostanostra-backups"
set "WORK=%TEMP%\lacostanostra-update"

echo ============================================
echo   Update Lacostanostra (Windows)
echo ============================================
echo.

where curl >nul 2>&1
if errorlevel 1 goto :gagal_curl
where tar >nul 2>&1
if errorlevel 1 goto :gagal_tar
where powershell >nul 2>&1
if errorlevel 1 goto :gagal_ps

rem Path Documents asli mengikuti akun yang menjalankan installer dan
rem lokasi Documents sebenarnya (termasuk bila ter-redirect OneDrive).
set "DOCS_DIR="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('MyDocuments')"`) do set "DOCS_DIR=%%a"
if defined DOCS_DIR (
  set "INSTALL_DIR=%DOCS_DIR%\Lacostanostra"
  set "BACKUP_ROOT=%DOCS_DIR%\Lacostanostra-backups"
)
echo Folder tujuan pemasangan: %INSTALL_DIR%
echo.

if exist "%WORK%" rmdir /s /q "%WORK%"
mkdir "%WORK%" || goto :gagal_folder

echo [1/6] Memeriksa versi terbaru...
curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "%WORK%\update.json" "%UPDATE_JSON_URL%"
if errorlevel 1 (
  echo Server utama gagal, mencoba server cadangan...
  curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "%WORK%\update.json" "https://cdn.jsdelivr.net/gh/vidarhall/lacostanostra-releases@main/update.json"
)
if errorlevel 1 goto :gagal_unduh_info

set "VER="
set "SHA_EXPECTED="
rem PowerShell menulis vals.bat berisi perintah set, lalu di-call. Script-nya
rem ditulis sebagai file .ps1 terpisah dan path-nya dilewatkan lewat
rem environment variable (tanpa kutip sama sekali), supaya aman untuk path
rem yang mengandung apostrof/backtick/spasi dari username Windows.
set "LACOSTA_JSON=%WORK%\update.json"
set "LACOSTA_VALS=%WORK%\vals.bat"
> "%WORK%\vals.ps1" echo $j = Get-Content -Raw $env:LACOSTA_JSON ^| ConvertFrom-Json
>> "%WORK%\vals.ps1" echo @('set "VER=' + $j.version + '"', 'set "SHA_EXPECTED=' + $j.sha256 + '"') ^| Set-Content -Path $env:LACOSTA_VALS
powershell -NoProfile -ExecutionPolicy Bypass -File "%WORK%\vals.ps1"
if exist "%WORK%\vals.bat" call "%WORK%\vals.bat"
if not defined VER goto :gagal_info
if not defined SHA_EXPECTED goto :gagal_info
echo Versi terbaru: %VER%

set "INSTALLED_VER="
if exist "%INSTALL_DIR%\manifest.json" (
  set "LACOSTA_JSON=%INSTALL_DIR%\manifest.json"
  set "LACOSTA_VALS=%WORK%\vals.bat"
  > "%WORK%\vals.ps1" echo $j = Get-Content -Raw $env:LACOSTA_JSON ^| ConvertFrom-Json
  >> "%WORK%\vals.ps1" echo @^('set "INSTALLED_VER=' + $j.version + '"'^) ^| Set-Content -Path $env:LACOSTA_VALS
  powershell -NoProfile -ExecutionPolicy Bypass -File "%WORK%\vals.ps1"
  if exist "%WORK%\vals.bat" call "%WORK%\vals.bat"
)
if defined INSTALLED_VER (
  echo Versi terpasang: %INSTALLED_VER%
  if "%INSTALLED_VER%"=="%VER%" goto :sudah_terbaru
) else (
  echo Belum ada instalasi di: %INSTALL_DIR%
)

set "ZIP_URL=%ZIP_URL%?v=%VER%"
echo [2/6] Mengunduh Lacostanostra v%VER%...
curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "%WORK%\Lacostanostra.zip" "%ZIP_URL%"
if errorlevel 1 (
  echo Unduhan utama gagal, mencoba URL versi langsung...
  curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "%WORK%\Lacostanostra.zip" "https://github.com/vidarhall/lacostanostra-releases/releases/download/v%VER%/Lacostanostra.zip?v=%VER%"
)
if errorlevel 1 goto :gagal_unduh_zip

echo [3/6] Memverifikasi file...
set "HASH="
for /f "skip=1 delims=" %%a in ('certutil -hashfile "%WORK%\Lacostanostra.zip" SHA256') do if not defined HASH set "HASH=%%a"
set "HASH=%HASH: =%"
if /i not "%HASH%"=="%SHA_EXPECTED%" goto :gagal_hash

echo [4/6] Membuka paket...
mkdir "%WORK%\extract" || goto :gagal_folder
tar -xf "%WORK%\Lacostanostra.zip" -C "%WORK%\extract"
if errorlevel 1 goto :gagal_ekstrak
if not exist "%WORK%\extract\manifest.json" goto :gagal_ekstrak

echo [5/6] Membackup folder lama (bila ada)...
if not exist "%INSTALL_DIR%" goto :pasang_baru
set "TS="
for /f "usebackq delims=" %%a in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"`) do set "TS=%%a"
if not exist "%BACKUP_ROOT%" mkdir "%BACKUP_ROOT%"
set "BACKUP_DIR=%BACKUP_ROOT%\backup-%TS%"
mkdir "%BACKUP_DIR%" || goto :gagal_folder
robocopy "%INSTALL_DIR%" "%BACKUP_DIR%" /E /R:2 /W:1 /NFL /NDL /NJH /NJS >nul
if errorlevel 8 goto :gagal_backup
echo Backup tersimpan di: %BACKUP_DIR%
powershell -NoProfile -Command "Get-ChildItem '%BACKUP_ROOT%' -Directory | Sort-Object LastWriteTime -Descending | Select-Object -Skip 3 | Remove-Item -Recurse -Force" >nul 2>&1

:pasang_baru
echo [6/6] Memasang versi %VER%...
if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%" || goto :gagal_pasang
robocopy "%WORK%\extract" "%INSTALL_DIR%" /MIR /XF lacostanostra-backup.json /R:2 /W:1 /NFL /NDL /NJH /NJS >nul
if errorlevel 8 goto :gagal_pasang

set "FINAL_VER="
set "LACOSTA_JSON=%INSTALL_DIR%\manifest.json"
set "LACOSTA_VALS=%WORK%\vals.bat"
> "%WORK%\vals.ps1" echo $j = Get-Content -Raw $env:LACOSTA_JSON ^| ConvertFrom-Json
>> "%WORK%\vals.ps1" echo @('set "FINAL_VER=' + $j.version + '"') ^| Set-Content -Path $env:LACOSTA_VALS
powershell -NoProfile -ExecutionPolicy Bypass -File "%WORK%\vals.ps1"
if exist "%WORK%\vals.bat" call "%WORK%\vals.bat"
if not "%FINAL_VER%"=="%VER%" goto :gagal_pasang

echo.
echo ============================================
echo   SELESAI. Lacostanostra v%VER% terpasang.
echo ============================================
echo.
echo Folder ekstensi terpasang di:
echo   %INSTALL_DIR%
echo.
echo Langkah terakhir di Chrome:
echo   1. Buka chrome://extensions
echo   2. Cari Lacostanostra, klik tombol Reload
echo      (ikon panah melingkar biru)
echo.
echo PENTING - khusus pertama kali update:
echo Bila Chrome masih memakai folder lama (mis. Downloads), klik Reload
echo saja TIDAK akan berpindah versi. Lakukan sekali ini:
echo   1. JANGAN klik Remove, karena Remove menghapus semua data kamu
echo   2. Klik Load unpacked, pilih folder di atas: %INSTALL_DIR%
echo Setelah itu update berikutnya cukup klik Reload setelah installer.
echo Data kamu tetap sama (ID ekstensi sama di folder mana pun).
echo.
if exist "%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe" (
  start "" "%LOCALAPPDATA%\Google\Chrome\Application\chrome.exe" "chrome://extensions"
) else (
  start "" "chrome://extensions"
)
pause
exit /b 0

:sudah_terbaru
echo.
echo Lacostanostra sudah versi %VER%, tidak ada yang perlu diubah.
echo Folder ekstensi: %INSTALL_DIR%
pause
exit /b 0

:gagal_curl
echo GAGAL: curl tidak ditemukan. Windows butuh "curl" bawaan Windows 10/11. Perbarui Windows lalu coba lagi.
goto :gagal_akhir
:gagal_tar
echo GAGAL: tar tidak ditemukan. Windows butuh "tar" bawaan Windows 10/11. Perbarui Windows lalu coba lagi.
goto :gagal_akhir
:gagal_ps
echo GAGAL: PowerShell tidak ditemukan. Installer ini membutuhkan PowerShell bawaan Windows.
goto :gagal_akhir
:gagal_folder
echo GAGAL: tidak bisa membuat folder kerja. Periksa izin folder Anda.
goto :gagal_akhir
:gagal_unduh_info
echo GAGAL: tidak bisa mengambil info versi terbaru. Periksa koneksi internet
echo (atau coba jaringan lain/hotspot HP, atau matikan VPN/proxy/antivirus
echo yang memblokir githubusercontent.com), lalu coba lagi.
goto :gagal_akhir
:gagal_info
echo GAGAL: file info versi (update.json) tidak valid.
goto :gagal_akhir
:gagal_unduh_zip
echo GAGAL: unduhan paket Lacostanostra gagal. Periksa koneksi internet
echo (atau coba jaringan lain/hotspot HP), lalu coba lagi. Folder lama tidak diubah.
goto :gagal_akhir
:gagal_hash
echo GAGAL: verifikasi file gagal (hash tidak cocok). Unduhan dibatalkan dan folder lama tidak diubah. Coba lagi nanti.
goto :gagal_akhir
:gagal_ekstrak
echo GAGAL: paket tidak bisa dibuka. Folder lama tidak diubah. Coba lagi nanti.
goto :gagal_akhir
:gagal_backup
echo GAGAL: backup folder lama gagal. Pemasangan dibatalkan, folder lama tidak diubah.
goto :gagal_akhir
:gagal_pasang
echo GAGAL: pemasangan gagal. Tutup Chrome dahulu, lalu jalankan installer ini sekali lagi.
if defined BACKUP_DIR echo Folder lama tersedia di backup: %BACKUP_DIR%
goto :gagal_akhir

:gagal_akhir
echo.
echo Folder ekstensi lama tidak diubah (kecuali bila pesan di atas menyebut backup).
pause
exit /b 1
