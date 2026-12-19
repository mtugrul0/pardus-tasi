# shellcheck shell=bash
# ============================================================
# interface/tui.sh - whiptail ile terminal arayüzü
# İşi yapan kod lib/ altındadır, burası sadece onları çağırır.
# ============================================================

TUI_BASLIK="$ARAC_ADI"

# Verilen komutu çalıştırır ve çıktısını kaydırılabilir bir pencerede gösterir.
# Komut alt kabukta çalışır: hata olursa error_exit sadece onu kapatır, menü açık kalır.
# $1: pencere başlığı
# $2...: çalıştırılacak fonksiyon ve parametreleri
tui_run()
{
    local baslik="$1"
    local cikti

    shift
    cikti="$(mktemp)" || return 1

    ("$@") > "$cikti" 2>&1 < /dev/null

    whiptail --title "$baslik" --ok-button "Tamam" --scrolltext --textbox "$cikti" 22 78
    rm -f "$cikti"
}

# Yedeklerden birini seçtirir ve adını yazar. Yedek yoksa ya da vazgeçilirse 1 döner.
tui_select_backup()
{
    local secenekler=()
    local kimlik
    local boyut
    local yedek
    local secim

    # whiptail menüsü "etiket açıklama" çiftleri ister: kimlik ile boyut ve ad
    while IFS=$'\t' read -r kimlik boyut yedek; do
        secenekler+=("$kimlik" "$(printf '%-6s %s' "$boyut" "$yedek")")
    done < <(get_backup_rows)

    if [ ${#secenekler[@]} -eq 0 ]; then
        whiptail --title "$TUI_BASLIK" --ok-button "Tamam" --msgbox "Henüz yedek yok. Önce 'Yedek al' ile bir yedek oluşturun." 8 60
        return 1
    fi

    secim="$(whiptail --title "$TUI_BASLIK" --ok-button "Seç" --cancel-button "Geri" \
        --menu "Bir yedek seçin:" 20 84 10 "${secenekler[@]}" 3>&1 1>&2 2>&3)" || return 1

    # Seçim kimlik olarak gelir, geri kalan kod yedeğin adını kullanır
    find_backup_by_id "$secim"
}

# Seçilen yedeği geri yükler. Paket kurulumu sudo parolası ve onay istediği için
# bu adım pencere dışında, normal terminalde çalışır.
tui_restore()
{
    local yedek
    local secenek=""

    yedek="$(tui_select_backup)" || return

    if ! whiptail --title "Geri yükle" --yes-button "Evet" --no-button "Hayır" --yesno \
        "$yedek geri yüklensin mi?\n\nÜzerine yazılan dosyaların eski hali saklanır." 10 78; then
        return
    fi

    if whiptail --title "Geri yükle" --yes-button "Evet" --no-button "Hayır" --defaultno --yesno \
        "Yedekteki eksik paketler de kurulsun mu?\n\nYönetici (sudo) parolası istenir." 10 78; then
        secenek="--paketler-dahil"
    fi

    clear
    (restore_backup "$yedek" "$secenek")
    echo
    read -r -p "Ana menüye dönmek için Enter'a basın " _
}

# Otomatik rapor ve yedeklemeyi hazır bir zamanlamayla ya da cron ifadesiyle ekler, ya da kaldırır.
tui_cron()
{
    local secim
    local zaman

    secim="$(whiptail --title "Otomatik yedekleme" --ok-button "Seç" --cancel-button "Geri" \
        --menu "Şu an: $(describe_cron)\n\nOtomatik yedekleme ne zaman yapılsın?" 16 70 5 \
        "gunluk" "Her gün, 20.00" \
        "haftalik" "Her pazar, 20.00" \
        "aylik" "Her ayın 1'i, 20.00" \
        "ozel" "Kendi zamanımı yazacağım (cron ifadesi)" \
        "kaldir" "Otomatik yedeklemeyi kaldır" 3>&1 1>&2 2>&3)" || return

    case "$secim" in
        ozel)
            zaman="$(whiptail --title "Otomatik yedekleme" --ok-button "Tamam" --cancel-button "Geri" \
                --inputbox "Zaman (dakika saat gün ay haftanın-günü)\nÖrnek: 0 20 * * 0 = her pazar 20:00" \
                10 70 "0 20 * * 0" 3>&1 1>&2 2>&3)" || return
            tui_run "Otomatik yedekleme" add_cron "$zaman"
            ;;

        kaldir)
            tui_run "Otomatik yedekleme" remove_cron
            ;;

        *)
            tui_run "Otomatik yedekleme" add_cron "$secim"
            ;;
    esac
}

# Ana menüyü gösterir, "Çıkış" seçilene kadar döngüde kalır.
run_tui()
{
    local secim
    local yedek

    check_dependencies whiptail
    log_message "BILGI" "Terminal arayüzü açıldı"

    while true; do
        secim="$(whiptail --title "$TUI_BASLIK" --ok-button "Seç" --cancel-button "Çıkış" \
            --menu "Ne yapmak istersiniz?" 18 70 8 \
            "1" "Yedek al" \
            "2" "Yedekleri listele" \
            "3" "Yedeğin içeriğini göster" \
            "4" "Pardus uyumluluğunu kontrol et" \
            "5" "Yedeği geri yükle" \
            "6" "Rapor oluştur" \
            "7" "Yedek sil" \
            "8" "Otomatik yedekleme (cron)" 3>&1 1>&2 2>&3)" || break

        case "$secim" in
            1)
                whiptail --title "$TUI_BASLIK" --infobox "Yedek alınıyor, lütfen bekleyin..." 7 50
                tui_run "Yedek al" create_backup
                ;;

            2)
                tui_run "Yedekler" list_backups
                ;;

            3)
                yedek="$(tui_select_backup)" && tui_run "Yedeğin içeriği" show_backup "$yedek"
                ;;

            4)
                yedek="$(tui_select_backup)" || continue
                whiptail --title "$TUI_BASLIK" --infobox "Paketler depolarda aranıyor..." 7 50
                tui_run "Pardus uyumluluğu" show_compatibility "$yedek"
                ;;

            5)
                tui_restore
                ;;

            6)
                tui_run "Rapor" create_report
                ;;

            7)
                yedek="$(tui_select_backup)" || continue
                if whiptail --title "Yedek sil" --yes-button "Evet" --no-button "Hayır" --defaultno --yesno \
                    "$yedek kalıcı olarak silinsin mi?" 9 78; then
                    tui_run "Yedek sil" remove_backup "$yedek"
                fi
                ;;

            8)
                tui_cron
                ;;
        esac
    done

    clear
    log_message "BILGI" "Terminal arayüzü kapatıldı"
}
