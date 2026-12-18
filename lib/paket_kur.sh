# shellcheck shell=bash
# ============================================================
# lib/paket_kur.sh - Yedekteki paketlerin bu sisteme kurulması
# ============================================================

# Komutu yönetici yetkisiyle çalıştırır.
# Grafik arayüzde terminal olmadığı için parola SUDO_ASKPASS penceresiyle sorulur (sudo -A).
# $@: komut ve parametreleri
run_as_root()
{
    if [ "$ARAYUZ" = "gui" ]; then
        sudo -A "$@"
    else
        sudo "$@"
    fi
}

# apt'nin makinenin okuyabileceği durum satırlarını (APT::Status-Fd) "YÜZDE METİN" satırlarına çevirir.
# Gelen satırlar: dlstatus:3:42.5:...   (indirme, yüzde bütün indirmenin)
#                 pmstatus:valgrind:78.0:...  (kurulum, yüzde bütün kurulumun)
# İndirme sırasında geçen süreye bakarak kalan süreyi de tahmin eder.
parse_apt_status()
{
    local satir
    local tur
    local paket
    local yuzde
    local metin
    local saniye
    local baslangic=""
    # Paket adının yanında mimari olabilir (libfoo:amd64), o yüzden 3. grup isteğe bağlı
    local desen='^(dlstatus|pmstatus|pmerror):([^:]*)(:[a-z][^:]*)?:([0-9.]+):(.*)$'

    while IFS= read -r satir; do
        [[ "$satir" =~ $desen ]] || continue
        tur="${BASH_REMATCH[1]}"
        paket="${BASH_REMATCH[2]}"
        yuzde="${BASH_REMATCH[4]%%.*}"

        case "$tur" in
            dlstatus)
                [ -n "$baslangic" ] || baslangic="$SECONDS"
                metin="İndiriliyor"
                if [ "$yuzde" -ge 5 ]; then
                    saniye=$(( (SECONDS - baslangic) * (100 - yuzde) / yuzde ))
                    if [ "$saniye" -lt 60 ]; then
                        metin+=" (kalan süre: 1 dakikadan az)"
                    else
                        metin+=" (kalan süre: yaklaşık $(( (saniye + 30) / 60 )) dakika)"
                    fi
                fi
                ;;

            pmstatus)
                if [ "$paket" = "dpkg-exec" ]; then
                    metin="Kuruluyor"
                else
                    metin="Kuruluyor: $paket"
                fi
                ;;

            pmerror)
                log_message "UYARI" "apt hatası: $paket: ${BASH_REMATCH[5]}"
                continue
                ;;
        esac

        echo "$yuzde $metin"
    done
}

# apt'nin ilerlemesini gösterir: terminalde tek satırda, grafik arayüzde dolan bir çubukla.
# Girdi: apt'nin durum satırları. ILERLEME_ONEKI doluysa satırın başına eklenir (örnek: "[3/47] ").
show_apt_progress()
{
    local yuzde
    local metin

    # Pencere kapatılsa ya da terminal gitse bile okumaya devam edilmeli,
    # yoksa apt yazamaz ve kurulum yarıda kalır
    trap '' PIPE

    if [ "$ARAYUZ" = "gui" ]; then
        {
            while read -r yuzde metin; do
                # 100 gelirse zenity kapanır, o yüzden bitene kadar en fazla 99
                [ "$yuzde" -gt 99 ] && yuzde=99
                printf '%s\n# %s[ %%%s ] %s\n' "$yuzde" "${ILERLEME_ONEKI:-}" "$yuzde" "$metin"
            done < <(parse_apt_status)
            echo 100
        } 2> /dev/null | zenity --progress --auto-close --no-cancel --title "Paketler kuruluyor" \
                --text "Başlıyor..." --width 520 2> /dev/null
    elif [ -t 1 ]; then
        # \r satırın başına döner, \033[K satırın kalanını siler: hep aynı satır güncellenir
        while read -r yuzde metin; do
            printf '\r\033[K%s[ %%%3s ] %s' "${ILERLEME_ONEKI:-}" "$yuzde" "$metin"
        done < <(parse_apt_status)
        printf '\r\033[K'
    else
        # Çıktı dosyaya gidiyorsa ilerleme yazılmaz, yalnızca okunur
        parse_apt_status > /dev/null
    fi
}

