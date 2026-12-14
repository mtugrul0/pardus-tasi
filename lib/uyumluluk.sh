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

# Yedekteki apt depolarından dağıtımın kendisine ait olmayanların adreslerini yazar.
# Bunlar PPA gibi elle eklenmiş depolardır, Pardus'a taşınmaz.
# $1: depo dosyalarının bulunduğu klasör
list_extra_repos()
{
    cat "$1"/*.list "$1"/*.sources 2> /dev/null \
        | grep -v '^[[:space:]]*#' \
        | grep -oE 'https?://[^] ]+' \
        | grep -vE '(ubuntu\.com|linuxmint\.com|debian\.org|pardus\.org\.tr)(/|$)' \
        | sort -u
}

# Dosya boş değilse başlığıyla birlikte içindeki satırları yazar.
# $1: başlık
# $2: dosya
print_section()
{
    if [ -s "$2" ]; then
        echo
        echo "$1"
        sed 's/^/  /' "$2"
    fi
}

# Uyumluluk raporunun metnini ekrana yazar (check_packages'tan sonra çağrılmalı).
# $1: yedeğin açıldığı klasör
print_compatibility()
{
    local paketler="$1/paketler"
    local uyum="$1/uyum"

    list_extra_repos "$paketler/kaynaklar" > "$uyum/depolar.txt"
    sed 's/ / -> /' "$uyum/eslesen.txt" > "$uyum/eslesen_rapor.txt"
    # snapd ve core gibi snap'in kendi parçaları uygulama değildir
    grep -vE '^(snapd|bare|core[0-9]*)$' "$paketler/snap.txt" > "$uyum/snap.txt" 2> /dev/null

    echo "Tarih      : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Yedek      : $(get_os_field DAGITIM_ADI "$1/bilgi.txt")"
    echo "Bu sistem  : $DAGITIM_ADI"
    echo
    echo "Toplam paket     : $(wc -l < "$uyum/liste.txt")"
    echo "Aynı adla var    : $(wc -l < "$uyum/var.txt")"
    echo "Başka adla var   : $(wc -l < "$uyum/eslesen.txt")"
    echo "Gerekmeyen       : $(wc -l < "$uyum/gereksiz.txt")"
    echo "Bulunamayan      : $(wc -l < "$uyum/yok.txt")"

    print_section "Başka adla bulunan paketler:" "$uyum/eslesen_rapor.txt"
    print_section "Bu sistemde gerekmeyen paketler:" "$uyum/gereksiz.txt"
    print_section "Bulunamayan paketler (elle bakılmalı):" "$uyum/yok.txt"
    print_section "Flatpak uygulamaları (aynen taşınır):" "$paketler/flatpak.txt"
    print_section "Snap uygulamaları (taşınmaz, Flatpak karşılığını arayın):" "$uyum/snap.txt"
    print_section "Ek depolar (taşınmaz, gerekiyorsa elle ekleyin):" "$uyum/depolar.txt"
}

# Yedeğin bu sistemle uyumluluğunu gösterir ve rapor dosyasına yazar, hiçbir şey kurmaz.
# $1: yedeğin adı ya da tam yolu
show_compatibility()
{
    local uyum
    local rapor

    extract_backup "$1"
    check_packages "$GECICI_DIZIN"
    uyum="$GECICI_DIZIN/uyum"

    mkdir -p "$RAPOR_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Rapor klasörü oluşturulamadı: $RAPOR_DIZINI"
    rapor="$RAPOR_DIZINI/uyumluluk_$(date '+%Y-%m-%d_%H%M%S').txt"

    print_compatibility "$GECICI_DIZIN" | tee "$rapor"
    if [ "${PIPESTATUS[1]}" -ne 0 ]; then
        error_exit "Rapor yazılamadı: $rapor"
    fi
    echo
    echo "Rapor kaydedildi: $rapor"

    log_message "BILGI" "Uyumluluk kontrolü: $(wc -l < "$uyum/var.txt") aynı adla, $(wc -l < "$uyum/eslesen.txt") başka adla, $(wc -l < "$uyum/yok.txt") yok"
}
