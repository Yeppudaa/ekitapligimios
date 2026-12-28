# Ekitaplığım iOS · 2027 yeni yıl görünümü

Android 1.2.88 (101) sürümündeki yerleşimler, Türkçe satın alma metinleri ve 2027 görselleri esas alındı. Sezonun otomatik bitiş tarihi yok.

## Görünüm

- Ana sayfada İstanbul manzarası, ışıklı ağaç, iki katmanlı kar ve genişletilebilir Yeni Yıl Kitaplığı yer alır. Seçki Android'deki 14 başlığı aynı sırada gösterir. Seçim mevcut kitap detayına gider. Uygulama kitap dosyalarını seçkiyle birlikte dağıtmaz.
- Kitap detayında telefon yerleşimi kapağı ortalar. Geniş ekranda kapak ve bilgiler yan yana gelir. Kapak, önizleme ve pencere manzarası kendi oranlarında gösterilir. Geçerli izin kontrolleri ve okuyucu açılış geçişi korunur.
- Kış görünümünde beş sekme bulunur. Topluluk ve kitaplık grupları mevcut ekranlara açılır. Klasik görünüm altı sekmeyi korur. Katalogda kategori araması ve hızlı bakış yer alır. Sesli kitaplar, gündem, istekler, sohbet, asistan, profil ve çark aynı sezon görsellerini kullanır.
- Premium ekranında plan seçimi, karşılaştırma ve sık sorulan sorular bulunur. Profil ve Premium üzerinden abonelik yönetimine ulaşılır. Kart ve App Store işlemleri sezon seçeneğinden bağımsızdır. Ayrıntılar [ödeme akışında](PREMIUM_CHECKOUT_PARITY_20261206.md) yer alır. PDF ve EPUB okuyucuları, indirme servisleri ve sunucu kodu değişmedi.
- Kar, Android'deki gibi ana sayfada ve kitap detayında otomatik başlar. Kar tanesi düğmesi yalnızca bulunduğu sayfanın yağışını denetler. Uygulama arka plandayken, görünüm kaydırılarak ekran dışına çıktığında, üstüne yeni sayfa açıldığında, okuyucu ve kapak önizlemesi açıkken çizim durur.

## Klasik görünüme dönüş

**Kurulu uygulama** mevcut iOS `GET /book-stats` yanıtında `"new_year_2027": false` alırsa ana sayfa istatistikleri yenilendiğinde klasik görünüme geçer. `true` yeniden açar. Sadece JSON mantıksal değerleri cihazdaki kararı günceller. Çevrimdışıyken veya alan atlandığında son karar geçerlidir. İlk kurulumda sezon derlemesi açık başlar. iOS `book-stats` rotası Android ile aynı `Ekitapligim\MobileApi:Stats` denetleyicisini kullanır. Canlı sunucu alanı gönderir. Değer XenForo yönetim panelindeki MobileApi seçeneği `ekMobileNewYear2027` ile iki platformda birlikte açılıp kapatılır.

**Simge dahil tam dönüş** için `project.yml` içinde `ASSETCATALOG_COMPILER_APPICON_NAME` değeri `AppIconWinter` yerine `AppIcon` olarak seçilir ve proje yeniden üretilir. Bu derleme önbellekteki tercihten bağımsız olarak klasik görünümü kullanır. Kurulu cihazların simgesini değiştirmek için yeni sürüm dağıtılması gerekir. Klasik simge dosyaları korunmuştur.

## 1.1.6 (56) doğrulama kaydı

Windows'ta `Scripts/swift-test-windows.ps1 -Clean -Jobs 6` ve `Scripts/swift-test-windows.ps1 -Release -Jobs 6` ile EkitapligimCore için iki çalıştırmada da 608 test geçti. Swift sözdizimi tarandı. `Scripts/validate-workspace.ps1` ile kaynak, erişilebilirlik, API yolları ve gizli bilgi kontrolleri çalıştırıldı. Kaynak karşılaştırmasında 26 görsel, dört yazı tipi, 14 kitap, 30 Türkçe ve İngilizce metin çifti ve opak 1024 piksel simge denetlendi.

iOS derlemesi ve ekran görüntüsü incelemesi için Xcode gerekir. `WinterAppearanceTests` yazı tipi kayıtlarını, görselleri ve dar/geniş kitap yerleşimlerini sınar. `WinterAppearanceUITests` yerel test verileriyle ana sayfa, seçki, kapak, kar düğmeleri, menü, misafir ve klasik görünümü denetler. Testlerin ekran görüntüleri Xcode test raporuna eklenir. Bu testler Windows'ta çalıştırılmadı.
