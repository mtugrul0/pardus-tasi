# shellcheck shell=bash
# ============================================================
# lib/geri_yukle.sh - Yedekten geri yükleme işlemleri
# ============================================================

# Masaüstü oturumu açılırken okunan dosyalar. Bunlardaki bir hata girişi engeller.
GIRIS_DOSYALARI=(.profile .xprofile .xsessionrc)

# Dosya masaüstü girişinde okunan dosyalardan biri mi?
# $1: dosyanın ev klasörüne göre yolu
is_login_file()
{
    local dosya

    for dosya in "${GIRIS_DOSYALARI[@]}"; do
        [ "$1" = "$dosya" ] && return 0
    done
    return 1
}

# Giriş dosyasının bu sistemde hatasız okunduğunu dener.
# Masaüstü bu dosyaları bash ile değil sh ile okur. sh, olmayan bir dosya
# yüklenmek istenince (örnek: . "$HOME/.local/bin/env") hemen kapanır ve giriş
# ekranına geri dönülür. Bu yüzden dosya burada da sh ile denenir.
# -e: hata veren her komutta durur, giriş betikleri de böyle çalışabilir.
# $1: denenecek dosya
check_login_file()
{
    local sonuc

    # shellcheck disable=SC2016 # $1 bu kabukta değil, açılan sh'ta açılmalı
    sonuc="$(timeout 10 sh -e -c '. "$1" > /dev/null; echo SAGLAM' sh "$1" < /dev/null 2>> "$LOG_DOSYASI")"
    [ "$sonuc" = "SAGLAM" ]
}

# Yedekteki dotfile'ları ev dizinine geri yazar.
# Üzerine yazılacak dosyaların eski hali önce ayrı bir klasöre kopyalanır.
# $1: yedeğin açıldığı klasör
restore_dotfiles()
{
    local kaynak="$1/dotfiles"
    local eski="$ONCEKI_DIZIN"
    local dosya
    local dosyalar=()
    local oncekiler=()
    local sonrakiler=()
    local yuklenen=0
    local saklanan=0

    # Giriş dosyaları diğer dotfile'ları kullanabilir, o yüzden en son denenip yüklenir
    mapfile -t dosyalar < <(find "$kaynak" -type f -printf '%P\n' 2> /dev/null)
    for dosya in "${dosyalar[@]}"; do
        if is_login_file "$dosya"; then
            sonrakiler+=("$dosya")
        else
            oncekiler+=("$dosya")
        fi
    done

    for dosya in "${oncekiler[@]}" "${sonrakiler[@]}"; do
        if is_login_file "$dosya" && ! check_login_file "$kaynak/$dosya"; then
            log_message "UYARI" "Bu sistemde hata veriyor, geri yüklenmedi: ~/$dosya"
            echo "Uyarı: ~/$dosya geri yüklenmedi, bu sistemde hata veriyor ve masaüstüne girişi engelleyebilir"
            echo "       Sebebi: $LOG_DOSYASI"
            continue
        fi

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
    done

    log_message "BILGI" "$yuklenen dotfile geri yüklendi, $saklanan eski dosya saklandı"
    echo "$yuklenen dotfile geri yüklendi"
    if [ "$saklanan" -gt 0 ]; then
        echo "$saklanan dosyanın eski hali saklandı: $eski"
    fi
}

# Verilen yedeği açıp içindekileri geri yükler.
# $1: yedeğin adı ya da tam yolu
# $2: --paketler-dahil verilirse eksik paketler de kurulur
restore_backup()
{
    if [ -n "$2" ] && [ "$2" != "--paketler-dahil" ]; then
        error_exit "Bilinmeyen seçenek '$2' (paketleri de kurmak için: --paketler-dahil)"
    fi

    if [ "$(id -u)" -eq 0 ]; then
        error_exit "Geri yüklemeyi sudo ile çalıştırmayın, dosyalar root kullanıcısına yazılır"
    fi

    extract_backup "$1"

    ONCEKI_DIZIN="$HOME/.local/share/pardus-tasi/onceki_$(date '+%Y-%m-%d_%H%M%S')"

    log_message "BILGI" "Geri yükleme başladı: $ARSIV"

    # Paketler ayarlardan önce kurulur, çünkü ayarlar bu programlara ait olabilir
    if [ "$2" = "--paketler-dahil" ]; then
        check_packages "$GECICI_DIZIN"
        install_system_packages "$GECICI_DIZIN"
        install_flatpak_apps "$GECICI_DIZIN"
    fi

    restore_dotfiles "$GECICI_DIZIN"
    restore_system_settings "$GECICI_DIZIN"
}

# Masaüstü ayarlarını (dconf) ve zamanlanmış görevleri geri yükler.
# $1: yedeğin açıldığı klasör
restore_system_settings()
{
    local kaynak="$1"
    local masaustu="${XDG_CURRENT_DESKTOP:-bilinmiyor}"
    local yedek_masaustu
    local mevcut
    local yeni

    yedek_masaustu="$(get_os_field MASAUSTU "$kaynak/bilgi.txt")"

    # 1) Masaüstü ayarları: sadece iki taraf da aynı masaüstünü kullanıyorsa
    if [ ! -s "$kaynak/masaustu/dconf.ini" ] || ! command -v dconf > /dev/null 2>&1; then
        log_message "BILGI" "Geri yüklenecek dconf ayarı yok, atlandı"
    elif [ "$yedek_masaustu" != "$masaustu" ]; then
        log_message "UYARI" "dconf atlandı, masaüstleri farklı: $yedek_masaustu / $masaustu"
        echo "Masaüstü ayarları atlandı (yedek: $yedek_masaustu, bu sistem: $masaustu)"
    else
        mkdir -p "$ONCEKI_DIZIN"
        dconf dump / > "$ONCEKI_DIZIN/dconf.ini" 2>> "$LOG_DOSYASI"
        if dconf load / < "$kaynak/masaustu/dconf.ini" 2>> "$LOG_DOSYASI"; then
            log_message "BILGI" "Masaüstü ayarları geri yüklendi"
            echo "Masaüstü ayarları geri yüklendi"
        else
            log_message "UYARI" "Masaüstü ayarları geri yüklenemedi"
            echo "Masaüstü ayarları geri yüklenemedi, ayrıntı: $LOG_DOSYASI"
        fi
    fi

    # 2) Zamanlanmış görevler: mevcut görevler korunur, eksik olanlar eklenir
    if [ ! -f "$kaynak/crontab.txt" ] || ! command -v crontab > /dev/null 2>&1; then
        log_message "BILGI" "Geri yüklenecek crontab yok, atlandı"
        return
    fi

    mevcut="$(crontab -l 2> /dev/null)"
    yeni="$(grep -Ev '^[[:space:]]*(#|$)' "$kaynak/crontab.txt" | grep -vxF -f <(echo "$mevcut"))"

    if [ -z "$yeni" ]; then
        log_message "BILGI" "Eklenecek yeni zamanlanmış görev yok"
        return
    fi

    mkdir -p "$ONCEKI_DIZIN"
    echo "$mevcut" > "$ONCEKI_DIZIN/crontab.txt"
    if printf '%s\n%s\n' "$mevcut" "$yeni" | crontab - 2>> "$LOG_DOSYASI"; then
        log_message "BILGI" "Zamanlanmış görevler eklendi"
        echo "$(echo "$yeni" | wc -l) zamanlanmış görev eklendi"
    else
        log_message "UYARI" "Zamanlanmış görevler eklenemedi"
        echo "Zamanlanmış görevler eklenemedi, ayrıntı: $LOG_DOSYASI"
    fi
}
