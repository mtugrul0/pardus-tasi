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

# Geçici çalışma klasörü (create_backup doldurur)
GECICI_DIZIN=""

# Bütün yedek parçalarını toplayıp tarihli bir tar.gz arşivi oluşturur.
create_backup()
{
    local arsiv

    check_dependencies tar gzip
    detect_distro

    GECICI_DIZIN="$(mktemp -d)" || error_exit "Geçici klasör oluşturulamadı"
    trap 'rm -rf "$GECICI_DIZIN"' EXIT

    mkdir -p "$GECICI_DIZIN/paketler"
    write_backup_info "$GECICI_DIZIN"
    export_package_list "$GECICI_DIZIN/paketler/sistem.txt"
    export_app_lists "$GECICI_DIZIN/paketler"
    export_system_settings "$GECICI_DIZIN"
    copy_dotfiles "$GECICI_DIZIN"

    mkdir -p "$YEDEK_DIZINI" 2>> "$LOG_DOSYASI" || error_exit "Yedek klasörü oluşturulamadı: $YEDEK_DIZINI"
    arsiv="$YEDEK_DIZINI/pardus-tasi_$(hostname)_$(date '+%Y-%m-%d_%H%M%S').tar.gz"

    if ! tar -czf "$arsiv" -C "$GECICI_DIZIN" . 2>> "$LOG_DOSYASI"; then
        rm -f "$arsiv"
        error_exit "Arşiv oluşturulamadı: $arsiv"
    fi
    chmod 600 "$arsiv"

    log_message "BILGI" "Yedek alındı: $arsiv"
    echo "Yedek alındı: $arsiv ($(du -h "$arsiv" | cut -f1))"
    clean_old_backups
}

# Yedek klasöründeki arşivlerin adlarını en yeniden eskiye doğru yazar.
get_backups()
{
    find "$YEDEK_DIZINI" -maxdepth 1 -type f -printf '%f\n' 2> /dev/null \
        | grep -E '^pardus-tasi_.+_[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}\.tar\.gz$' \
        | sort -t_ -k3 -r
}

# En az kaç hanelik kimliğin yetmesi gerektiği
KIMLIK_UZUNLUGU=4

# Yedeğin kimliğini yazar: adının SHA-256 özeti.
# Ad değişmediği sürece kimlik de değişmez, bu yüzden hiçbir yere kaydedilmesi gerekmez.
# $1: yedeğin adı
get_backup_id()
{
    printf '%s' "$1" | sha256sum | cut -d' ' -f1
}

# Verilen kimliklerin birbirinden ayrılması için gereken en kısa uzunluğu yazar.
# En az KIMLIK_UZUNLUGU hane; iki kimliğin başı aynıysa ayrılana kadar uzatılır.
# $@: kimlikler
get_id_length()
{
    local uzunluk="$KIMLIK_UZUNLUGU"

    while [ -n "$(printf '%s\n' "$@" | cut -c1-"$uzunluk" | sort | uniq -d)" ]; do
        uzunluk=$((uzunluk + 1))
    done
    echo "$uzunluk"
}

