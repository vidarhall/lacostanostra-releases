#!/bin/bash
# Lacostanostra one-click updater/installer for macOS.
# Downloads the latest release, verifies its SHA-256, backs up the current
# extension folder, replaces it, and opens chrome://extensions.

set -u

UPDATE_JSON_URL="https://raw.githubusercontent.com/vidarhall/lacostanostra-releases/main/update.json"
UPDATE_JSON_FALLBACK_URL="https://cdn.jsdelivr.net/gh/vidarhall/lacostanostra-releases@main/update.json"
ZIP_URL="https://github.com/vidarhall/lacostanostra-releases/releases/latest/download/Lacostanostra.zip"
INSTALL_DIR="$HOME/Documents/Lacostanostra"
BACKUP_ROOT="$HOME/Documents/Lacostanostra-backups"
WORK="$(mktemp -d)"

cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

fail() {
  echo ""
  echo "GAGAL: $1"
  echo "Folder ekstensi lama tidak diubah (kecuali bila pesan di atas menyebut backup)."
  if [ -t 0 ]; then read -r -p "Tekan Enter untuk menutup..." _; fi
  exit 1
}

download_with_fallback() {
  # $1 = output file, $2 = primary URL, $3 = optional fallback URL.
  # Retries hard: TLS resets ("Broken pipe") happen on some ISPs/VPNs and a
  # plain --retry 3 does not always ride through them.
  local out="$1" primary="$2" fallback="${3:-}"
  if curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "$out" "$primary"; then
    return 0
  fi
  if [ -n "$fallback" ]; then
    echo "Server utama gagal, mencoba server cadangan..."
    curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 -o "$out" "$fallback" && return 0
  fi
  return 1
}

echo "============================================"
echo "  Update Lacostanostra (macOS)"
echo "============================================"
echo ""

for tool in curl unzip shasum; do
  command -v "$tool" >/dev/null 2>&1 || fail "Perintah wajib '$tool' tidak ditemukan di Mac ini."
done

echo "Folder tujuan pemasangan: $INSTALL_DIR"
echo ""

echo "[1/6] Memeriksa versi terbaru..."
download_with_fallback "$WORK/update.json" "$UPDATE_JSON_URL" "$UPDATE_JSON_FALLBACK_URL" || fail "Tidak bisa mengambil info versi terbaru. Periksa koneksi internet (atau coba jaringan lain/hotspot HP, atau matikan VPN/proxy/antivirus yang memblokir githubusercontent.com), lalu coba lagi."

extract_json_string() {
  # $1 = key, $2 = file
  sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$2" | head -n 1
}

VER="$(extract_json_string version "$WORK/update.json")"
SHA_EXPECTED="$(extract_json_string sha256 "$WORK/update.json")"
[ -n "$VER" ] || fail "File info versi (update.json) tidak valid."
[ -n "$SHA_EXPECTED" ] || fail "File info versi (update.json) tidak valid."
echo "Versi terbaru: $VER"

INSTALLED_VER=""
if [ -f "$INSTALL_DIR/manifest.json" ]; then
  INSTALLED_VER="$(extract_json_string version "$INSTALL_DIR/manifest.json")"
fi
if [ -n "$INSTALLED_VER" ]; then
  echo "Versi terpasang: $INSTALLED_VER"
  if [ "$INSTALLED_VER" = "$VER" ]; then
    echo ""
    echo "Lacostanostra sudah versi $VER, tidak ada yang perlu diubah."
    echo "Folder ekstensi: $INSTALL_DIR"
    if [ -t 0 ]; then read -r -p "Tekan Enter untuk menutup..." _; fi
    exit 0
  fi
else
  echo "Belum ada instalasi di: $INSTALL_DIR"
fi

ZIP_VERSIONED_URL="https://github.com/vidarhall/lacostanostra-releases/releases/download/v${VER}/Lacostanostra.zip?v=${VER}"
echo "[2/6] Mengunduh Lacostanostra v$VER..."
download_with_fallback "$WORK/Lacostanostra.zip" "${ZIP_URL}?v=${VER}" "$ZIP_VERSIONED_URL" || fail "Unduhan paket Lacostanostra gagal. Periksa koneksi internet (atau coba jaringan lain/hotspot HP), lalu coba lagi. Folder lama tidak diubah."

