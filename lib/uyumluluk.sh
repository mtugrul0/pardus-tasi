# shellcheck shell=bash
# ============================================================
# lib/uyumluluk.sh - Yedekteki paketlerin bu sistemdeki karşılığı
# ============================================================

# Eski ve yeni paket adlarının tutulduğu dosya
ESLEME_DOSYASI="${ESLEME_DOSYASI:-$SCRIPT_DIZINI/veri/esleme.txt}"

# Paketin eşleme dosyasındaki yeni adını döndürür, eşleme yoksa boş döner.
# $1: eski paket adı
find_mapping()
{
    awk -v ad="$1" '$1 == ad {print $2; exit}' "$ESLEME_DOSYASI"
}

# Yedekteki paketleri bu sistemin depolarında arar.
# Sonuçları $1/uyum klasörüne yazar:
#   var.txt (depoda olanlar), eslesen.txt (başka adla olanlar),
#   gereksiz.txt (bu sistemde gerekmeyenler), yok.txt (bulunamayanlar)
# $1: yedeğin açıldığı klasör
check_packages()
{
    local uyum="$1/uyum"
    local paket
    local yeni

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
    LC_ALL=C comm -23 "$uyum/liste.txt" "$uyum/depo.txt" > "$uyum/eksik.txt"

    if [ ! -r "$ESLEME_DOSYASI" ]; then
        error_exit "Eşleme dosyası okunamadı: $ESLEME_DOSYASI"
    fi

    # Depoda olmayanlar için eşleme dosyasına bakılır
    : > "$uyum/eslesen.txt"
    : > "$uyum/gereksiz.txt"
    : > "$uyum/yok.txt"
    while IFS= read -r paket; do
        yeni="$(find_mapping "$paket")"
        if [ "$yeni" = "-" ]; then
            echo "$paket" >> "$uyum/gereksiz.txt"
        elif [ -n "$yeni" ] && grep -qxF "$yeni" "$uyum/depo.txt"; then
            echo "$paket $yeni" >> "$uyum/eslesen.txt"
        else
            echo "$paket" >> "$uyum/yok.txt"
        fi
    done < "$uyum/eksik.txt"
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
    echo "Aynı adla var    : $(wc -l < "$uyum/var.txt")"
    echo "Başka adla var   : $(wc -l < "$uyum/eslesen.txt")"
    echo "Gerekmeyen       : $(wc -l < "$uyum/gereksiz.txt")"
    echo "Bulunamayan      : $(wc -l < "$uyum/yok.txt")"

    if [ -s "$uyum/eslesen.txt" ]; then
        echo
        echo "Başka adla bulunan paketler:"
        awk '{print "  " $1 " -> " $2}' "$uyum/eslesen.txt"
    fi

    if [ -s "$uyum/gereksiz.txt" ]; then
        echo
        echo "Bu sistemde gerekmeyen paketler:"
        sed 's/^/  /' "$uyum/gereksiz.txt"
    fi

    if [ -s "$uyum/yok.txt" ]; then
        echo
        echo "Bulunamayan paketler:"
        sed 's/^/  /' "$uyum/yok.txt"
    fi

    log_message "BILGI" "Uyumluluk kontrolü: $(wc -l < "$uyum/var.txt") aynı adla, $(wc -l < "$uyum/eslesen.txt") başka adla, $(wc -l < "$uyum/yok.txt") yok"
}
