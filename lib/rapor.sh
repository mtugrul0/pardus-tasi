# shellcheck shell=bash
# ============================================================
# lib/rapor.sh - Yedek ve disk raporu
# ============================================================

# Bu makinenin son yedeğindeki paketlerle şu an kurulu olanları karşılaştırır.
# Sonuçları eklenen.txt ve kaldirilan.txt dosyalarına yazar.
# Karşılaştırılacak yedek yoksa 1 döner. detect_distro'dan sonra çağrılmalı.
# $1: dosyaların yazılacağı klasör
compare_packages()
{
    local son

    son="$(get_backups | grep -F "_$(hostname)_" | head -n 1)"
    if [ -z "$son" ]; then
        return 1
    fi

    if ! tar -xzOf "$YEDEK_DIZINI/$son" ./paketler/sistem.txt 2>> "$LOG_DOSYASI" | LC_ALL=C sort -u > "$1/eski.txt" \
        || [ ! -s "$1/eski.txt" ]; then
        log_message "UYARI" "Paket listesi okunamadı: $son"
        return 1
    fi

    export_package_list "$1/simdi.txt"
    LC_ALL=C sort -u -o "$1/simdi.txt" "$1/simdi.txt"

    LC_ALL=C comm -13 "$1/eski.txt" "$1/simdi.txt" > "$1/eklenen.txt"
    LC_ALL=C comm -23 "$1/eski.txt" "$1/simdi.txt" > "$1/kaldirilan.txt"
}

# Son yedekten beri değişen paketleri ekrana yazar (compare_packages'tan sonra çağrılmalı).
# $1: compare_packages'a verilen klasör
print_package_diff()
{
    echo
    echo "--- Son yedekten beri paket değişikliği ---"
    if [ ! -f "$1/kaldirilan.txt" ]; then
        echo "Karşılaştırılacak yedek yok"
        return
    fi

    echo "Eklenen   : $(wc -l < "$1/eklenen.txt")"
    sed 's/^/  + /' "$1/eklenen.txt"
    echo "Kaldırılan: $(wc -l < "$1/kaldirilan.txt")"
    sed 's/^/  - /' "$1/kaldirilan.txt"
}

# Yedeklerin listesini, toplam boyutunu ve diskteki boş alanı ekrana yazar.
# $1: paket karşılaştırmasının bulunduğu klasör
print_report()
{
    local son

    son="$(get_backups | head -n 1)"

    echo "PARDUS TAŞI RAPORU"
    echo "Tarih    : $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Makine   : $(hostname)"
    echo "Sistem   : $DAGITIM_ADI"
    echo
    echo "--- Yedekler ---"
    echo "Klasör   : $YEDEK_DIZINI"
    list_backups
    if [ -n "$son" ]; then
        echo "Kapladığı alan: $(get_backups | sed "s|^|$YEDEK_DIZINI/|" | tr '\n' '\0' | du -ch --files0-from=- | tail -n 1 | cut -f1)"
        # Tarih dosya adından okunur, dosya kopyalansa da doğru kalır
        echo "Son yedek     : $(echo "$son" | sed -E 's/.*_([0-9-]{10})_([0-9]{2})([0-9]{2})[0-9]{2}\.tar\.gz$/\1 \2:\3/')"
    fi
    echo
    echo "--- Disk ---"
    df -hP "$YEDEK_DIZINI" | awk 'NR == 2 {print "Toplam: " $2 "   Dolu: " $3 " (" $5 ")   Boş: " $4}'
    print_package_diff "$1"
}

# Raporu ekrana yazar ve RAPOR_DIZINI altına kaydeder. Cron ile de çalıştırılabilir.
create_report()
{
    local rapor

    detect_distro
    mkdir -p "$YEDEK_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Yedek klasörü oluşturulamadı: $YEDEK_DIZINI"
    mkdir -p "$RAPOR_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Rapor klasörü oluşturulamadı: $RAPOR_DIZINI"
    rapor="$RAPOR_DIZINI/rapor_$(date '+%Y-%m-%d_%H%M%S').txt"

    GECICI_DIZIN="$(mktemp -d)" || error_exit "Geçici klasör oluşturulamadı"
    trap 'rm -rf "$GECICI_DIZIN"' EXIT
    compare_packages "$GECICI_DIZIN"

    print_report "$GECICI_DIZIN" | tee "$rapor"
    if [ "${PIPESTATUS[1]}" -ne 0 ]; then
        error_exit "Rapor yazılamadı: $rapor"
    fi

    log_message "BILGI" "Rapor kaydedildi: $rapor"
    echo
    echo "Rapor kaydedildi: $rapor"
}
