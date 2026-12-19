<p align="center">
  <img src="icon-preview.png" width="160" alt="Pano simgesi">
</p>

<h1 align="center">Pano</h1>

<p align="center">
  Mac için Windows tarzı pano geçmişi — <b>⌘V</b>'ye bas, son kopyaladıklarını gör, seç ve yapıştır.<br>
  <a href="https://github.com/alreadyknowit/pano/releases/latest"><b>⬇︎ Pano'yu indir (DMG)</b></a>
</p>

---

## Neler yapar?

- 📋 **Pano geçmişi** — kopyaladığın son 25 öğeyi tutar: **metin** (biçimiyle birlikte), **görsel** ve **dosya**.
- ⌨️ **⌘V ile açılır** — Windows'taki Win+V gibi, yazı imlecinin hemen yanında küçük bir pencere çıkar.
- 🔍 **Ara ve filtrele** — yazarak ara; *Tümü / Metin / Görsel / Dosya* sekmeleri arasında geçiş yap.
- 📌 **Sabitle** — sık kullandıklarını sabitle; temizlesen de, Mac'i yeniden başlatsan da kalır.
- 📸 **Ekran görüntüleri otomatik eklenir** — ⌘⇧3 / ⌘⇧4 / ⌘⇧5 ile aldığın her ekran görüntüsü geçmişe ve panoya düşer, ayrıca "panoya kaydet" demen gerekmez.
- 🔒 **Gizlilik** — her şey yalnızca senin Mac'inde saklanır. Parola yöneticilerinin "gizli" işaretlediği kopyalar kaydedilmez.
- 🍏 **macOS ile uyumlu tasarım** — yarı saydam, açık/koyu moda uyan yerel görünüm. Menü çubuğunda yaşar, Dock'ta yer kaplamaz.

## Kurulum

> Gereksinim: **macOS 13 Ventura veya üzeri** (Apple Silicon ve Intel desteklenir).

1. [**Releases**](https://github.com/alreadyknowit/pano/releases/latest) sayfasından `Pano-x.y.z.dmg` dosyasını indir.
2. DMG'yi aç ve **Pano**'yu **Applications (Uygulamalar)** klasörüne sürükle.
3. Uygulamalar klasöründen **Pano**'yu aç.

### "Pano açılamıyor / geliştirici doğrulanamadı" uyarısı

Pano ücretsiz ve açık kaynaklıdır, Apple Developer sertifikasıyla imzalanmadığı için macOS ilk açılışta uyarı verir:

- **macOS 15 Sequoia ve üzeri:** Pano'yu bir kez açmayı dene → uyarıyı kapat → **Sistem Ayarları › Gizlilik ve Güvenlik**'e git → en altta "Pano engellendi" yanındaki **Yine de Aç**'a tıkla.
- **macOS 13–14:** Uygulamalar klasöründe Pano'ya **sağ tıkla › Aç** → çıkan pencerede **Aç**.
- **Alternatif (Terminal):**
  ```bash
  xattr -dr com.apple.quarantine /Applications/Pano.app
  ```

### İzinler

Pano'nun düzgün çalışması için iki izin gerekir:

| İzin | Neden? | Nereden? |
|---|---|---|
| **Erişilebilirlik** | ⌘V'yi yakalamak ve seçtiğin öğeyi uygulamaya yapıştırmak için | **Sistem Ayarları › Gizlilik ve Güvenlik › Erişilebilirlik** → Pano'yu aç |
| **Masaüstü klasörü** | Ekran görüntülerini otomatik eklemek için | İlk ekran görüntüsünde çıkan pencerede **İzin Ver** |

Erişilebilirlik izni verilene kadar kısayol geçici olarak **⌘⇧V** olur. İzni verdikten sonra ⌘V çalışmazsa Pano'yu listeden kaldırıp (–) yeniden ekle (+).

## Kullanım

**⌘V**'ye bas → pencere açılır → istediğin öğeyi seç → yapıştırılır.

| Tuş | İşlev |
|---|---|
| `⌘V` | Pano geçmişini aç (açıkken tekrar `⌘V`: seçili öğeyi yapıştır) |
| `↑` `↓` | Öğeler arasında gezin |
| `↩` veya tıklama | Seçili öğeyi yapıştır |
| `⌘1` … `⌘9` | 1.–9. öğeyi hemen yapıştır |
| Yazmak | Geçmişte ara |
| `Tab` / `⇧Tab` | Tümü / Metin / Görsel / Dosya sekmeleri |
| `⌘P` | Sabitle / sabitlemeyi kaldır |
| `⌘⌫` | Öğeyi sil |
| `esc` | Kapat |

> 💡 **İpucu:** `⌘V` `⌘V` (iki kez) en son kopyaladığını hemen yapıştırır.

### Ayarlar (menü çubuğundaki 📋 simgesi)

- **Kısayol** — `⌘V` (normal yapıştırmanın yerine), `⌘⇧V` veya `⌥V`. Normal ⌘V yapıştırmayı korumak istersen ⌘⇧V'yi seç.
- **Ekran Görüntülerini Ekle** — ekran görüntülerinin otomatik eklenmesini aç/kapat.
- **Girişte Başlat** — Mac açıldığında Pano'yu otomatik başlat.
- **Geçmişi Temizle** — sabitlenmemiş tüm öğeleri sil.

## Kaynaktan derleme

Xcode Command Line Tools (Swift 5.9+) gerekir.

```bash
git clone https://github.com/alreadyknowit/pano.git
cd pano
./build.sh            # build/Pano.app (universal: arm64 + x86_64)
./build.sh --install  # /Applications'a kurar ve başlatır
./make_dmg.sh         # dist/Pano-<sürüm>.dmg
```

Uygulama simgesi `Support/Icon/make_icon.swift` ile çizilir; `Support/Icon/build_icns.sh` ile yeniden üretilebilir.

## Kaldırma

1. Menü çubuğundaki 📋 simgesi › **Pano'dan Çık**
2. `/Applications/Pano.app`'i Çöp Sepeti'ne taşı.
3. Geçmiş verilerini silmek için:
   ```bash
   rm -rf ~/Library/Application\ Support/Pano
   ```
4. İstersen **Sistem Ayarları › Gizlilik ve Güvenlik › Erişilebilirlik**'ten Pano'yu kaldır.

---

## English

**Pano** is a Windows-style clipboard history for macOS. Press **⌘V** to open a small popup next to your cursor showing your last 25 copies (text, images, files), browse or search, and paste. Screenshots are added automatically. Everything stays on your Mac.

**Install:** download the DMG from [Releases](https://github.com/alreadyknowit/pano/releases/latest), drag Pano to Applications, open it. Pano is not notarized: on macOS 15+ open it once, then go to *System Settings › Privacy & Security* and click **Open Anyway**; on macOS 13–14 right-click › **Open**; or run `xattr -dr com.apple.quarantine /Applications/Pano.app`. Grant **Accessibility** permission (needed to catch ⌘V and paste) and allow **Desktop** access (for screenshots). Prefer to keep normal ⌘V? Switch the shortcut to ⌘⇧V or ⌥V from the menu bar icon.

**Build:** `./build.sh` (app) or `./make_dmg.sh` (DMG). Requires macOS 13+ and Swift 5.9+.

## Lisans

[MIT](LICENSE)
