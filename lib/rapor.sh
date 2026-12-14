# shellcheck shell=bash
# ============================================================
# lib/rapor.sh - Yedek ve disk raporu
# ============================================================

# Yedeklerin listesini, toplam boyutunu ve diskteki boş alanı ekrana yazar.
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
}

# Raporu ekrana yazar ve RAPOR_DIZINI altına kaydeder. Cron ile de çalıştırılabilir.
create_report()
{
    local rapor

    detect_distro
    mkdir -p "$YEDEK_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Yedek klasörü oluşturulamadı: $YEDEK_DIZINI"
    mkdir -p "$RAPOR_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Rapor klasörü oluşturulamadı: $RAPOR_DIZINI"
    rapor="$RAPOR_DIZINI/rapor_$(date '+%Y-%m-%d_%H%M%S').txt"

    print_report | tee "$rapor"
    if [ "${PIPESTATUS[1]}" -ne 0 ]; then
        error_exit "Rapor yazılamadı: $rapor"
    fi

    log_message "BILGI" "Rapor kaydedildi: $rapor"
    echo
    echo "Rapor kaydedildi: $rapor"
}
