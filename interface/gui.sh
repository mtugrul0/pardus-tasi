# shellcheck shell=bash
# ============================================================
# interface/gui.sh - Zenity ile grafik arayüz
# İşi yapan kod lib/ altındadır, burası sadece onları çağırır.
# ============================================================

GUI_BASLIK="$ARAC_ADI"

# Bir dosyanın içeriğini kaydırılabilir bir pencerede gösterir.
# $1: pencere başlığı
# $2: dosya
gui_show()
{
    zenity --text-info --title "$1" --filename "$2" --font "Monospace 10" \
        --ok-label "Tamam" --width 780 --height 520 2> /dev/null
}

# Verilen komutu çalıştırır, sürerken hareketli bir ilerleme çubuğu, bitince çıktısını gösterir.
# Komut alt kabukta çalışır: hata olursa error_exit sadece onu kapatır, menü açık kalır.
# $1: pencere başlığı
# $2: komut sürerken gösterilecek mesaj
# $3...: çalıştırılacak fonksiyon ve parametreleri
gui_run()
{
    local baslik="$1"
    local mesaj="$2"
    local cikti

    shift 2
    cikti="$(mktemp)" || return 1

    # Komutun çıktısı dosyaya gider, boru boş kalır. Komut bitince boru kapanır,
    # zenity bunu %100 sayar ve --auto-close ile pencereyi kapatır.
    ("$@" > "$cikti" 2>&1 < /dev/null) \
        | zenity --progress --pulsate --auto-close --no-cancel \
            --title "$baslik" --text "$mesaj" --width 420 2> /dev/null

    gui_show "$baslik" "$cikti"
    rm -f "$cikti"
}

# Yedeklerden birini seçtirir ve adını yazar. Yedek yoksa ya da vazgeçilirse 1 döner.
gui_select_backup()
{
    local satirlar=()
    local kimlik
    local boyut
    local yedek
    local secim

    # Her satır üç sütun: kimlik, boyut, yedeğin adı
    while IFS=$'\t' read -r kimlik boyut yedek; do
        satirlar+=("$kimlik" "$boyut" "$yedek")
    done < <(get_backup_rows)

    if [ ${#satirlar[@]} -eq 0 ]; then
        zenity --info --title "$GUI_BASLIK" --width 380 \
            --text "Henüz yedek yok. Önce 'Yedek al' ile bir yedek oluşturun." 2> /dev/null
        return 1
    fi

    # --print-column 3: seçilen satırın kimliği değil adı döner
    secim="$(zenity --list --title "$GUI_BASLIK" --text "Bir yedek seçin:" \
        --column "ID" --column "Boyut" --column "Yedek" --print-column 3 --ok-label "Seç" --cancel-label "Geri" \
        --width 700 --height 400 "${satirlar[@]}" 2> /dev/null)" || return 1

    [ -n "$secim" ] || return 1
    echo "$secim"
}

# Seçilen yedeği geri yükler, istenirse eksik paketleri de kurar.
gui_restore()
{
    local yedek
    local secenek=""

    yedek="$(gui_select_backup)" || return

    if ! zenity --question --title "Geri yükle" --width 460 --ok-label "Evet" --cancel-label "Hayır" \
        --text "$yedek geri yüklensin mi?\n\nÜzerine yazılan dosyaların eski hali saklanır." 2> /dev/null; then
        return
    fi

    if zenity --question --title "Geri yükle" --width 460 --ok-label "Evet" --cancel-label "Hayır" \
        --default-cancel --text "Yedekteki eksik paketler de kurulsun mu?\n\nYönetici parolası istenir." 2> /dev/null; then
        secenek="--paketler-dahil"
    fi

    gui_run "Geri yükle" "Geri yükleniyor, lütfen bekleyin..." restore_backup "$yedek" "$secenek"
}

# Otomatik rapor ve yedeklemeyi hazır bir zamanlamayla ya da cron ifadesiyle ekler, ya da kaldırır.
gui_cron()
{
    local secim
    local zaman

    secim="$(zenity --list --title "Otomatik yedekleme" \
        --text "Şu an: $(describe_cron)\n\nOtomatik yedekleme ne zaman yapılsın?" \
        --column "No" --column "İşlem" --hide-column 1 --hide-header \
        --ok-label "Seç" --cancel-label "Geri" --width 440 --height 340 \
        "gunluk" "Her gün, 20.00" \
        "haftalik" "Her pazar, 20.00" \
        "aylik" "Her ayın 1'i, 20.00" \
        "ozel" "Kendi zamanımı yazacağım (cron ifadesi)" \
        "kaldir" "Otomatik yedeklemeyi kaldır" 2> /dev/null)" || return

    case "$secim" in
        "")
            return
            ;;

        ozel)
            zaman="$(zenity --entry --title "Otomatik yedekleme" --width 420 \
                --ok-label "Tamam" --cancel-label "Geri" --entry-text "0 20 * * 0" \
                --text "Zaman (dakika saat gün ay haftanın-günü)\nÖrnek: 0 20 * * 0 = her pazar 20:00" 2> /dev/null)" || return
            gui_run "Otomatik yedekleme" "Kaydediliyor..." add_cron "$zaman"
            ;;

        kaldir)
            gui_run "Otomatik yedekleme" "Kaldırılıyor..." remove_cron
            ;;

        *)
            gui_run "Otomatik yedekleme" "Kaydediliyor..." add_cron "$secim"
            ;;
    esac
}

