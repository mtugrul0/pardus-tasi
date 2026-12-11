# shellcheck shell=bash
# ============================================================
# lib/yedek.sh - Yedek alma işlemleri
# ============================================================

# DOTFILES listesindeki dosya ve klasörleri verilen klasöre kopyalar.
# Ev dizinindeki klasör yapısı korunur:
#   ~/.config/gtk-3.0  ->  HEDEF/dotfiles/.config/gtk-3.0
# $1: yedeğin hazırlandığı klasör
copy_dotfiles()
{
    local hedef="$1/dotfiles"
    local dosyalar=("${DOTFILES[@]}")
    local dosya
    local kopyalanan=0

    # SSH anahtarları sadece kullanıcı açıkça isterse eklenir
    if [ "$SSH_DAHIL" = "evet" ]; then
        dosyalar+=(.ssh)
        log_message "UYARI" "SSH anahtarları yedeğe ekleniyor, yedeği güvenli bir yerde saklayın"
    fi

    mkdir -p "$hedef"

    for dosya in "${dosyalar[@]}"; do
        if [ ! -e "$HOME/$dosya" ]; then
            log_message "UYARI" "Bulunamadı, atlandı: ~/$dosya"
            continue
        fi

        if (cd "$HOME" && cp -a --parents "$dosya" "$hedef/") 2>> "$LOG_DOSYASI"; then
            kopyalanan=$((kopyalanan + 1))
        else
            log_message "UYARI" "Kopyalanamadı: ~/$dosya"
        fi
    done

    log_message "BILGI" "$kopyalanan dotfile kopyalandı: $hedef"
}
