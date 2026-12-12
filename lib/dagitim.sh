# shellcheck shell=bash
# ============================================================
# lib/dagitim.sh - Dağıtım ve paket yöneticisi tespiti
# ============================================================

# os-release dosyasının yeri
OS_RELEASE_DOSYASI="${OS_RELEASE_DOSYASI:-/etc/os-release}"

# os-release dosyasından istenen alanın değerini döndürür.
# $1: alan adı (ID, ID_LIKE, PRETTY_NAME ...)
# $2: dosya (verilmezse os-release okunur)
get_os_field()
{
    grep -E "^$1=" "${2:-$OS_RELEASE_DOSYASI}" | cut -d= -f2 | tr -d '"'
}

# Dağıtımı ve paket yöneticisini tespit eder.
# Sonuçları DAGITIM_ID, DAGITIM_ADI ve PAKET_YONETICISI değişkenlerine yazar.
detect_distro()
{
    local benzer

    if [ ! -f "$OS_RELEASE_DOSYASI" ]; then
        error_exit "Dağıtım bilgisi okunamadı: $OS_RELEASE_DOSYASI bulunamadı"
    fi

    DAGITIM_ID="$(get_os_field ID)"
    DAGITIM_ADI="$(get_os_field PRETTY_NAME)"
    benzer="$(get_os_field ID_LIKE)"

    # ID ve ID_LIKE'ı birlikte arıyoruz: "linuxmint ubuntu debian" gibi
    case "$DAGITIM_ID $benzer" in
        *pardus*|*debian*|*ubuntu*)
            PAKET_YONETICISI="apt"
            ;;

        *fedora*|*rhel*)
            PAKET_YONETICISI="dnf"
            ;;

        *arch*)
            PAKET_YONETICISI="pacman"
            ;;

        *)
            PAKET_YONETICISI="bilinmiyor"
            ;;
    esac

    log_message "BILGI" "Dağıtım: $DAGITIM_ADI, paket yöneticisi: $PAKET_YONETICISI"
}

# Elle kurulan paketlerin listesini verilen dosyaya yazar.
# Hangi komutun kullanılacağını PAKET_YONETICISI belirler (detect_distro'dan sonra çağrılmalı).
# $1: listenin yazılacağı dosya
export_package_list()
{
    local cikti="$1"
    local sayi

    case "$PAKET_YONETICISI" in
        apt)
            apt-mark showmanual | sort > "$cikti"
            ;;

        dnf)
            dnf repoquery --userinstalled --qf '%{name}' 2>> "$LOG_DOSYASI" | sort -u > "$cikti"
            ;;

        pacman)
            pacman -Qqe | sort > "$cikti"
            ;;

        *)
            error_exit "Desteklenmeyen paket yöneticisi: $PAKET_YONETICISI"
            ;;
    esac

    # Liste boşsa bir şeyler ters gitmiştir
    if [ ! -s "$cikti" ]; then
        error_exit "Paket listesi alınamadı ($PAKET_YONETICISI)"
    fi

    sayi=$(wc -l < "$cikti")
    log_message "BILGI" "$sayi paket listelendi: $cikti"
}

# Flatpak ve snap uygulamalarının listesini verilen klasöre yazar.
# Programlardan biri kurulu değilse uyarı verip onu atlar.
# $1: listelerin yazılacağı klasör
export_app_lists()
{
    local hedef="$1"

    if command -v flatpak > /dev/null 2>&1; then
        flatpak list --app --columns=application 2>> "$LOG_DOSYASI" | sort > "$hedef/flatpak.txt"
        log_message "BILGI" "$(wc -l < "$hedef/flatpak.txt") Flatpak uygulaması listelendi"
    else
        log_message "UYARI" "flatpak kurulu değil, Flatpak listesi atlandı"
    fi

    if command -v snap > /dev/null 2>&1; then
        snap list 2>> "$LOG_DOSYASI" | tail -n +2 | awk '{print $1}' | sort > "$hedef/snap.txt"
        log_message "BILGI" "$(wc -l < "$hedef/snap.txt") snap paketi listelendi"
    else
        log_message "UYARI" "snap kurulu değil, snap listesi atlandı"
    fi
}
