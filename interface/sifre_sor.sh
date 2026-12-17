#!/bin/bash
# ============================================================
# interface/sifre_sor.sh - Grafik arayüzde sudo parolasını sorar
# sudo -A bu betiği çalıştırır ve yazdırdığı parolayı kullanır.
# Parola hiçbir yere kaydedilmez.
# ============================================================

zenity --password --title "Pardus Taşı - yönetici parolası" 2> /dev/null
