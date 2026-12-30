# Ekitaplığım iOS · 2027 yeni yıl görünümü

Android 1.2.88 (101) sürümündeki yerleşimler, Türkçe satın alma metinleri ve 2027 görselleri esas alındı. Sezonun otomatik bitiş tarihi yok.

## Görünüm

- Ana sayfada İstanbul manzarası, ışıklı ağaç, iki katmanlı kar ve genişletilebilir Yeni Yıl Kitaplığı yer alır. Seçki Android'deki 14 başlığı aynı sırada gösterir. Seçim mevcut kitap detayına gider. Uygulama kitap dosyalarını seçkiyle birlikte dağıtmaz.
- Kitap detayında telefon yerleşimi kapağı ortalar. Geniş ekranda kapak ve bilgiler yan yana gelir. Kapak, önizleme ve pencere manzarası kendi oranlarında gösterilir. Geçerli izin kontrolleri ve okuyucu açılış geçişi korunur.
- Kış görünümünde beş sekme bulunur. Topluluk ve kitaplık grupları mevcut ekranlara açılır. Klasik görünüm altı sekmeyi korur. Katalogda kategori araması ve hızlı bakış yer alır. Sesli kitaplar, gündem, istekler, sohbet, asistan, profil ve çark aynı sezon görsellerini kullanır.
- Premium ekranında plan seçimi, karşılaştırma ve sık sorulan sorular bulunur. Profil ve Premium üzerinden abonelik yönetimine ulaşılır. Kart ve App Store işlemleri sezon seçeneğinden bağımsızdır. Ayrıntılar [ödeme akışında](PREMIUM_CHECKOUT_PARITY_20261206.md) yer alır. PDF ve EPUB okuyucuları, indirme servisleri ve sunucu kodu değişmedi.
- Kar, Android'deki gibi ana sayfada ve kitap detayında otomatik başlar. Kar tanesi düğmesi yalnızca bulunduğu sayfanın yağışını denetler. Uygulama arka plandayken, görünüm kaydırılarak ekran dışına çıktığında, üstüne yeni sayfa açıldığında, okuyucu ve kapak önizlemesi açıkken çizim durur.

## Android 1.2.88 ile yerel görünüm karşılaştırması

Aşağıdaki değişiklikler TestFlight’taki 57 numaralı derlemeden sonra yerel çalışma dizininde yapıldı. Karşılaştırma Android’in Kotlin kaynakları ve görselleri üzerinden yapıldı. Aynı verilerle iPhone ve iPad ekran görüntülerini karşılaştırmak için Xcode gerekiyor.

| Ekran | Android referansı | iOS’ta yapılan düzenleme |
| --- | --- | --- |
| Ana sayfa | WinterCards, WinterScene | Sıradaki kitabın kapağı için sabit en boy oranı ve ayraç hizası |
| Kitaplar | WinterCatalog, WinterPicker, CatalogSuggestionsPanel | Odakta daralan lacivert panel, kapaklı öneriler, sarı kelime vurgusu, yazım düzeltmesi, yazar ve yayınevi arşivleri. [Katalog araması](API_DOCUMENTATION.md) tür ve sayfa sayısı filtrelerini sıralamadan ve sayfalamadan önce uygular. Liste, ızgara, rozetler ve hızlı bakış korunur. |
| Yazarlar ve yayınevleri | WinterDirectory | 14 yazar ve 14 yayınevi seçkisi, karıştırma, arama, harf seçimi, sonuçlar ve detay başlığı |
| Kitaplık ve Topluluk menüleri | WinterPages, WinterWheel | Menü kartları, çark için ayrı arka plan ve ön plan görselleri |
| Hediye Çarkı | WinterWheel | Telefon ve tablet sahneleri, dilimler, ışıklar, cüzdan ve kazananlar |
| Kitap İstekleri | WinterRequests, WinterDirectory | Postane başlığı, kota, son istekler, arama, sıralama, durum, oy ve pul görselleri |
| Canlı Akış | WinterCommunity | Sayaçlar, etkinlik grupları, arama, üye ve kitap bağlantıları |
| Kitap Gündemi | WinterCommunity | Tramvay görseli, dört paylaşım türü, seçilen türle açılan form, sekmeler ve filtreler |
| Okur Sohbeti | WinterCommunity, WinterProfile | Salon başlığı, günlük soruya yanıt taslağı, rol çerçeveleri, duyurular ve profil bağlantıları |
| Menü | Yan menü ve Topluluk | İki temada da Forum satırı kaldırıldı. Bildirimler ve doğrudan konu bağlantıları korunuyor. |
| Sesli Kitaplar | WinterAudio, WinterAudioDetail, WinterShelves | Tür resimleri, plak kapakları, raflar, dinleme ilerlemesi, hızlı işlemler ve detay sahnesi |
| Sesli kitap detayı | WinterAudioDetail | Telefon ve tablet yerleşimi, dinleme düğmeleri, bölüm listesi, ilerleme, kitap bilgileri ve benzer kitaplar |
| Profil, üye ve profil düzenleme | WinterProfile, WinterAccount | Rol çerçevesi, fotoğraf, kapak, istatistikler, e-posta ve parola değişimi |
| Hesabımı yönet | WinterAccount | Üç grup, arama ve yetkilere göre gösterilen 22 kart tanımı. [Hesap API’si](API_DOCUMENTATION.md) |
| Asistan | WinterAssistant | Pusula görseli, kısa soru penceresi, geçmiş, ayarlar ve Android’deki dört öneri |
| Premium ve VIP Sınırsız | Android iyzico ekranları | Ortak fatura formu, tek ekran sunumu ve aboneliğe özel onaylar |