# Verilen paketleri apt ile kurar ve ilerlemeyi gösterir.
# apt'nin kendi çıktısı APT_LOG dosyasına, durum satırları show_apt_progress'e gider.
# sudo 2'den büyük dosya tanımlayıcılarını kapattığı için durum satırları (3) yönetici
# kabuğunun içinde standart çıktıya, apt'nin normal çıktısı da standart hataya yönlendirilir.
# --no-remove: kurulum mevcut bir paketi silecekse apt işlemi yapmadan durur.
# $@: paket adları
apt_install()
{
    # APT_LOG kullanıcıya ait, yönlendirme bilerek yetkisiz yapılıyor
    run_as_root sh -c 'exec "$@" 3>&1 1>&2' sh \
        env DEBIAN_FRONTEND=noninteractive apt-get -o APT::Status-Fd=3 install -y --no-remove "$@" \
        < /dev/null 2>> "$APT_LOG" | show_apt_progress
    return "${PIPESTATUS[0]}"
}

# Kurulacak paketlerin bağımlılıklarla birlikte sayısını ve indirme boyutunu yazar.
# İkisi de yönetici yetkisi olmadan apt'nin benzetim kipiyle hesaplanır.
# $@: paket adları
print_install_summary()
{
    local toplam
    local boyut

    toplam="$(apt-get -s install --no-remove "$@" 2> /dev/null | grep -c '^Inst ')"
    boyut="$(apt-get --print-uris -qq install "$@" 2> /dev/null | awk '{ s += $3 } END { printf "%.0f", s / 1000000 }')"

    [ "${toplam:-0}" -gt 0 ] || return 0
    echo -n "Bağımlılıklarla birlikte $toplam paket kurulacak"
    if [ "${boyut:-0}" -gt 0 ]; then
        echo ", yaklaşık $boyut MB indirilecek"
    else
        echo
    fi
}