# Ana pencereyi gösterir, "Çıkış" seçilene kadar döngüde kalır.
run_gui()
{
    local secim
    local yedek

    if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
        error_exit "Grafik ortam bulunamadı, terminal arayüzü için: $KOMUT_ADI --tui"
    fi
    check_dependencies zenity

    # Onay soruları pencereyle sorulsun, sudo parolası da pencereyle istensin.
    # ARAYUZ'u lib/ortak.sh ve lib/paket_kur.sh okur.
    # shellcheck disable=SC2034
    ARAYUZ="gui"
    export SUDO_ASKPASS="$SCRIPT_DIZINI/interface/sifre_sor.sh"
    log_message "BILGI" "Grafik arayüz açıldı"

    while true; do
        secim="$(zenity --list --title "$GUI_BASLIK" --text "Ne yapmak istersiniz?" \
            --column "No" --column "İşlem" --hide-column 1 --hide-header \
            --ok-label "Seç" --cancel-label "Çıkış" --width 420 --height 440 \
            "1" "Yedek al" \
            "2" "Yedekleri listele" \
            "3" "Yedeğin içeriğini göster" \
            "4" "Pardus uyumluluğunu kontrol et" \
            "5" "Yedeği geri yükle" \
            "6" "Rapor oluştur" \
            "7" "Yedek sil" \
            "8" "Otomatik yedekleme (cron)" 2> /dev/null)" || break

        case "$secim" in
            1)
                gui_run "Yedek al" "Yedek alınıyor, lütfen bekleyin..." create_backup
                ;;

            2)
                gui_run "Yedekler" "Yedekler okunuyor..." list_backups
                ;;

            3)
                yedek="$(gui_select_backup)" && gui_run "Yedeğin içeriği" "Yedek okunuyor..." show_backup "$yedek"
                ;;

            4)
                yedek="$(gui_select_backup)" \
                    && gui_run "Pardus uyumluluğu" "Paketler depolarda aranıyor..." show_compatibility "$yedek"
                ;;

            5)
                gui_restore
                ;;

            6)
                gui_run "Rapor" "Rapor hazırlanıyor..." create_report
                ;;

            7)
                yedek="$(gui_select_backup)" || continue
                if zenity --question --title "Yedek sil" --width 460 --ok-label "Evet" --cancel-label "Hayır" \
                    --default-cancel --text "$yedek kalıcı olarak silinsin mi?" 2> /dev/null; then
                    gui_run "Yedek sil" "Yedek siliniyor..." remove_backup "$yedek"
                fi
                ;;

            8)
                gui_cron
                ;;
        esac
    done

    log_message "BILGI" "Grafik arayüz kapatıldı"
}
