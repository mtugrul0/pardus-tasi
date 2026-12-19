#!/bin/bash
# ============================================================
# kurulum.sh - Pardus Taşı kurulum betiği
# Eksik bağımlılıkları kurar, programı /opt/pardus-tasi'ye kopyalar,
# ayar dosyasını hazırlar, pardus-tasi komutunu ve uygulama menüsü kısayolunu ekler.
# Kurulumdan sonra indirilen klasör silinebilir.
# Kullanım: ./kurulum.sh          (kurar ya da günceller)
#           ./kurulum.sh --kaldir (programı, komutu ve kısayolu kaldırır)
# ============================================================

KAYNAK_DIZINI="$(dirname "$(readlink -f "$0")")"

# Komutun adı (tasi.sh'taki KOMUT_ADI ile aynı olmalı)
KOMUT_ADI="pardus-tasi"

# Program önce bütün sisteme kurulur (sudo ister): paket yöneticisi dışından
# kurulan programlar /opt'a, komutları /usr/local/bin'e konur.
# Yönetici yetkisi yoksa kullanıcının kendi klasörlerine kurulur.
SISTEM_PROGRAM_DIZINI="/opt/pardus-tasi"
SISTEM_KOMUTU="/usr/local/bin/$KOMUT_ADI"
KULLANICI_PROGRAM_DIZINI="$HOME/.local/lib/pardus-tasi"
KULLANICI_KOMUTU="$HOME/.local/bin/$KOMUT_ADI"

KISAYOL_DOSYASI="$HOME/.local/share/applications/pardus-tasi.desktop"
AYAR_DIZINI="$HOME/.config/pardus-tasi"

# Kopyalanacak dosya ve klasörler (kurulum.sh da kopyalanır, --kaldir için)
PROGRAM_DOSYALARI=(tasi.sh kurulum.sh lib interface data tasi.conf.ornek LICENSE.md)

# Gerekli programlar ve onları içeren paketler: "program:paket"
BAGIMLILIKLAR=(tar:tar gzip:gzip whiptail:whiptail zenity:zenity dconf:dconf-cli crontab:cron)

# choose_location bunları doldurur
PROGRAM_DIZINI=""
KOMUT_DOSYASI=""
SISTEME_KUR=0

# Hata mesajını yazıp kurulumu durdurur.
# $1: mesaj
fail()
{
    echo "Hata: $1" >&2
    exit 1
}

# Komutu kurulum yerine yazabilecek yetkiyle çalıştırır: sisteme kuruluyorsa sudo ile.
# $@: komut ve parametreleri
run_in_place()
{
    if [ "$SISTEME_KUR" -eq 1 ]; then
        sudo "$@"
    else
        "$@"
    fi
}

# Verilen yol bizim kurduğumuz komut bağlantısı mı? (tasi.sh'ı gösteren sembolik bağlantı)
# $1: yol
is_our_command()
{
    [ -L "$1" ] && [[ "$(readlink "$1")" == */tasi.sh ]]
}

