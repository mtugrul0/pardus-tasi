# shellcheck shell=bash

# ============================================================
# lib/ortak.sh - Ortak yardımcı fonksiyonlar
# Tek başına çalıştırılmaz tasi.sh tarafından "source" ile yüklenir.
# ============================================================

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

# Ayar dosyasının yeri, ortam değişkeniyle değiştirilebilir
AYAR_DOSYASI="${AYAR_DOSYASI:-$HOME/.config/pardus-tasi/tasi.conf}"

# Ayar dosyasını okur, eksik ayarlara varsayılan değer verir.
load_config()
{
    # 1) Ayar dosyası varsa oku
    if [ -f "$AYAR_DOSYASI" ]; then
        # shellcheck source=/dev/null
        source "$AYAR_DOSYASI"
    fi

    # 2) Dosyada olmayan ayarlara varsayılan değer ver
    YEDEK_DIZINI="${YEDEK_DIZINI:-$HOME/Yedekler/pardus-tasi}"
    TUTULACAK_YEDEK="${TUTULACAK_YEDEK:-5}"
    LOG_DOSYASI="${LOG_DOSYASI:-$HOME/.local/share/pardus-tasi/tasi.log}"
    RAPOR_DIZINI="${RAPOR_DIZINI:-$HOME/.local/share/pardus-tasi/raporlar}"
    SSH_DAHIL="${SSH_DAHIL:-hayir}"

    # Dizi boşsa varsayılan liste
    if [ ${#DOTFILES[@]} -eq 0 ]; then
        DOTFILES=(.bashrc .profile .gitconfig)
    fi

    # 3) Değerleri kontrol et
    if ! [[ "$TUTULACAK_YEDEK" =~ ^[1-9][0-9]*$ ]]; then
        error_exit "Ayar hatası: TUTULACAK_YEDEK 1 veya daha büyük bir sayı olmalı (şu an: '$TUTULACAK_YEDEK')"
    fi
}

# Verilen programların sistemde kurulu olup olmadığını kontrol eder.
# Eksik olan varsa hepsini listeleyip programı sonlandırır.
# $@: kontrol edilecek program adları
check_dependencies()
{
    local eksikler=()
    local program

    for program in "$@"; do
        if ! command -v "$program" > /dev/null 2>&1; then
            eksikler+=("$program")
        fi
    done

    if [ ${#eksikler[@]} -gt 0 ]; then
        error_exit "Eksik program(lar): ${eksikler[*]} - Kurmak için: sudo apt install ${eksikler[*]}"
    fi
}

# Hangi arayüzden çalışıldığı: cli, gui (run_gui değiştirir)
ARAYUZ="cli"

# Kullanıcıya evet/hayır sorusu sorar, cevap evet ise başarılı (0) döner.
# Terminalde sadece Enter'a basmak hayır sayılır, grafik arayüzde pencereyle sorulur.
# $1: soru
# $2: sorunun üstünde gösterilecek ayrıntı (isteğe bağlı, sadece grafik arayüzde)
ask_confirmation()
{
    local cevap

    if [ "$ARAYUZ" = "gui" ]; then
        zenity --question --title "$ARAC_ADI" --width 520 --ok-label "Evet" --cancel-label "Hayır" \
            --text "${2:+$2\n\n}$1" 2> /dev/null
        return
    fi

    read -r -p "$1 [e/H] " cevap
    [[ "$cevap" =~ ^([eE]|[eE][vV][eE][tT])$ ]]
}
