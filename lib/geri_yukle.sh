# shellcheck shell=bash
# ============================================================
# lib/geri_yukle.sh - Yedekten geri yükleme işlemleri
# ============================================================

# Yedekteki dotfile'ları ev dizinine geri yazar.
# Üzerine yazılacak dosyaların eski hali önce ayrı bir klasöre kopyalanır.
# $1: yedeğin açıldığı klasör
restore_dotfiles()
{
    local kaynak="$1/dotfiles"
    local eski
    local dosya
    local yuklenen=0
    local saklanan=0

    eski="$HOME/.local/share/pardus-tasi/onceki_$(date '+%Y-%m-%d_%H%M%S')"

    while IFS= read -r dosya; do
        if [ -e "$HOME/$dosya" ]; then
            mkdir -p "$eski"
            if ! (cd "$HOME" && cp -a --parents "$dosya" "$eski/") 2>> "$LOG_DOSYASI"; then
                log_message "UYARI" "Eski hali saklanamadı, atlandı: ~/$dosya"
                continue
            fi
            saklanan=$((saklanan + 1))
        fi

        if (cd "$kaynak" && cp -a --parents "$dosya" "$HOME/") 2>> "$LOG_DOSYASI"; then
            yuklenen=$((yuklenen + 1))
        else
            log_message "UYARI" "Geri yüklenemedi: ~/$dosya"
        fi
    done < <(find "$kaynak" -type f -printf '%P\n' 2> /dev/null)

    log_message "BILGI" "$yuklenen dotfile geri yüklendi, $saklanan eski dosya saklandı"
    echo "$yuklenen dotfile geri yüklendi"
    if [ "$saklanan" -gt 0 ]; then
        echo "$saklanan dosyanın eski hali saklandı: $eski"
    fi
}

# Verilen yedeği açıp içindekileri geri yükler.
# $1: yedeğin adı ya da tam yolu
restore_backup()
{
    if [ "$(id -u)" -eq 0 ]; then
        error_exit "Geri yüklemeyi sudo ile çalıştırmayın, dosyalar root kullanıcısına yazılır"
    fi

    check_dependencies tar gzip
    resolve_backup "$1"

    GECICI_DIZIN="$(mktemp -d)" || error_exit "Geçici klasör oluşturulamadı"
    trap 'rm -rf "$GECICI_DIZIN"' EXIT

    if ! tar -xzf "$ARSIV" -C "$GECICI_DIZIN" 2>> "$LOG_DOSYASI"; then
        error_exit "Arşiv açılamadı: $ARSIV"
    fi

    log_message "BILGI" "Geri yükleme başladı: $ARSIV"
    restore_dotfiles "$GECICI_DIZIN"
}