# Eksik programların paketlerini bulur ve apt ile kurar.
install_dependencies()
{
    local eksikler=()
    local cift
    local cevap

    for cift in "${BAGIMLILIKLAR[@]}"; do
        if ! command -v "${cift%%:*}" > /dev/null 2>&1; then
            eksikler+=("${cift#*:}")
        fi
    done

    # Flatpak isteğe bağlı: sadece Flatpak uygulamalarını taşımak için gerekir
    if ! command -v flatpak > /dev/null 2>&1; then
        read -r -p "Flatpak uygulamalarını da taşımak için flatpak kurulsun mu? [e/H] " cevap
        if [[ "$cevap" =~ ^([eE]|[eE][vV][eE][tT])$ ]]; then
            eksikler+=(flatpak)
        fi
    fi

    if [ ${#eksikler[@]} -eq 0 ]; then
        echo "[1/5] Bağımlılıklar zaten kurulu"
        return
    fi

    echo "[1/5] Kurulacak paketler: ${eksikler[*]} (yönetici parolası istenebilir)"
    command -v sudo > /dev/null 2>&1 || fail "sudo bulunamadı, paketleri kurun: apt install ${eksikler[*]}"

    if ! sudo apt-get update; then
        echo "Uyarı: depo bilgisi güncellenemedi, mevcut bilgiyle devam ediliyor"
    fi
    if ! sudo apt-get install -y "${eksikler[@]}"; then
        fail "Paketler kurulamadı: ${eksikler[*]}"
    fi
}

# Programın nereye kurulacağına karar verir.
# Yönetici yetkisi alınabilirse /opt ve /usr/local/bin, alınamazsa kullanıcının klasörleri.
choose_location()
{
    if [ -e "$SISTEM_KOMUTU" ] && ! is_our_command "$SISTEM_KOMUTU"; then
        echo "Uyarı: $SISTEM_KOMUTU başka bir programa ait, kullanıcı klasörüne kuruluyor"
    elif command -v sudo > /dev/null 2>&1 && sudo -v; then
        SISTEME_KUR=1
        PROGRAM_DIZINI="$SISTEM_PROGRAM_DIZINI"
        KOMUT_DOSYASI="$SISTEM_KOMUTU"
        return
    else
        echo "Uyarı: yönetici yetkisi alınamadı, kullanıcı klasörüne kuruluyor"
    fi

    PROGRAM_DIZINI="$KULLANICI_PROGRAM_DIZINI"
    KOMUT_DOSYASI="$KULLANICI_KOMUTU"
}

# Program dosyalarını kurulum klasörüne kopyalar. Eski sürüm varsa yenisiyle değiştirilir.
copy_program()
{
    local kaynaklar=()
    local dosya

    if [ "$KAYNAK_DIZINI" = "$PROGRAM_DIZINI" ]; then
        echo "[2/5] Program zaten kurulu klasörden çalıştırılıyor, kopyalanmadı"
        return
    fi

    for dosya in "${PROGRAM_DOSYALARI[@]}"; do
        [ -e "$KAYNAK_DIZINI/$dosya" ] || fail "Eksik dosya: $KAYNAK_DIZINI/$dosya"
        kaynaklar+=("$KAYNAK_DIZINI/$dosya")
    done

    # Eski sürüm silinir. Yanlış bir klasörü silmemek için içinde tasi.sh olmalı.
    if [ -e "$PROGRAM_DIZINI" ]; then
        [ -f "$PROGRAM_DIZINI/tasi.sh" ] || fail "$PROGRAM_DIZINI zaten var ve Pardus Taşı'ya ait değil"
        run_in_place rm -rf "$PROGRAM_DIZINI" || fail "Eski sürüm silinemedi: $PROGRAM_DIZINI"
    fi

    run_in_place mkdir -p "$PROGRAM_DIZINI" || fail "Klasör oluşturulamadı: $PROGRAM_DIZINI"
    run_in_place cp -r "${kaynaklar[@]}" "$PROGRAM_DIZINI/" || fail "Dosyalar kopyalanamadı: $PROGRAM_DIZINI"

    # Herkes okuyabilsin, betikler çalıştırılabilsin
    if ! run_in_place chmod -R u=rwX,go=rX "$PROGRAM_DIZINI" \
        || ! run_in_place chmod 755 "$PROGRAM_DIZINI/tasi.sh" "$PROGRAM_DIZINI/kurulum.sh" \
            "$PROGRAM_DIZINI/interface/sifre_sor.sh"; then
        fail "İzinler verilemedi: $PROGRAM_DIZINI"
    fi

    echo "[2/5] Program kopyalandı: $PROGRAM_DIZINI"
}

# Örnek ayar dosyasını kullanıcının ayar klasörüne kopyalar (varsa dokunmaz).
prepare_config()
{
    if [ -f "$AYAR_DIZINI/tasi.conf" ]; then
        echo "[3/5] Ayar dosyası zaten var, dokunulmadı: $AYAR_DIZINI/tasi.conf"
        return
    fi

    mkdir -p "$AYAR_DIZINI" || fail "Ayar klasörü oluşturulamadı: $AYAR_DIZINI"
    cp "$PROGRAM_DIZINI/tasi.conf.ornek" "$AYAR_DIZINI/tasi.conf" || fail "Ayar dosyası kopyalanamadı"
    echo "[3/5] Ayar dosyası oluşturuldu: $AYAR_DIZINI/tasi.conf"
}

# pardus-tasi komutunu kurulan programa bağlar.
# /usr/local/bin zaten komut yolunda olduğu için komut açık terminallerde de hemen çalışır.
add_command()
{
    run_in_place mkdir -p "$(dirname "$KOMUT_DOSYASI")" || fail "Klasör oluşturulamadı: $(dirname "$KOMUT_DOSYASI")"
    run_in_place ln -sfn "$PROGRAM_DIZINI/tasi.sh" "$KOMUT_DOSYASI" || fail "Komut eklenemedi: $KOMUT_DOSYASI"
    echo "[4/5] '$KOMUT_ADI' komutu eklendi: $KOMUT_DOSYASI"

    # Eski bir kurulumdan kalan ~/.local/bin bağlantısı komut yolunda önce geldiği için
    # yenisini gölgeler, o yüzden silinir
    if [ "$SISTEME_KUR" -eq 1 ] && is_our_command "$KULLANICI_KOMUTU"; then
        rm -f "$KULLANICI_KOMUTU"
    fi

    # ~/.local/bin PATH'te değilse yeni açılan oturumda eklenir (Debian'ın ~/.profile'ı)
    if [ "$SISTEME_KUR" -eq 0 ]; then
        case ":$PATH:" in
            *":$HOME/.local/bin:"*) ;;
            *) echo "Not: '$KOMUT_ADI' komutu için oturumu kapatıp açın ya da: source ~/.profile" ;;
        esac
    fi
}

