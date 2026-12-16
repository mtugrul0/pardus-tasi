# shellcheck shell=bash
# ============================================================
# lib/zamanla.sh - Cron ile otomatik rapor ve yedekleme
# ============================================================

# Bizim eklediğimiz cron satırını tanımak için sonuna konan işaret
CRON_ISARETI="# pardus-tasi"

# Raporu ve yedeği verilen zamanda çalıştıracak satırı crontab'a ekler.
# Daha önce eklenmiş satır varsa yenisiyle değiştirilir.
# $1: cron zaman ifadesi, örnek: "0 20 * * 0" (her pazar 20:00)
add_cron()
{
    local zaman="$1"
    local alan='(\*|[0-9]+(-[0-9]+)?)(/[0-9]+)?'
    local desen="^$alan(,$alan)*( $alan(,$alan)*){4}$"
    local betik="$SCRIPT_DIZINI/tasi.sh"
    local satir

    check_dependencies crontab

    if ! [[ "$zaman" =~ $desen ]]; then
        error_exit "Geçersiz zaman: '$zaman' (tırnak içinde 5 alan olmalı, örnek: --cron-ekle \"0 20 * * 0\")"
    fi

    # Önce rapor alınır ki son yedekten beri değişen paketler raporda görünsün.
    # Cron masaüstünü bilmediği için adı satıra yazılır.
    satir="$zaman \"$betik\" --rapor > /dev/null 2>&1; XDG_CURRENT_DESKTOP=\"$XDG_CURRENT_DESKTOP\" \"$betik\" --yedekle > /dev/null 2>&1 $CRON_ISARETI"

    if ! { crontab -l 2> /dev/null | grep -vF "$CRON_ISARETI"; echo "$satir"; } | crontab - 2>> "$LOG_DOSYASI"; then
        error_exit "Cron görevi eklenemedi, zamanı kontrol edin: '$zaman'"
    fi

    log_message "BILGI" "Cron görevi eklendi: $zaman"
    echo "Otomatik rapor ve yedekleme eklendi: $zaman"
}

# Eklediğimiz cron satırını kaldırır, kullanıcının diğer görevlerine dokunmaz.
remove_cron()
{
    check_dependencies crontab

    if ! crontab -l 2> /dev/null | grep -qF "$CRON_ISARETI"; then
        echo "Kaldırılacak otomatik görev yok"
        return
    fi

    if ! crontab -l | grep -vF "$CRON_ISARETI" | crontab - 2>> "$LOG_DOSYASI"; then
        error_exit "Cron görevi kaldırılamadı"
    fi

    log_message "BILGI" "Cron görevi kaldırıldı"
    echo "Otomatik rapor ve yedekleme kaldırıldı"
}
