#!/bin/bash

# ============================================================
# tasi.sh - Pardus Taşı ana betiği
# Linux ayarlarını ve paketlerini yedekleyip Pardus'a taşır.
# Bu dosya sadece parametreleri okur ve ilgili işi çağırır.
# ============================================================

# Sabitler:
ARAC_ADI="Pardus Taşı"
SURUM="v0.1"

# Kullanım bilgisini ekrana basar
usage()
{
    cat << EOF
    $ARAC_ADI $SURUM
    Kullanım: ./tasi.sh [SEÇENEK]

    Arayüzler:
        --gui                 Grafik arayüzü açar
        --tui                 Terminal arayüzünü açar

    İşlemler:
        --yedekle             Yeni yedek alır
        --listele             Alınmış yedekleri listeler
        --icerik <DOSYA>      Yedeğin içindekileri gösterir
        --uyumluluk <DOSYA>   Paketlerin Pardus'ta karşılığını kontrol eder
        --geri-yukle <DOSYA>  Yedeği geri yükler
        --temizle             Eski yedekleri siler
        --rapor               Yedek ve disk raporu üretir
        --cron-ekle "ZAMAN"   Otomatik yedeklemeyi zamanlar
        --cron-kaldir         Otomatik yedeklemeyi kaldırır

        -h, --yardim          Bu yardım metnini gösterir
EOF
}

main()
{
    case "$1" in
        -h | --yardim|"")
            usage
            ;;

        --gui|--tui|--yedekle|--listele|--icerik|--uyumluluk| \
        --geri-yukle|--temizle|--rapor|--cron-ekle|--cron-kaldir)

        echo "'$1' özelliği henüz eklenmedi."
            ;;

        *)
        echo "Hata: bilinmeyen seçenek '$1'" >&2
        echo "Kullanım için: ./tasi.sh --yardim" >&2
        exit 1
            ;;
    esac
}

# Betiğe gelen tüm parametreleri ana fonksiyona aktar
main "$@"