# Uygulama menüsüne Pardus Taşı kısayolunu ekler (tıklayınca grafik arayüz açılır).
add_shortcut()
{
    mkdir -p "$(dirname "$KISAYOL_DOSYASI")" || fail "Klasör oluşturulamadı: $(dirname "$KISAYOL_DOSYASI")"

    if ! cat > "$KISAYOL_DOSYASI" << EOF
[Desktop Entry]
Type=Application
Name=Pardus Taşı
Comment=Paketleri ve ayarları yedekleyip Pardus'a taşır
Exec="$PROGRAM_DIZINI/tasi.sh" --gui
Icon=drive-harddisk
Terminal=false
Categories=Utility;
EOF
    then
        fail "Uygulama menüsü kısayolu yazılamadı: $KISAYOL_DOSYASI"
    fi

    echo "[5/5] Uygulama menüsüne 'Pardus Taşı' kısayolu eklendi"
}

# Otomatik yedekleme başka bir klasördeki tasi.sh'ı çalıştırıyorsa
# aynı zamanlamayla kurulan programa yönlendirir.
update_cron()
{
    local satir
    local zaman

    satir="$(crontab -l 2> /dev/null | grep -F "# pardus-tasi" | head -n 1)"
    if [ -z "$satir" ] || [[ "$satir" == *"$PROGRAM_DIZINI/tasi.sh"* ]]; then
        return
    fi

    zaman="$(echo "$satir" | awk '{ print $1, $2, $3, $4, $5 }')"
    if "$PROGRAM_DIZINI/tasi.sh" --cron-ekle "$zaman" > /dev/null; then
        echo "Otomatik yedekleme kurulan programa yönlendirildi ($zaman)"
    else
        echo "Uyarı: otomatik yedekleme güncellenemedi, yeniden ekleyin: $KOMUT_ADI --cron-ekle"
    fi
}

# Kurulumun eklediği programı, komutu, kısayolu ve otomatik yedeklemeyi kaldırır.
# Yedeklere, raporlara, ayar dosyasına ve kurulan paketlere dokunmaz.
uninstall()
{
    local dizin

    # Otomatik görev kurulu programla kaldırılır, o yoksa bu klasördekiyle
    for dizin in "$SISTEM_PROGRAM_DIZINI" "$KULLANICI_PROGRAM_DIZINI" "$KAYNAK_DIZINI"; do
        if [ -x "$dizin/tasi.sh" ]; then
            "$dizin/tasi.sh" --cron-kaldir
            break
        fi
    done

    # Sadece bizim kurduklarımız silinir
    if is_our_command "$SISTEM_KOMUTU"; then
        sudo rm -f "$SISTEM_KOMUTU" || fail "Silinemedi: $SISTEM_KOMUTU"
    fi
    if [ -f "$SISTEM_PROGRAM_DIZINI/tasi.sh" ]; then
        sudo rm -rf "$SISTEM_PROGRAM_DIZINI" || fail "Silinemedi: $SISTEM_PROGRAM_DIZINI"
    fi
    if is_our_command "$KULLANICI_KOMUTU"; then
        rm -f "$KULLANICI_KOMUTU" || fail "Silinemedi: $KULLANICI_KOMUTU"
    fi
    if [ -f "$KULLANICI_PROGRAM_DIZINI/tasi.sh" ]; then
        rm -rf "$KULLANICI_PROGRAM_DIZINI" || fail "Silinemedi: $KULLANICI_PROGRAM_DIZINI"
    fi
    rm -f "$KISAYOL_DOSYASI" || fail "Silinemedi: $KISAYOL_DOSYASI"

    echo "Pardus Taşı kaldırıldı."
    echo "Yedekler, raporlar ve ayar dosyası silinmedi: $AYAR_DIZINI"
}

main()
{
    if [ "$(id -u)" -eq 0 ]; then
        fail "Kurulumu sudo ile çalıştırmayın, gerektiğinde parola sorulur"
    fi

    case "$1" in
        --kaldir)
            uninstall
            return
            ;;

        "")
            ;;

        *)
            fail "Bilinmeyen seçenek '$1' (Kullanım: ./kurulum.sh [--kaldir])"
            ;;
    esac

    if ! command -v apt-get > /dev/null 2>&1; then
        fail "Bu kurulum betiği apt kullanan sistemler içindir (Pardus, Debian, Ubuntu)"
    fi

    echo "Pardus Taşı kuruluyor"
    install_dependencies
    choose_location
    copy_program
    prepare_config
    add_command
    add_shortcut
    update_cron

    echo
    echo "Kurulum tamamlandı. Başlatmak için:"
    echo "  $KOMUT_ADI --gui    (grafik arayüz, uygulama menüsünde de var)"
    echo "  $KOMUT_ADI --tui    (terminal arayüzü)"
    echo "  $KOMUT_ADI --yardim (komut satırı seçenekleri)"
    echo
    echo "İndirdiğiniz klasörü artık silebilirsiniz."
    echo "Güncellemek için yeni sürümde ./kurulum.sh'ı yeniden çalıştırın."
    echo "Kaldırmak için: $PROGRAM_DIZINI/kurulum.sh --kaldir"
}

main "$@"