# Yedekteki apt paketlerinden bu sistemde eksik olanları kurar.
# check_packages'tan sonra çağrılmalı.
# $1: yedeğin açıldığı klasör
install_system_packages()
{
    local uyum="$1/uyum"
    local paketler=()
    local kurulamayan=()
    local paket
    local i

    # Kurulabilecekler: aynı adla olanlar + eşleme dosyasındaki yeni adlar
    cat "$uyum/var.txt" <(awk '{print $2}' "$uyum/eslesen.txt") | LC_ALL=C sort -u > "$uyum/kurulabilir.txt"
    # Bu sistemde zaten kurulu olanlar ("ii" ile başlayan satırlar)
    dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 == "ii" {print $2}' | LC_ALL=C sort -u > "$uyum/kurulu.txt"
    mapfile -t paketler < <(LC_ALL=C comm -23 "$uyum/kurulabilir.txt" "$uyum/kurulu.txt")

    if [ ${#paketler[@]} -eq 0 ]; then
        log_message "BILGI" "Kurulacak yeni paket yok"
        echo "Yedekteki paketlerin hepsi zaten kurulu"
        return
    fi

    echo "Kurulacak ${#paketler[@]} paket: ${paketler[*]}"
    if ! ask_confirmation "Paketler kurulsun mu?" "Kurulacak ${#paketler[@]} paket: ${paketler[*]:0:15}$([ ${#paketler[@]} -gt 15 ] && echo " ...")"; then
        log_message "BILGI" "Paket kurulumu kullanıcı tarafından iptal edildi"
        echo "Paket kurulumu atlandı"
        return
    fi

    check_dependencies sudo
    if ! run_as_root -v; then
        log_message "UYARI" "Yönetici yetkisi alınamadı, paketler kurulmadı"
        echo "Yönetici yetkisi alınamadı, paketler kurulmadı"
        return 1
    fi

    # apt'nin uzun çıktısı ana log'u doldurmasın diye ayrı dosyaya yazılır
    APT_LOG="$(dirname "$LOG_DOSYASI")/apt_$(date +%Y-%m-%d_%H%M%S).log"
    log_message "BILGI" "apt çıktısı: $APT_LOG"

    echo "Depo bilgisi güncelleniyor..."
    if ! run_as_root apt-get update >> "$APT_LOG" 2>&1; then
        log_message "UYARI" "Depo bilgisi güncellenemedi, mevcut bilgiyle devam ediliyor"
    fi
    print_install_summary "${paketler[@]}"

    # Önce hepsi birden denenir. Biri sorunluysa apt hiçbirini kurmaz,
    # o zaman tek tek denenir ve kurulamayanlar ayrılır.
    ILERLEME_ONEKI=""
    if ! apt_install "${paketler[@]}"; then
        log_message "UYARI" "Toplu kurulum başarısız, paketler tek tek deneniyor"
        echo "Toplu kurulum başarısız oldu, paketler tek tek deneniyor"
        for i in "${!paketler[@]}"; do
            paket="${paketler[$i]}"
            ILERLEME_ONEKI="[$((i + 1))/${#paketler[@]}] $paket "
            if ! apt_install "$paket"; then
                kurulamayan+=("$paket")
                log_message "UYARI" "Kurulamadı: $paket"
            fi
        done
    fi

    log_message "BILGI" "$((${#paketler[@]} - ${#kurulamayan[@]})) paket kuruldu, ${#kurulamayan[@]} paket kurulamadı"
    echo "$((${#paketler[@]} - ${#kurulamayan[@]})) paket kuruldu"
    if [ ${#kurulamayan[@]} -gt 0 ]; then
        echo "Kurulamayan paketler: ${kurulamayan[*]}"
        echo "Ayrıntı: $APT_LOG"
    fi
}

# Yedekteki Flatpak uygulamalarından eksik olanları kullanıcı için kurar (sudo gerekmez).
# $1: yedeğin açıldığı klasör
install_flatpak_apps()
{
    local liste="$1/paketler/flatpak.txt"
    local uygulamalar=()
    local uygulama
    local kurulan=0

    if [ ! -s "$liste" ]; then
        log_message "BILGI" "Yedekte Flatpak uygulaması yok, atlandı"
        return
    fi

    if ! command -v flatpak > /dev/null 2>&1; then
        log_message "UYARI" "flatpak kurulu değil, Flatpak uygulamaları atlandı"
        echo "Flatpak uygulamaları atlandı, önce şunu kurun: sudo apt install flatpak"
        return
    fi

    mapfile -t uygulamalar < <(grep -vxF -f <(flatpak list --app --columns=application 2>> "$LOG_DOSYASI") "$liste")
    if [ ${#uygulamalar[@]} -eq 0 ]; then
        echo "Flatpak uygulamalarının hepsi zaten kurulu"
        return
    fi

    echo "Kurulacak ${#uygulamalar[@]} Flatpak uygulaması: ${uygulamalar[*]}"
    if ! ask_confirmation "Flathub'dan indirilip kurulsun mu?" "Kurulacak ${#uygulamalar[@]} Flatpak uygulaması: ${uygulamalar[*]}"; then
        log_message "BILGI" "Flatpak kurulumu kullanıcı tarafından iptal edildi"
        echo "Flatpak kurulumu atlandı"
        return
    fi

    if ! flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo 2>> "$LOG_DOSYASI"; then
        log_message "UYARI" "Flathub deposu eklenemedi"
        echo "Flathub deposu eklenemedi, ayrıntı: $LOG_DOSYASI"
        return 1
    fi

    for uygulama in "${uygulamalar[@]}"; do
        echo "Kuruluyor: $uygulama"
        if flatpak install --user -y --noninteractive flathub "$uygulama" < /dev/null >> "$LOG_DOSYASI" 2>&1; then
            kurulan=$((kurulan + 1))
        else
            log_message "UYARI" "Flatpak kurulamadı: $uygulama"
            echo "Kurulamadı: $uygulama"
        fi
    done

    log_message "BILGI" "$kurulan Flatpak uygulaması kuruldu"
    echo "$kurulan Flatpak uygulaması kuruldu"
}
