# shellcheck shell=bash
# ============================================================
# lib/zamanla.sh - Cron ile otomatik rapor ve yedekleme
# ============================================================

# Bizim eklediğimiz cron satırını tanımak için sonuna konan işaret
CRON_ISARETI="# pardus-tasi"

# Hazır zamanlama adını cron ifadesine çevirir. Ad değilse olduğu gibi yazar.
# $1: gunluk, haftalik, aylik ya da cron ifadesi
resolve_schedule()
{
    case "$1" in
        gunluk)
            echo "0 20 * * *"
            ;;

        haftalik)
            echo "0 20 * * 0"
            ;;

        aylik)
            echo "0 20 1 * *"
            ;;

        *)
            echo "$1"
            ;;
    esac
}

# Şu anki otomatik yedekleme zamanını okunabilir biçimde yazar.
describe_cron()
{
    local zaman

    zaman="$(crontab -l 2> /dev/null | grep -F "$CRON_ISARETI" | awk '{print $1, $2, $3, $4, $5}')"

    case "$zaman" in
        "")
            echo "kapalı"
            ;;

        "0 20 * * *")
            echo "her gün 20.00"
            ;;

        "0 20 * * 0")
            echo "her pazar 20.00"
            ;;

        "0 20 1 * *")
            echo "her ayın 1'i 20.00"
            ;;

        *)
            echo "$zaman"
            ;;
    esac
}

# Raporu ve yedeği verilen zamanda çalıştıracak satırı crontab'a ekler.
# Daha önce eklenmiş satır varsa yenisiyle değiştirilir.
# $1: gunluk, haftalik, aylik ya da cron ifadesi, örnek: "0 20 * * 0" (her pazar 20:00)
add_cron()
{
    local zaman
    local alan='(\*|[0-9]+(-[0-9]+)?)(/[0-9]+)?'
    local desen="^$alan(,$alan)*( $alan(,$alan)*){4}$"
    local betik="$SCRIPT_DIZINI/tasi.sh"
    local satir

    check_dependencies crontab
    zaman="$(resolve_schedule "$1")"

    if ! [[ "$zaman" =~ $desen ]]; then
        error_exit "Geçersiz zaman: '$zaman' (gunluk, haftalik, aylik ya da tırnak içinde 5 alan, örnek: \"0 20 * * 0\")"
    fi

    # Önce rapor alınır ki son yedekten beri değişen paketler raporda görünsün.
    # Cron masaüstünü bilmediği için adı satıra yazılır.
    satir="$zaman \"$betik\" --rapor > /dev/null 2>&1; XDG_CURRENT_DESKTOP=\"$XDG_CURRENT_DESKTOP\" \"$betik\" --yedekle > /dev/null 2>&1 $CRON_ISARETI"

    if ! { crontab -l 2> /dev/null | grep -vF "$CRON_ISARETI"; echo "$satir"; } | crontab - 2>> "$LOG_DOSYASI"; then
        error_exit "Cron görevi eklenemedi, zamanı kontrol edin: '$zaman'"
    fi

    log_message "BILGI" "Cron görevi eklendi: $zaman"
    echo "Otomatik rapor ve yedekleme eklendi: $(describe_cron)"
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
