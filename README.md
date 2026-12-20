# Pardus Taşı

Linux sistemindeki paket listesini, ayar dosyalarını ve masaüstü ayarlarını tek bir
arşive yedekleyip yeni bir Pardus kurulumuna geri yükleyen Bash aracı.

BLM0365 Linux Araçları ve Kabuk Programlama dersi dönem projesi, modül 3.3 (Yedekleme ve Geri Yükleme Aracı).

## Tanıtım videosu

Tanıtım videosu için [tıkla](https://youtu.be/NhBu_JM6VWY).

## Neden?

Format attıktan ya da başka bir dağıtımdan Pardus'a geçtikten sonra hangi programların kurulu
olduğunu hatırlamak ve ayarları tek tek geri getirmek zor. Pardus Taşı iki durumda işe yarar:

- **Yeniden kurulum:** Pardus'ta yedek al, temiz Pardus'a geri yükle.
- **Pardus'a geçiş:** Ubuntu, Mint ya da Debian'da yedek al, Pardus'a geri yükle. Araç, hangi
  paketlerin Pardus'ta aynı adla, hangilerinin başka adla bulunduğunu raporlar.

## Özellikler

- Elle kurulan paketlerin, Flatpak ve snap uygulamalarının listesini; dotfile'ları, dconf masaüstü
  ayarlarını, crontab'ı ve ek depoları tarihli bir `tar.gz` arşivine kaydeder.
- Her yeni yedekten sonra belirlenen sayıdan eski yedekleri kendiliğinden siler.
- Yedekteki paketlerin Pardus'taki karşılığını kontrol eder (`neofetch` → `fastfetch` gibi).
- Eksik apt paketlerini ve Flatpak uygulamalarını onay alarak kurar, yüzdeyi ve kalan süreyi gösterir.
- Üzerine yazacağı her dosyanın eski halini saklar.
- Yedekleri, kapladıkları alanı, boş disk alanını ve son yedekten beri değişen paketleri raporlar.
- Cron ile günlük, haftalık ya da aylık kendiliğinden rapor üretir ve yedek alır.
- Aynı işlevler üç kipte kullanılır: grafik arayüz, terminal arayüzü, komut satırı.

## Kurulum

```bash
git clone https://github.com/mtugrul0/pardus-tasi.git
cd pardus-tasi
./kurulum.sh
```

Kurulum betiği eksik bağımlılıkları kurar, programı `/opt/pardus-tasi` klasörüne kopyalar, `pardus-tasi`
komutunu ve uygulama menüsü kısayolunu ekler. `sudo` ile çalıştırmayın, gerektiğinde parola sorulur.
Yönetici yetkisi yoksa program kullanıcının kendi klasörüne (`~/.local`) kurulur.
Kurulumdan sonra indirilen klasör silinebilir.

| İşlem | Komut |
|---|---|
| Güncelleme | Yeni sürümün klasöründe `./kurulum.sh` |
| Kaldırma | `/opt/pardus-tasi/kurulum.sh --kaldir` (yedekler ve ayarlar silinmez) |

### Bağımlılıklar

| Paket | Ne için? |
|---|---|
| `bash`, `coreutils`, `tar`, `gzip`, `grep`, `sed`, `gawk`/`mawk` | Temel işlevler |
| `zenity` | Grafik arayüz |
| `whiptail` | Terminal arayüzü |
| `dconf-cli` | Masaüstü ayarları |
| `cron` | Otomatik yedekleme |
| `sudo` | Paket kurulumu |
| `flatpak` (isteğe bağlı) | Flatpak uygulamalarını taşımak |

`tar`, `gzip`, `whiptail`, `zenity`, `dconf-cli` ve `cron` eksikse `kurulum.sh` kurar, `flatpak` için sorar.

## Kullanım

### Grafik arayüz

Uygulama menüsünden **Pardus Taşı** ya da:

```bash
pardus-tasi --gui
```

![Grafik arayüz ana penceresi](screenshots/gui.png)

Otomatik yedekleme hazır zamanlardan biri seçilerek ya da cron ifadesi yazılarak ayarlanır:

![Otomatik yedekleme penceresi](screenshots/gui-cron.png)

### Terminal arayüzü

```bash
pardus-tasi --tui
```

![Terminal arayüzü ana menüsü](screenshots/tui.png)

### Komut satırı

![Yedeklerin ID'leriyle listelenmesi](screenshots/cli.png)

| Seçenek | İş |
|---|---|
| `--yedekle` | Yeni yedek alır |
| `--listele` | Yedekleri kısa ID ve boyutlarıyla listeler |
| `--icerik <YEDEK>` | Yedeğin içindekileri gösterir |
| `--uyumluluk <YEDEK>` | Paketlerin Pardus'taki karşılığını raporlar, bir şey kurmaz |
| `--geri-yukle <YEDEK> [--paketler-dahil]` | Ayarları geri yükler, istenirse eksik paketleri de kurar |
| `--sil <YEDEK>` | Seçilen yedeği onay alarak siler |
| `--rapor` | Yedek ve disk raporu üretir |
| `--cron-ekle <ZAMAN>` | Otomatik rapor ve yedek ekler: `gunluk`, `haftalik`, `aylik` ya da `"0 20 * * 0"` |
| `--cron-kaldir` | Otomatik rapor ve yedeği kaldırır |
| `--bilgi` | Dağıtımı ve paket yöneticisini gösterir |
| `--yardim` | Yardım metnini gösterir |

`<YEDEK>` yerine `--listele`'deki ID ya da ID'nin ilk birkaç harfi, en yeni yedek için `son`, yedeğin adı
ya da dosya yolu yazılabilir.

**Örnek: Ubuntu'dan Pardus'a geçiş**

```bash
# Ubuntu'da
pardus-tasi --yedekle

# Arşiv Pardus'ta ~/Yedekler/pardus-tasi klasörüne kopyalandıktan sonra
pardus-tasi --listele
pardus-tasi --uyumluluk <ID>
pardus-tasi --geri-yukle <ID> --paketler-dahil
```

```
Toplam paket     : 95
Aynı adla var    : 93
Başka adla var   : 0
Gerekmeyen       : 2
Bulunamayan      : 0
```

Raporda Pardus'ta adı değişen, gerekmeyen ve bulunamayan paketler ayrı ayrı listelenir. Aşağıdaki görüntü,
raporun bütün bölümlerini göstermek için hazırlanmış örnek bir yedekle alındı:

![Uyumluluk raporu](screenshots/uyumluluk.png)

## Ayarlar

Ayar dosyası: `~/.config/pardus-tasi/tasi.conf` (örneği: [tasi.conf.ornek](tasi.conf.ornek))

| Ayar | Varsayılan | Açıklama |
|---|---|---|
| `YEDEK_DIZINI` | `~/Yedekler/pardus-tasi` | Yedeklerin klasörü |
| `TUTULACAK_YEDEK` | `5` | Bu makine için tutulacak yedek sayısı |
| `LOG_DOSYASI` | `~/.local/share/pardus-tasi/tasi.log` | Log dosyası |
| `RAPOR_DIZINI` | `~/.local/share/pardus-tasi/raporlar` | Raporların klasörü |
| `SSH_DAHIL` | `hayir` | `evet` ise `~/.ssh` de yedeklenir |
| `DOTFILES` | `(.bashrc .profile .gitconfig)` | Yedeklenecek dosya ve klasörler (örnek dosyada `.config/gtk-3.0` da var) |

Yedeklenecek klasörler `DOTFILES` listesine ev klasörüne göre yazılır. Örneğin `Belgeler` klasörünü de yedeklemek için:

```bash
DOTFILES=(.bashrc .profile .gitconfig Belgeler)
```

Ayar dosyasının yeri `AYAR_DOSYASI` ortam değişkeniyle değiştirilebilir. Dosyada yazmayan ayarlar
aynı adlı ortam değişkeninden okunur. `SSH_DAHIL=evet` yapılırsa arşiv şifrelenmediği için özel anahtarlar
açık halde saklanır.

## Zorunlu özellikler

| No | Özellik | Nerede? |
|---|---|---|
| 1 | Üç çalışma kipi | Kip seçimi: [tasi.sh:77](tasi.sh#L77) · GUI: [interface/gui.sh:131](interface/gui.sh#L131) · TUI: [interface/tui.sh:111](interface/tui.sh#L111) · CLI: [tasi.sh:88](tasi.sh#L88) |
| 2 | Cron ile zamanlama | Ekleme: [lib/zamanla.sh:65](lib/zamanla.sh#L65) · Kaldırma: [lib/zamanla.sh:93](lib/zamanla.sh#L93) · Zamanlanan rapor: [lib/rapor.sh:77](lib/rapor.sh#L77) |
| 3 | Log tutma | `>>` ile tarihli satır: [lib/ortak.sh:19](lib/ortak.sh#L19) · Hatalar `2>>` ile: [lib/yedek.sh:133](lib/yedek.sh#L133) |
| 4 | Fonksiyonlar | 77 fonksiyon; örnek: [lib/yedek.sh:113](lib/yedek.sh#L113), [lib/geri_yukle.sh:94](lib/geri_yukle.sh#L94), [lib/uyumluluk.sh:21](lib/uyumluluk.sh#L21) |
| 5 | Koşul ve döngüler | `if`: [lib/ortak.sh:42](lib/ortak.sh#L42) · `case`: [lib/dagitim.sh:61](lib/dagitim.sh#L61) · `for`: [lib/yedek.sh:25](lib/yedek.sh#L25) · `while`: [lib/uyumluluk.sh:54](lib/uyumluluk.sh#L54) |
| 6 | Dizi | `DOTFILES`: [lib/ortak.sh:56](lib/ortak.sh#L56) · Eksik programlar: [lib/ortak.sh:75](lib/ortak.sh#L75) · `mapfile`: [lib/yedek.sh:366](lib/yedek.sh#L366) |
| 7 | Pipe zinciri | `find \| grep \| sort`: [lib/yedek.sh:147](lib/yedek.sh#L147) · `cat \| grep \| grep \| grep`: [lib/uyumluluk.sh:71](lib/uyumluluk.sh#L71) |
| 8 | Düzenli ifade | `grep -E`, yedek adı: [lib/yedek.sh:148](lib/yedek.sh#L148) · `sed -E`, adtan tarih: [lib/rapor.sh:68](lib/rapor.sh#L68) · Cron ifadesi: [lib/zamanla.sh:69](lib/zamanla.sh#L69) |
| 9 | Ayarlar | Ayar dosyası ve ortam değişkeni: [lib/ortak.sh:39](lib/ortak.sh#L39) |
| 10 | Hata kontrolü | Eksik bağımlılık: [lib/ortak.sh:68](lib/ortak.sh#L68) · Yetkisiz çalıştırma: [lib/geri_yukle.sh:101](lib/geri_yukle.sh#L101), [lib/paket_kur.sh:171](lib/paket_kur.sh#L171) · Hatalı girdi: [tasi.sh:133](tasi.sh#L133), [lib/yedek.sh:251](lib/yedek.sh#L251) · Çıkış kodu: [lib/paket_kur.sh:117](lib/paket_kur.sh#L117) |

## Proje yapısı

```
pardus-tasi/
├── tasi.sh                Giriş noktası, parametreleri okur
├── kurulum.sh             Kurulum, güncelleme ve kaldırma
├── tasi.conf.ornek        Örnek ayar dosyası
├── lib/
│   ├── ortak.sh           Log, hata, ayar dosyası, bağımlılık kontrolü
│   ├── dagitim.sh         Dağıtım tespiti ve paket listeleri
│   ├── yedek.sh           Yedek alma, listeleme ve silme
│   ├── geri_yukle.sh      Dotfile, masaüstü ayarı ve crontab geri yükleme
│   ├── uyumluluk.sh       Paketlerin Pardus karşılığı
│   ├── paket_kur.sh       apt ve Flatpak kurulumu, ilerleme gösterimi
│   ├── rapor.sh           Yedek ve disk raporu
│   └── zamanla.sh         Cron görevleri
├── interface/
│   ├── gui.sh             Grafik arayüz (zenity)
│   ├── tui.sh             Terminal arayüzü (whiptail)
│   └── sifre_sor.sh       Grafik arayüzde parola penceresi
├── data/
│   └── esleme.txt         Pardus'ta adı farklı olan paketler
├── screenshots/           README'deki ekran görüntüleri
├── README.md
└── LICENSE.md
```

Üç kip de `lib/` altındaki aynı fonksiyonları çağırır, arayüz dosyalarında iş yapan kod yoktur.

## Sınırlamalar

- Paketlerin kendisi değil **listesi** yedeklenir, geri yüklerken internet gerekir.
- Paket kurulumu ve uyumluluk kontrolü yalnızca apt kullanan sistemlerde çalışır. Fedora ve Arch'ta
  yalnızca paket listesi yedeklenir.
- Ek depolar (PPA gibi) ve snap uygulamaları taşınmaz, raporda listelenir.
- Masaüstü ayarları yalnızca aynı masaüstü ortamına geri yüklenir.
- Sembolik bağlantı olan dotfile'lar geri yüklenmez.
- Kurulan paketler kendi servislerini de başlatabilir.
- Bilgisayar kapalıyken zamanı gelen cron görevi atlanır.

## Lisans

[MIT](LICENSE.md)