Android kodunda adı doğrudan geçen 96 kış görselinin hepsi iOS varlık kataloğunda bulunuyor. Eksik 14 görsel Android kaynağından aktarıldı. Türkçe ve İngilizce kış kaynaklarında aynı 305 anahtar var. Hesap kaynaklarındaki 155 anahtar da iki dilde eşleşiyor. Katalog sıralaması ve sayfa sayısı filtresi cihaza yüklenen sonuçlar üzerinde çalışır.

iOS sesli kitap detay modelinin kapsamı korundu. Android’deki yorumlar ve aynı seslendirenden öneriler bu modelde bulunmuyor.

Windows’ta 634 Core testi ile 160 model testi geçti. Yerel XenForo sunucusunda test hesaplarıyla 29 kontrol yapıldı ve işlem geri alındı. [Yerel inceleme](IOS_INTERACTION_AUDIT.md) doğrulama kapsamını ve henüz çalıştırılmayan cihaz senaryolarını içerir. Gerçek kartla ödeme yapılmadı.

## Klasik görünüme dönüş

**Kurulu uygulama** mevcut iOS `GET /book-stats` yanıtında `"new_year_2027": false` alırsa ana sayfa istatistikleri yenilendiğinde klasik görünüme geçer. `true` yeniden açar. Sadece JSON mantıksal değerleri cihazdaki kararı günceller. Çevrimdışıyken veya alan atlandığında son karar geçerlidir. İlk kurulumda sezon derlemesi açık başlar. iOS `book-stats` rotası Android ile aynı `Ekitapligim\MobileApi:Stats` denetleyicisini kullanır. Canlı sunucu alanı gönderir. Değer XenForo yönetim panelindeki MobileApi seçeneği `ekMobileNewYear2027` ile iki platformda birlikte açılıp kapatılır.

**Simge dahil tam dönüş** için `project.yml` içinde `ASSETCATALOG_COMPILER_APPICON_NAME` değeri `AppIconWinter` yerine `AppIcon` olarak seçilir ve proje yeniden üretilir. Bu derleme önbellekteki tercihten bağımsız olarak klasik görünümü kullanır. Kurulu cihazların simgesini değiştirmek için yeni sürüm dağıtılması gerekir. Klasik simge dosyaları korunmuştur.

## 1.1.7 (57) TestFlight doğrulaması

29 Aralık 2026'da [Codemagic #33](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334ae97d35140716818ffa) ile `778074f` derlendi. Apple [TestFlight 57](https://appstoreconnect.apple.com/teams/5349caa7-6ba1-477f-ba50-1f52e9446819/apps/6789584323/testflight/ios/1b04a6d7-cca7-4563-ad6d-e3ea2825dcd8) için işlemeyi tamamladı. App Store incelemesine gönderilmedi.

`d8d5aeb` ile Premium ve VIP ekranlarındaki yerleşim döngüsü giderildi. Fatura onayına (`membership.terms`) ve kategori seçimine (`catalog.categories`) erişim düzeltildi. Ardından `f1d8806` yalnızca okuyucu testini, `778074f` yalnızca StoreKit testini değiştirdi.

Windows'ta Debug ve temiz Release, Codemagic'te macOS Core koşularının her birinde 622 test geçti. Çalışma alanı, erişilebilirlik ve sır taramaları tamamlandı. Codemagic'te `premium-unit` 36/36, `premium-ui` 7/7 ve `ipad-navigation` 7/7 geçti. Bu üç grupta atlanan test yok.

