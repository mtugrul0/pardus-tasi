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

# Verilen paketleri apt ile kurar. Çıktı log dosyasına yazılır.
# --no-remove: kurulum mevcut bir paketi silecekse apt işlemi yapmadan durur.
# $@: paket adları
apt_install()
{
    # Log dosyası kullanıcıya ait, yönlendirme bilerek yetkisiz yapılıyor
    run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove "$@" \
        < /dev/null >> "$LOG_DOSYASI" 2>&1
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

    echo "Paketler kuruluyor, bu birkaç dakika sürebilir..."
    if ! run_as_root apt-get update >> "$LOG_DOSYASI" 2>&1; then
        log_message "UYARI" "Depo bilgisi güncellenemedi, mevcut bilgiyle devam ediliyor"
    fi

    # Önce hepsi birden denenir. Biri sorunluysa apt hiçbirini kurmaz,
    # o zaman tek tek denenir ve kurulamayanlar ayrılır.
    if ! apt_install "${paketler[@]}"; then
        log_message "UYARI" "Toplu kurulum başarısız, paketler tek tek deneniyor"
        for paket in "${paketler[@]}"; do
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
        echo "Ayrıntı: $LOG_DOSYASI"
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
