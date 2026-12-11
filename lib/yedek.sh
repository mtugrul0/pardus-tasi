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

# Masaüstü ayarlarını (dconf), crontab'ı ve apt depolarını verilen klasöre yazar.
# detect_distro'dan sonra çağrılmalı (PAKET_YONETICISI gerekli).
# $1: yedeğin hazırlandığı klasör
export_system_settings()
{
    local hedef="$1"
    local depo
    local depo_sayisi=0

    # 1) Masaüstü ayarları
    if command -v dconf > /dev/null 2>&1; then
        mkdir -p "$hedef/masaustu"
        if dconf dump / > "$hedef/masaustu/dconf.ini" 2>> "$LOG_DOSYASI"; then
            log_message "BILGI" "Masaüstü ayarları (dconf) kaydedildi"
        else
            log_message "UYARI" "dconf ayarları okunamadı"
        fi
    else
        log_message "UYARI" "dconf kurulu değil, masaüstü ayarları atlandı"
    fi

    # 2) Kullanıcının zamanlanmış görevleri
    if crontab -l > "$hedef/crontab.txt" 2> /dev/null; then
        log_message "BILGI" "crontab kaydedildi"
    else
        rm -f "$hedef/crontab.txt"
        log_message "BILGI" "Kullanıcının crontab'ı yok, atlandı"
    fi

    # 3) apt depoları (sadece apt kullanan dağıtımlarda)
    if [ "$PAKET_YONETICISI" = "apt" ]; then
        mkdir -p "$hedef/paketler/kaynaklar"
        for depo in /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
            [ -f "$depo" ] || continue
            if cp "$depo" "$hedef/paketler/kaynaklar/" 2>> "$LOG_DOSYASI"; then
                depo_sayisi=$((depo_sayisi + 1))
            fi
        done
        log_message "BILGI" "$depo_sayisi apt depo dosyası kaydedildi"
    fi
}

# Yedeği alan sistemin bilgilerini bilgi.txt dosyasına yazar.
# Biçim /etc/os-release ile aynıdır (ANAHTAR="değer"), böylece aynı yöntemle okunabilir.
# detect_distro'dan sonra çağrılmalı.
# $1: yedeğin hazırlandığı klasör
write_backup_info()
{
    local hedef="$1"

    if ! cat << EOF > "$hedef/bilgi.txt"
# Pardus Taşı yedek bilgisi
ARAC_SURUMU="${SURUM:-bilinmiyor}"
OLUSTURMA_TARIHI="$(date '+%Y-%m-%d %H:%M:%S')"
MAKINE="$(hostname)"
KULLANICI="$USER"
DAGITIM_ID="$DAGITIM_ID"
DAGITIM_ADI="$DAGITIM_ADI"
PAKET_YONETICISI="$PAKET_YONETICISI"
MASAUSTU="${XDG_CURRENT_DESKTOP:-bilinmiyor}"
EOF
    then
        error_exit "bilgi.txt yazılamadı: $hedef"
    fi

    log_message "BILGI" "Yedek bilgi dosyası yazıldı: $hedef/bilgi.txt"
}
