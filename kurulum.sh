#!/bin/bash
# ============================================================
# kurulum.sh - Pardus Taşı kurulum betiği
# Eksik bağımlılıkları kurar, ayar dosyasını hazırlar,
# pardus-tasi komutunu ve uygulama menüsü kısayolunu ekler.
# Kullanım: ./kurulum.sh          (kurar)
#           ./kurulum.sh --kaldir (komutu ve kısayolu kaldırır)
# ============================================================

KAYNAK_DIZINI="$(dirname "$(readlink -f "$0")")"
# Komutun adı (tasi.sh'taki KOMUT_ADI ile aynı olmalı).
# Komut önce herkesin komut yolunda olan /usr/local/bin'e kurulur (sudo ister),
# olmazsa kullanıcının kendi klasörüne
KOMUT_ADI="pardus-tasi"
SISTEM_KOMUTU="/usr/local/bin/$KOMUT_ADI"
KOMUT_DOSYASI="$HOME/.local/bin/$KOMUT_ADI"
KISAYOL_DOSYASI="$HOME/.local/share/applications/pardus-tasi.desktop"
AYAR_DIZINI="$HOME/.config/pardus-tasi"

# Gerekli programlar ve onları içeren paketler: "program:paket"
BAGIMLILIKLAR=(tar:tar gzip:gzip whiptail:whiptail zenity:zenity dconf:dconf-cli crontab:cron)

# Hata mesajını yazıp kurulumu durdurur.
# $1: mesaj
fail()
{
    echo "Hata: $1" >&2
    exit 1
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

# Betiklere çalıştırma izni verir, örnek ayar dosyasını kopyalar.
prepare_files()
{
    if ! chmod +x "$KAYNAK_DIZINI/tasi.sh" "$KAYNAK_DIZINI/interface/sifre_sor.sh"; then
        fail "Çalıştırma izni verilemedi: $KAYNAK_DIZINI"
    fi
    echo "[2/5] Çalıştırma izinleri verildi"

    if [ -f "$AYAR_DIZINI/tasi.conf" ]; then
        echo "[3/5] Ayar dosyası zaten var, dokunulmadı: $AYAR_DIZINI/tasi.conf"
        return
    fi

    mkdir -p "$AYAR_DIZINI" || fail "Ayar klasörü oluşturulamadı: $AYAR_DIZINI"
    cp "$KAYNAK_DIZINI/tasi.conf.ornek" "$AYAR_DIZINI/tasi.conf" || fail "Ayar dosyası kopyalanamadı"
    echo "[3/5] Ayar dosyası oluşturuldu: $AYAR_DIZINI/tasi.conf"
}

# pardus-tasi komutunu ekler.
# /usr/local/bin zaten komut yolunda olduğu için komut açık terminallerde de hemen çalışır.
# Oraya yazılamazsa ~/.local/bin kullanılır, o zaman oturumu yeniden açmak gerekir.
add_command()
{
    # Aynı adda bizim olmayan bir dosya varsa üzerine yazılmaz
    if [ -e "$SISTEM_KOMUTU" ] && [ ! -L "$SISTEM_KOMUTU" ]; then
        echo "Uyarı: $SISTEM_KOMUTU başka bir programa ait, kullanıcı klasörüne kuruluyor"
    elif sudo ln -sf "$KAYNAK_DIZINI/tasi.sh" "$SISTEM_KOMUTU"; then
        echo "[4/5] '$KOMUT_ADI' komutu eklendi: $SISTEM_KOMUTU"
        return
    fi

    mkdir -p "$(dirname "$KOMUT_DOSYASI")" || fail "Klasör oluşturulamadı: $(dirname "$KOMUT_DOSYASI")"
    ln -sf "$KAYNAK_DIZINI/tasi.sh" "$KOMUT_DOSYASI" || fail "Komut eklenemedi: $KOMUT_DOSYASI"
    echo "[4/5] '$KOMUT_ADI' komutu eklendi: $KOMUT_DOSYASI"

    # ~/.local/bin PATH'te değilse yeni açılan oturumda eklenir (Debian'ın ~/.profile'ı)
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) echo "Not: '$KOMUT_ADI' komutu için oturumu kapatıp açın ya da: source ~/.profile" ;;
    esac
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
Exec="$KAYNAK_DIZINI/tasi.sh" --gui
Icon=drive-harddisk
Terminal=false
Categories=Utility;
EOF
    then
        fail "Uygulama menüsü kısayolu yazılamadı: $KISAYOL_DOSYASI"
    fi

    echo "[5/5] Uygulama menüsüne 'Pardus Taşı' kısayolu eklendi"
}

# Kurulumun eklediği komutu, kısayolu ve otomatik yedeklemeyi kaldırır.
# Yedeklere, ayar dosyasına ve kurulan paketlere dokunmaz.
uninstall()
{
    "$KAYNAK_DIZINI/tasi.sh" --cron-kaldir

    # Sadece bizim kurduğumuz bağlantı silinir
    if [ -L "$SISTEM_KOMUTU" ] && [ "$(readlink -f "$SISTEM_KOMUTU")" = "$KAYNAK_DIZINI/tasi.sh" ]; then
        sudo rm -f "$SISTEM_KOMUTU" || fail "Silinemedi: $SISTEM_KOMUTU"
    fi
    rm -f "$KOMUT_DOSYASI" "$KISAYOL_DOSYASI" || fail "Kısayollar silinemedi"
    echo "Pardus Taşı kısayolları kaldırıldı."
    echo "Yedekler ve ayar dosyası silinmedi: $AYAR_DIZINI"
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

    echo "Pardus Taşı kuruluyor: $KAYNAK_DIZINI"
    install_dependencies
    prepare_files
    add_command
    add_shortcut

    echo
    echo "Kurulum tamamlandı. Başlatmak için:"
    echo "  $KOMUT_ADI --gui    (grafik arayüz, uygulama menüsünde de var)"
    echo "  $KOMUT_ADI --tui    (terminal arayüzü)"
    echo "  $KOMUT_ADI --yardim (komut satırı seçenekleri)"
}

main "$@"
