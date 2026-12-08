# shellcheck shell=bash

# ============================================================
# lib/ortak.sh - Ortak yardımcı fonksiyonlar
# Tek başına çalıştırılmaz tasi.sh tarafından "source" ile yüklenir.
# ============================================================

LOG_DOSYASI="${LOG_DOSYASI:-$HOME/.local/share/pardus-tasi/tasi.log}"

# Log dosyasına tarihli bir satır ekler.
# $1: seviye (BILGI, UYARI, HATA)
# $2: mesaj
log_message()
{
    local seviye="$1"
    local mesaj="$2"
    local zaman

    zaman="$(date '+%Y-%m-%d %H:%M:%S')"
    mkdir -p "$(dirname "$LOG_DOSYASI")"
    echo "[$zaman] [$seviye] $mesaj" >> "$LOG_DOSYASI"
}

# Hata mesajını ekrana ve log'a yazıp programı sonlandırır.
# $1: mesaj
# $2: çıkış kodu
error_exit()
{
    local mesaj="$1"
    local kod="${2:-1}"

    echo "Hata: $mesaj" >&2
    log_message "HATA" "$mesaj"
    exit "$kod"
}
