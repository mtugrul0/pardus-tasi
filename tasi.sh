#!/bin/bash

# ============================================================
# tasi.sh - Pardus Taşı ana betiği
# Linux ayarlarını ve paketlerini yedekleyip Pardus'a taşır.
# Bu dosya sadece parametreleri okur ve ilgili işi çağırır.
# ============================================================

# Sabitler:
ARAC_ADI="Pardus Taşı"
SURUM="v1.0"
KOMUT_ADI="pardus-tasi"   # kurulum.sh bu adla komut oluşturur

# Scriptlerin diskteki gerçek klasörü. Cron betiği başka bir klasörden
# çalıştırdığında da lib/ dosyalarının bulunabilmesi için gerekli.
SCRIPT_DIZINI="$(dirname "$(readlink -f "$0")")"

# shellcheck source=lib/ortak.sh
source "$SCRIPT_DIZINI/lib/ortak.sh"
# shellcheck source=lib/dagitim.sh
source "$SCRIPT_DIZINI/lib/dagitim.sh"
# shellcheck source=lib/yedek.sh
source "$SCRIPT_DIZINI/lib/yedek.sh"
# shellcheck source=lib/geri_yukle.sh
source "$SCRIPT_DIZINI/lib/geri_yukle.sh"
# shellcheck source=lib/uyumluluk.sh
source "$SCRIPT_DIZINI/lib/uyumluluk.sh"
# shellcheck source=lib/paket_kur.sh
source "$SCRIPT_DIZINI/lib/paket_kur.sh"
# shellcheck source=lib/rapor.sh
source "$SCRIPT_DIZINI/lib/rapor.sh"
# shellcheck source=lib/zamanla.sh
source "$SCRIPT_DIZINI/lib/zamanla.sh"
# shellcheck source=interface/tui.sh
source "$SCRIPT_DIZINI/interface/tui.sh"
# shellcheck source=interface/gui.sh
source "$SCRIPT_DIZINI/interface/gui.sh"

load_config

# Kullanım bilgisini ekrana basar
usage()
{
    cat << EOF
    $ARAC_ADI $SURUM
    Kullanım: $KOMUT_ADI [SEÇENEK]

    Arayüzler:
        --gui                 Grafik arayüzü açar
        --tui                 Terminal arayüzünü açar

    İşlemler:
        --yedekle             Yeni yedek alır
        --listele             Alınmış yedekleri listeler
        --icerik <YEDEK>      Yedeğin içindekileri gösterir
        --uyumluluk <YEDEK>   Paketlerin Pardus'ta karşılığını kontrol eder
        --geri-yukle <YEDEK> [--paketler-dahil]
                              Yedeği geri yükler, istenirse paketleri de kurar
        --sil <YEDEK>         Seçilen yedeği onay alarak siler
        --rapor               Yedek ve disk raporu üretir
        --cron-ekle <ZAMAN>   Otomatik yedeklemeyi zamanlar: gunluk, haftalik,
                              aylik ya da cron ifadesi, örnek: "0 20 * * 0"
        --cron-kaldir         Otomatik yedeklemeyi kaldırır
        --bilgi               Dağıtım ve paket yöneticisi bilgisini gösterir

        -h, --yardim          Bu yardım metnini gösterir

    <YEDEK>: --listele'deki ID (ilk 3 harfi yeter), en yenisi için "son",
             ya da yedeğin adı veya dosya yolu
EOF
}

main()
{
    log_message "BILGI" "Program başlatıldı: $*"

    case "$1" in
        -h | --yardim|"")
        usage
            ;;

        --bilgi)
        detect_distro
        echo "Dağıtım         : $DAGITIM_ADI"
        echo "Paket yöneticisi: $PAKET_YONETICISI"
            ;;

        --yedekle)
        create_backup
            ;;

        --listele)
        list_backups
            ;;

        --icerik)
        show_backup "$2"
            ;;

        --sil)
        delete_backup "$2"
            ;;

        --geri-yukle)
        restore_backup "$2" "$3"
            ;;

        --uyumluluk)
        show_compatibility "$2"
            ;;

        --rapor)
        create_report
            ;;

        --cron-ekle)
        add_cron "$2"
            ;;

        --cron-kaldir)
        remove_cron
            ;;

        --tui)
        run_tui
            ;;

        --gui)
        run_gui
            ;;

        *)
        error_exit "Bilinmeyen Seçenek '$1' (Kullanım için: $KOMUT_ADI --yardim)"
            ;;
    esac
}

# Betiğe gelen tüm parametreleri ana fonksiyona aktar
main "$@"