# Her yedek için sekmeyle ayrılmış bir satır yazar: kısa kimlik, boyut, ad.
# Yedek yoksa hiçbir şey yazmaz. Üç arayüz de yedek listesini buradan alır.
get_backup_rows()
{
    local yedekler=()
    local kimlikler=()
    local uzunluk
    local yedek
    local boyut
    local i

    mapfile -t yedekler < <(get_backups)
    [ ${#yedekler[@]} -gt 0 ] || return 0

    for yedek in "${yedekler[@]}"; do
        kimlikler+=("$(get_backup_id "$yedek")")
    done
    uzunluk="$(get_id_length "${kimlikler[@]}")"

    for i in "${!yedekler[@]}"; do
        boyut="$(du -h "$YEDEK_DIZINI/${yedekler[$i]}" | cut -f1)"
        printf '%s\t%s\t%s\n' "${kimlikler[$i]:0:$uzunluk}" "$boyut" "${yedekler[$i]}"
    done
}

# Alınmış yedekleri kısa kimlikleri ve boyutlarıyla birlikte listeler.
list_backups()
{
    local satirlar=()
    local satir
    local kimlik
    local boyut
    local yedek

    mapfile -t satirlar < <(get_backup_rows)

    if [ ${#satirlar[@]} -eq 0 ]; then
        echo "Henüz yedek yok: $YEDEK_DIZINI"
        return
    fi

    # Bütün kimlikler aynı uzunlukta, sütun genişliği ilkinden alınır
    kimlik="${satirlar[0]%%$'\t'*}"
    printf '%-*s  %-8s %s\n' "${#kimlik}" "ID" "BOYUT" "YEDEK"
    for satir in "${satirlar[@]}"; do
        IFS=$'\t' read -r kimlik boyut yedek <<< "$satir"
        printf '%s  %-8s %s\n' "$kimlik" "$boyut" "$yedek"
    done
    echo "Toplam: ${#satirlar[@]} yedek (komutlarda ID, 'son' ya da yedeğin adı kullanılabilir)"
}

# Kimliği verilen önekle başlayan yedeğin adını yazar.
# Hiçbiri ya da birden fazlası eşleşirse hata verir.
# $1: kimlik ya da kimliğin başı
find_backup_by_id()
{
    local onek="$1"
    local eslesenler=()
    local yedek

    while IFS= read -r yedek; do
        if [[ "$(get_backup_id "$yedek")" == "$onek"* ]]; then
            eslesenler+=("$yedek")
        fi
    done < <(get_backups)

    if [ ${#eslesenler[@]} -gt 1 ]; then
        error_exit "'$onek' birden fazla yedeğe uyuyor, ID'yi daha uzun yazın: ${eslesenler[*]}"
    elif [ ${#eslesenler[@]} -eq 1 ]; then
        echo "${eslesenler[0]}"
    fi
}

# Verilen yedeği bulur ve yolunu ARSIV'e yazar. Arşivin içine bakmaz.
# $1: yedeğin kısa kimliği (ID), "son" (en yeni yedek), adı ya da tam yolu
locate_backup()
{
    local dosya="$1"
    local ad

    if [ -z "$dosya" ]; then
        error_exit "Yedek belirtilmedi (yedekleri görmek için: $KOMUT_ADI --listele)"
    elif [ "$dosya" = "son" ]; then
        ad="$(get_backups | head -n 1)"
        [ -n "$ad" ] || error_exit "Henüz yedek yok: $YEDEK_DIZINI"
        ARSIV="$YEDEK_DIZINI/$ad"
    elif [ -f "$dosya" ]; then
        ARSIV="$dosya"
    elif [ -f "$YEDEK_DIZINI/$dosya" ]; then
        ARSIV="$YEDEK_DIZINI/$dosya"
    elif [[ "$dosya" =~ ^[0-9a-f]+$ ]]; then
        # find_backup_by_id alt kabukta çalışır: "belirsiz" hatası orada kalmasın diye önce bakılır
        find_backup_by_id "$dosya" > /dev/null
        ad="$(find_backup_by_id "$dosya")"
        [ -n "$ad" ] || error_exit "Bu ID ile yedek bulunamadı: $dosya (yedekler için: $KOMUT_ADI --listele)"
        ARSIV="$YEDEK_DIZINI/$ad"
    else
        error_exit "Yedek bulunamadı: $dosya"
    fi
}

# Verilen yedeği bulur ve sağlam olduğunu kontrol eder, yolu ARSIV'dedir.
# $1: locate_backup'taki gibi
resolve_backup()
{
    locate_backup "$1"

    if ! tar -tzf "$ARSIV" > /dev/null 2>> "$LOG_DOSYASI"; then
        error_exit "Arşiv bozuk veya okunamıyor: $ARSIV"
    fi

    if ! tar -xzOf "$ARSIV" ./bilgi.txt > /dev/null 2>> "$LOG_DOSYASI"; then
        error_exit "Bu dosya bir Pardus Taşı yedeği değil: $ARSIV"
    fi
}

# Verilen yedeği geçici bir klasöre açar, klasörün yolu GECICI_DIZIN'dedir.
# $1: yedeğin adı ya da tam yolu
extract_backup()
{
    check_dependencies tar gzip
    resolve_backup "$1"

    GECICI_DIZIN="$(mktemp -d)" || error_exit "Geçici klasör oluşturulamadı"
    trap 'rm -rf "$GECICI_DIZIN"' EXIT

    if ! tar -xzf "$ARSIV" -C "$GECICI_DIZIN" 2>> "$LOG_DOSYASI"; then
        error_exit "Arşiv açılamadı: $ARSIV"
    fi
}

# Yedeğin bilgilerini ve içindeki dosyaları gösterir.
# $1: yedeğin adı ya da tam yolu
show_backup()
{
    check_dependencies tar gzip
    resolve_backup "$1"

    echo "Yedek: $ARSIV"
    echo
    tar -xzOf "$ARSIV" ./bilgi.txt | grep -v '^#' | tr -d '"'
    echo
    echo "İçindeki dosyalar:"
    tar -tzf "$ARSIV" | grep -v '/$' | sed 's|^\./|  |'
}

# Yedek klasöründeki tek bir yedeği siler, soru sormaz.
# Listede olmayan bir dosya yanlışlıkla silinmesin diye ad önce listede aranır.
# $1: yedeğin adı
remove_backup()
{
    if ! get_backups | grep -xF -- "$1" > /dev/null; then
        error_exit "Yedek klasöründe böyle bir yedek yok: $1"
    fi

    if ! rm -f "$YEDEK_DIZINI/$1" 2>> "$LOG_DOSYASI"; then
        error_exit "Yedek silinemedi: $1"
    fi
    log_message "BILGI" "Yedek silindi: $1"
    echo "Yedek silindi: $1"
}

# Verilen yedeği onay alarak siler. Bozuk arşivler de silinebilir.
# $1: yedeğin kısa kimliği (ID), "son" ya da adı
delete_backup()
{
    local ad

    locate_backup "$1"
    ad="$(basename "$ARSIV")"

    # Tam yolla başka bir klasördeki dosya verilmişse silinmez
    if ! [ "$ARSIV" -ef "$YEDEK_DIZINI/$ad" ]; then
        error_exit "Sadece yedek klasöründeki yedekler silinebilir: $YEDEK_DIZINI"
    fi

    if ! ask_confirmation "$ad kalıcı olarak silinsin mi?"; then
        echo "Silinmedi"
        return
    fi
    remove_backup "$ad"
}

# Bu makineye ait eski yedekleri siler, en yeni TUTULACAK_YEDEK tanesini bırakır.
clean_old_backups()
{
    local yedekler=()
    local yedek
    local silinen=0

    mapfile -t yedekler < <(get_backups | grep -F "_$(hostname)_")

    for yedek in "${yedekler[@]:$TUTULACAK_YEDEK}"; do
        if rm -f "$YEDEK_DIZINI/$yedek" 2>> "$LOG_DOSYASI"; then
            silinen=$((silinen + 1))
            log_message "BILGI" "Eski yedek silindi: $yedek"
        else
            log_message "UYARI" "Eski yedek silinemedi: $yedek"
        fi
    done

    echo "$silinen eski yedek silindi (en yeni $TUTULACAK_YEDEK yedek tutuluyor)"
}