Kış testleri ana sayfa ve kitap detayında otomatik karı, telefonda kapağın ortalanmasını, araç çubuğundaki düğmelerin çakışmamasını ve kaydırırken kar düğmesinin sabit kalmasını kontrol etti. Geniş ekranda kapak ve kitap bilgileri yan yana yerleşir. Aynı uygulama koduyla alınan [iPhone ve iPad görüntüleri](https://github.com/Yeppudaa/ekitapligimios/actions/runs/52449309796) yerel test verileri kullanır.

### Yayın yapmayan geniş kontroller

| Grup | Codemagic | Sonuç |
| --- | --- | --- |
| native-unit | [#5](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334ca8ddf4d4e19cd33191) | 285 geçti, 8 başarısız, 0 atlandı |
| iPhone-compact | [#6](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334cc8ddf4d4e19cd331a2) | Çalışırken iptal edildi. Sonuçlar kısmi. |
| iPhone-large | [#7](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334cdaddf4d4e19cd331a6) | Kuyrukta iptal edildi. |
| iPad | [#8](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334ceaddf4d4e19cd331ac) | Kuyrukta iptal edildi. |

Codemagic kotasını korumak için üç geniş arayüz kontrolü durduruldu. #6'da dört `LayoutAuditUITests` denetimi geçti. Kapak ölçümü, klavye sonrası sekmeler, gündem düzenleyicisi ve ses oynatıcı hazırlığında hatalar görüldü. Klavye testlerinin bir kısmı, kış görünümünün beş sekmesi yerine klasik görünümün altı sekmesini arıyordu. Geniş arayüz paketi tamamlanmadı. TestFlight #33'teki hedefli iPhone ve iPad sonuçları geçerlidir.

GitHub'ın [otomatik iOS doğrulamasındaki](https://github.com/Yeppudaa/ekitapligimios/actions/runs/52459966090) iPhone ve iPad işleri 293 birim testini geçti, ancak arayüz testleri bitmeden 90 dakikalık süre sınırına ulaştı. iPad'de klasik menüdeki Premium ve Forum öğeleri de iki testte bulunamadı.

Temiz Development ve Production derlemeleri tamamlandı. Native grupta altı ses testi ve iki StoreKit testi başarısız oldu. XCTest aynı test için birden fazla hata kaydettiği için 8 testte toplam 21 hata satırı var. Yerel WAV kontrolünde dosya okundu ancak AVPlayer hazır duruma geçmedi (`itemStatus=0`, `timeControl=0`). Ödeme testlerinin ayrıntıları [Premium kaydında](PREMIUM_CHECKOUT_PARITY_20261206.md) bulunuyor.

[GitHub Actions'taki tekrar](https://github.com/Yeppudaa/ekitapligimios/actions/runs/52465466274) aynı `778074f` commit'inde ve aynı `native-unit` betiğiyle çalıştı. Core 622/622, native 293/293 ve çevrimdışı sunucu kontrolleri geçti. Codemagic #5'teki sekiz hata bu ortamda tekrarlanmadı. [Aynı commit'in ekran görüntüsü işi](https://github.com/Yeppudaa/ekitapligimios/actions/runs/52459966090/job/162286223635) iPhone ve iPad için altışar görüntü üretti.

### Derleme 57 sonrasında

TestFlight’a yüklenmiş 57 numaralı derleme, Android 1.2.88’deki Hesabımı yönet merkezini içermez. Merkezin iOS uyarlaması bu derlemeden sonra yerel çalışma dizinine eklendi. Merkez [TestFlight 58](IOS_INTERACTION_AUDIT.md) ile iç teste açıldı.

## 1.1.6 (56) doğrulama kaydı

Windows'ta `Scripts/swift-test-windows.ps1 -Clean -Jobs 6` ve `Scripts/swift-test-windows.ps1 -Release -Jobs 6` ile EkitapligimCore için iki çalıştırmada da 608 test geçti. Swift sözdizimi tarandı. `Scripts/validate-workspace.ps1` ile kaynak, erişilebilirlik, API yolları ve gizli bilgi kontrolleri çalıştırıldı. Kaynak karşılaştırmasında 26 görsel, dört yazı tipi, 14 kitap, 30 Türkçe ve İngilizce metin çifti ve opak 1024 piksel simge denetlendi.

iOS derlemesi ve ekran görüntüsü incelemesi için Xcode gerekir. `WinterAppearanceTests` yazı tipi kayıtlarını, görselleri ve dar/geniş kitap yerleşimlerini sınar. `WinterAppearanceUITests` yerel test verileriyle ana sayfa, seçki, kapak, kar düğmeleri, menü, misafir ve klasik görünümü denetler. Testlerin ekran görüntüleri Xcode test raporuna eklenir. Bu testler Windows'ta çalıştırılmadı.