echo "[3/6] Memverifikasi file..."
ACTUAL_HASH="$(shasum -a 256 "$WORK/Lacostanostra.zip" | awk '{print $1}')"
if [ "$(printf '%s' "$ACTUAL_HASH" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$SHA_EXPECTED" | tr '[:upper:]' '[:lower:]')" ]; then
  fail "Verifikasi file gagal (hash tidak cocok). Unduhan dibatalkan dan folder lama tidak diubah. Coba lagi nanti."
fi

echo "[4/6] Membuka paket..."
mkdir -p "$WORK/extract" || fail "Tidak bisa membuat folder kerja."
unzip -q -o "$WORK/Lacostanostra.zip" -d "$WORK/extract" || fail "Paket tidak bisa dibuka. Folder lama tidak diubah. Coba lagi nanti."
[ -f "$WORK/extract/manifest.json" ] || fail "Paket tidak bisa dibuka. Folder lama tidak diubah. Coba lagi nanti."

BACKUP_DIR=""
echo "[5/6] Membackup folder lama (bila ada)..."
if [ -d "$INSTALL_DIR" ]; then
  TS="$(date +%Y%m%d-%H%M%S)"
  BACKUP_DIR="$BACKUP_ROOT/backup-$TS"
  mkdir -p "$BACKUP_DIR" || fail "Tidak bisa membuat folder backup."
  cp -R "$INSTALL_DIR/." "$BACKUP_DIR/" || fail "Backup folder lama gagal. Pemasangan dibatalkan, folder lama tidak diubah."
  echo "Backup tersimpan di: $BACKUP_DIR"
  # Keep only the 3 newest backups.
  ls -1dt "$BACKUP_ROOT"/backup-* 2>/dev/null | tail -n +4 | while IFS= read -r old_backup; do
    rm -rf "$old_backup"
  done
fi

echo "[6/6] Memasang versi $VER..."
mkdir -p "$INSTALL_DIR" || fail "Tidak bisa membuat folder instalasi di $INSTALL_DIR."
rsync -a --delete --exclude /lacostanostra-backup.json "$WORK/extract/" "$INSTALL_DIR/" || fail "Pemasangan gagal. Bila folder lama sudah terbackup, folder backup ada di: ${BACKUP_DIR:-$BACKUP_ROOT}"

FINAL_VER="$(extract_json_string version "$INSTALL_DIR/manifest.json")"
if [ "$FINAL_VER" != "$VER" ]; then
  fail "Pemasangan gagal (versi terpasang $FINAL_VER, seharusnya $VER). Folder backup lama ada di: ${BACKUP_DIR:-$BACKUP_ROOT}"
fi

echo ""
echo "============================================"
echo "  SELESAI. Lacostanostra v$VER terpasang."
echo "============================================"
echo ""
echo "Folder ekstensi terpasang di:"
echo "  $INSTALL_DIR"
echo ""
echo "Langkah terakhir di Chrome:"
echo "  1. Buka chrome://extensions"
echo "  2. Cari Lacostanostra, klik tombol Reload"
echo "     (ikon panah melingkar biru)"
echo ""
echo "PENTING - khusus pertama kali update:"
echo "Bila Chrome masih memakai folder lama (mis. Downloads), klik Reload"
echo "saja TIDAK akan berpindah versi. Lakukan sekali ini:"
echo "  1. Di chrome://extensions JANGAN klik Remove, karena Remove menghapus semua data kamu"
echo "  2. Klik Load unpacked, pilih folder di atas: $INSTALL_DIR"
echo "Setelah itu update berikutnya cukup klik Reload setelah installer."
echo "Data kamu tetap sama (ID ekstensi sama di folder mana pun)."
echo ""
echo ""

if [ -z "${LACOSTA_SKIP_OPEN:-}" ]; then
  open -a "Google Chrome" "chrome://extensions" 2>/dev/null || echo "Buka chrome://extensions secara manual di Chrome."
fi
if [ -t 0 ]; then read -r -p "Tekan Enter untuk menutup..." _; fi
exit 0
