# shellcheck shell=bash
# ============================================================
# lib/uyumluluk.sh - Yedekteki paketlerin bu sistemdeki karşılığı
# ============================================================

# Yedekteki paketleri bu sistemin depolarında arar.
# Sonuçları $1/uyum klasörüne yazar: var.txt (depoda olanlar), yok.txt (olmayanlar)
# $1: yedeğin açıldığı klasör
check_packages()
{
    local uyum="$1/uyum"

    detect_distro
    if [ "$PAKET_YONETICISI" != "apt" ]; then
        error_exit "Uyumluluk kontrolü sadece apt kullanan sistemlerde çalışır (bu sistem: $DAGITIM_ADI)"
    fi

    mkdir -p "$uyum"

    # Depolardaki bütün paketlerin adları
    apt-cache dumpavail 2>> "$LOG_DOSYASI" | awk '/^Package: / {print $2}' | LC_ALL=C sort -u > "$uyum/depo.txt"
    if [ ! -s "$uyum/depo.txt" ]; then
        error_exit "Depo bilgisi okunamadı, önce şunu çalıştırın: sudo apt update"
    fi

    # Yedekteki paketler (libc6:i386 gibi adlardaki mimari eki atılır)
    sed 's/:.*//' "$1/paketler/sistem.txt" | LC_ALL=C sort -u > "$uyum/liste.txt"

    LC_ALL=C comm -12 "$uyum/liste.txt" "$uyum/depo.txt" > "$uyum/var.txt"
    LC_ALL=C comm -23 "$uyum/liste.txt" "$uyum/depo.txt" > "$uyum/yok.txt"
}

# Yedeğin bu sistemle uyumluluğunu özetler, hiçbir şey kurmaz.
# $1: yedeğin adı ya da tam yolu
show_compatibility()
{
    local uyum

    extract_backup "$1"
    check_packages "$GECICI_DIZIN"
    uyum="$GECICI_DIZIN/uyum"

    echo "Yedek      : $(get_os_field DAGITIM_ADI "$GECICI_DIZIN/bilgi.txt")"
    echo "Bu sistem  : $DAGITIM_ADI"
    echo
    echo "Toplam paket     : $(wc -l < "$uyum/liste.txt")"
    echo "Depoda bulunan   : $(wc -l < "$uyum/var.txt")"
    echo "Depoda olmayan   : $(wc -l < "$uyum/yok.txt")"

    if [ -s "$uyum/yok.txt" ]; then
        echo
        echo "Depoda olmayan paketler:"
        sed 's/^/  /' "$uyum/yok.txt"
    fi

    log_message "BILGI" "Uyumluluk kontrolü: $(wc -l < "$uyum/var.txt") var, $(wc -l < "$uyum/yok.txt") yok"
}
