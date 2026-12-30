# iOS etkileşim ve sunucu kontrolü

Bu kayıt, TestFlight 1.1.7 (57) sonrasında yerel çalışma dizininde yapılan değişiklikleri kapsar. Apple, [1.1.7 (58)](https://appstoreconnect.apple.com/teams/5349caa7-6ba1-477f-ba50-1f52e9446819/apps/6789584323/testflight/ios/b03b1150-2a8f-4b11-82dd-70ebd5b6faeb) paketini işledi. Ekitapligim Internal Testers grubundaki iki testçinin erişimi doğrulandı.

[Codemagic #11](https://codemagic.io/app/6a90147f8e10fa41794a8aef/build/6b33ac2141d073c39bbac5cd) üzerinde 7b54840 için Premium 36/36, iPhone 15/15 ve iPad 15/15 geçti. [İmzalama ve yükleme](https://codemagic.io/app/6a90147f8e10fa41794a8aef/build/6b33b56841d073c39bbacb5f) sırasında 4c200a7 ile test edilen kaynakların eşleşmesi doğrulandı. Apple, 57 inceleme beklediği için 58’in dış beta başvurusunu HTTP 422 ile reddetti.

## Çalıştırılan kontroller

| Kontrol | Sonuç | Kapsam |
| --- | ---: | --- |
| Swift Core | 634 geçti | API istekleri ve yanıtları, roller, hesap kartları, oturum ve mevcut testler |
| Windows model testleri | 150 geçti | Gündem 31, profil ve dizinler 37, sohbet 14, kütüphane 12, okuma aktarımı 11, bildirim 10, sosyal 13, canlı akış 8, sesli yorum 8, sesli gezinme 6 |
| Ayrı yerel model paketi | 10 geçti | Asistan 8, ödeme formu 2. Sahte servisler ve Windows uyumluluk katmanı kullanıldı. |
| Yerel XenForo | 29 geçti | Sahiplik, bölüm izinleri, kısmi kayıt, çakışma, imza, bülten, takip ve engelleme işlemleri. Geçici hesaplar ve değişiklikler geri alındı. |
| Hesap verileri | 12 bölüm | Yerel sunucunun yanıtlarını iOS veri modeli okuyabildi. |
| Canlı sunucu | 22 okuma | Herkese açık yanıtlar Swift modelleriyle okundu. Katalog ve detaylar, yazarlar, yayınevleri, istekler, üyeler, forum, gündem, sohbet odaları, akış, sesli kitaplar ve iyzico kataloğu dahil. |
| Seçkiler | 83 bağlantı | 14 yazar ve 14 yayınevinin detayları ile 55 görsel açıldı. Android’de fotoğrafı bulunmayan A. M. Celal Şengör için baş harf gösterilir. |
| Sohbet | 60 mesaj | Örnekte 10 Premium, 1 yönetici ve 49 diğer mesaj vardı. Üç örnek görsel açıldı. VIP rolü sentetik testle kontrol edildi. Üç çerçevenin de merkez pikseli şeffaf. |
| Kaynak denetimi | 224 Swift dosyası | Sözdizimi kontrolü geçti. Çalışma alanı doğrulaması, 74 API yolunun eşleşmesi, PHP sözdizimi, gizli bilgi ve erişilebilirlik taramaları geçti. |
| Görsel ve dil kaynakları | 96 Android görseli | Tüm doğrudan referanslar iOS kataloğunda mevcut. Kış teması için 305 ve Hesabımı yönet için 155 anahtar Türkçe ve İngilizce kaynaklarda eşleşiyor. |

## Açık doğrulamalar

- Canlı giriş denemesi HTTP 403 döndürdü. İstekte şartların kabul edilen sürümü yoktu. Yerel giriş denetleyicisi bu durumda isteği reddediyor. Hesap adına kabul verilmedi. Canlı hesaba veri kaydetme, parola değişikliği ve dosya yükleme doğrulanmadı.
- Windows ortamında Xcode ve iOS simülatörü bulunmuyor. SwiftUI derlemesi, iPhone ve iPad dokunma, VoiceOver ve karşılaştırmalı ekran görüntüsü kontrolleri bekliyor. Eklenen arayüz testleri çalıştırılmadı.
- Gerçek kartla ödeme, Apple satın alması ve gerçek 3D Secure akışı denenmedi. Testlerde ücret alınmadı.
- Sesli kitap detayında Android’deki yorum bölümü ve aynı seslendirenden öneriler halen eksik. Katalogdaki sayfa sayısı filtresi ve sıralama yüklenmiş sonuçlar üzerinde çalışıyor.
- Sosyal içeriklere gelen bildirimler ve doğrudan forum bağlantıları korunuyor. Forum yan menüden çıkarıldı.

## Kaynak dosyalarındaki etkileşimler

Tarama, test ve örnek veri dosyalarını hariç tutarak standart SwiftUI denetimlerinin ve hareket işleyicilerinin tanımlandığı satırları saydı. 82 dosyada 761 tanım var. Bunların 531’i Button. Bir tanım dinamik listelerde birden çok satır üretebilir. Özel bileşenlerin çağrıları ayrıca sayılmadı. Bu sayılar bir cihazda basılan düğme sayısını göstermez.

| Kaynak dosyası | Düğme | Tüm tanımlar |
| --- | ---: | ---: |
| [App/RootView.swift](App/Ekitapligim/App/RootView.swift) | 3 | 4 |
| [Audio/AudioComponents.swift](App/Ekitapligim/Audio/AudioComponents.swift) | 5 | 5 |
| [Design/AgendaPhotoView.swift](App/Ekitapligim/Design/AgendaPhotoView.swift) | 1 | 1 |
| [Design/EKitapligimComponents.swift](App/Ekitapligim/Design/EKitapligimComponents.swift) | 7 | 8 |
| [Design/EKitapligimDesign.swift](App/Ekitapligim/Design/EKitapligimDesign.swift) | 1 | 1 |
| [Design/ModernDesign.swift](App/Ekitapligim/Design/ModernDesign.swift) | 5 | 5 |
| [Design/ModernSideMenu.swift](App/Ekitapligim/Design/ModernSideMenu.swift) | 3 | 3 |
| [Design/PremiumDesign.swift](App/Ekitapligim/Design/PremiumDesign.swift) | 5 | 5 |
| [Design/PrimaryTabBar.swift](App/Ekitapligim/Design/PrimaryTabBar.swift) | 1 | 1 |
| [Design/ShellMenu.swift](App/Ekitapligim/Design/ShellMenu.swift) | 1 | 1 |
| [Design/VipMembershipDesign.swift](App/Ekitapligim/Design/VipMembershipDesign.swift) | 2 | 2 |
| [Design/Winter/ReaderAccountPanel.swift](App/Ekitapligim/Design/Winter/ReaderAccountPanel.swift) | 6 | 8 |
| [Design/Winter/WinterAssistant.swift](App/Ekitapligim/Design/Winter/WinterAssistant.swift) | 6 | 7 |
| [Design/Winter/WinterAudio.swift](App/Ekitapligim/Design/Winter/WinterAudio.swift) | 9 | 10 |
| [Design/Winter/WinterBookFacts.swift](App/Ekitapligim/Design/Winter/WinterBookFacts.swift) | 1 | 1 |
| [Design/Winter/WinterBookHero.swift](App/Ekitapligim/Design/Winter/WinterBookHero.swift) | 2 | 2 |
| [Design/Winter/WinterCatalog.swift](App/Ekitapligim/Design/Winter/WinterCatalog.swift) | 8 | 14 |
| [Design/Winter/WinterDirectory.swift](App/Ekitapligim/Design/Winter/WinterDirectory.swift) | 2 | 3 |
| [Design/Winter/WinterFeed.swift](App/Ekitapligim/Design/Winter/WinterFeed.swift) | 5 | 6 |
| [Design/Winter/WinterHome.swift](App/Ekitapligim/Design/Winter/WinterHome.swift) | 5 | 5 |
| [Design/Winter/WinterListening.swift](App/Ekitapligim/Design/Winter/WinterListening.swift) | 7 | 8 |
| [Design/Winter/WinterNavigation.swift](App/Ekitapligim/Design/Winter/WinterNavigation.swift) | 2 | 12 |
| [Design/Winter/WinterPortrait.swift](App/Ekitapligim/Design/Winter/WinterPortrait.swift) | 4 | 4 |
| [Design/Winter/WinterPremium.swift](App/Ekitapligim/Design/Winter/WinterPremium.swift) | 4 | 5 |
| [Design/Winter/WinterRequests.swift](App/Ekitapligim/Design/Winter/WinterRequests.swift) | 12 | 18 |
| [Design/Winter/WinterShelf.swift](App/Ekitapligim/Design/Winter/WinterShelf.swift) | 2 | 3 |
| [Design/Winter/WinterSnow.swift](App/Ekitapligim/Design/Winter/WinterSnow.swift) | 1 | 1 |
| [Features/AIAssistantPanels.swift](App/Ekitapligim/Features/AIAssistantPanels.swift) | 11 | 19 |
| [Features/AIAssistantView.swift](App/Ekitapligim/Features/AIAssistantView.swift) | 12 | 17 |
| [Features/AccountSecurityView.swift](App/Ekitapligim/Features/AccountSecurityView.swift) | 2 | 7 |
| [Features/AudioBookDetailView.swift](App/Ekitapligim/Features/AudioBookDetailView.swift) | 11 | 14 |
| [Features/AudioBooksView.swift](App/Ekitapligim/Features/AudioBooksView.swift) | 16 | 21 |
| [Features/AudioLibraryView.swift](App/Ekitapligim/Features/AudioLibraryView.swift) | 6 | 7 |
| [Features/AudioPlayerView.swift](App/Ekitapligim/Features/AudioPlayerView.swift) | 17 | 23 |
| [Features/BlockMemberView.swift](App/Ekitapligim/Features/BlockMemberView.swift) | 2 | 5 |
| [Features/BlockedMembersView.swift](App/Ekitapligim/Features/BlockedMembersView.swift) | 3 | 4 |
| [Features/BookAgendaView.swift](App/Ekitapligim/Features/BookAgendaView.swift) | 40 | 55 |
| [Features/BookDetailView.swift](App/Ekitapligim/Features/BookDetailView.swift) | 29 | 32 |
| [Features/BookRequestAccessView.swift](App/Ekitapligim/Features/BookRequestAccessView.swift) | 3 | 3 |
| [Features/BookRequestsView.swift](App/Ekitapligim/Features/BookRequestsView.swift) | 12 | 17 |
| [Features/CatalogView.swift](App/Ekitapligim/Features/CatalogView.swift) | 21 | 34 |
| [Features/ChatView.swift](App/Ekitapligim/Features/ChatView.swift) | 17 | 19 |
| [Features/CommunitySafetyView.swift](App/Ekitapligim/Features/CommunitySafetyView.swift) | 1 | 3 |
| [Features/CommunityView.swift](App/Ekitapligim/Features/CommunityView.swift) | 5 | 11 |
| [Features/ConversationPhotoView.swift](App/Ekitapligim/Features/ConversationPhotoView.swift) | 1 | 1 |
| [Features/ConversationRichContent.swift](App/Ekitapligim/Features/ConversationRichContent.swift) | 1 | 5 |
| [Features/ConversationsView.swift](App/Ekitapligim/Features/ConversationsView.swift) | 10 | 16 |
| [Features/DeleteAccountView.swift](App/Ekitapligim/Features/DeleteAccountView.swift) | 1 | 4 |
| [Features/DirectoryView.swift](App/Ekitapligim/Features/DirectoryView.swift) | 8 | 13 |
| [Features/DownloadsView.swift](App/Ekitapligim/Features/DownloadsView.swift) | 4 | 5 |
| [Features/ForumThreadDetailView.swift](App/Ekitapligim/Features/ForumThreadDetailView.swift) | 12 | 16 |
| [Features/ForumThreadsView.swift](App/Ekitapligim/Features/ForumThreadsView.swift) | 8 | 12 |
| [Features/GiftWheelView.swift](App/Ekitapligim/Features/GiftWheelView.swift) | 6 | 6 |
| [Features/GuestProfilePrompt.swift](App/Ekitapligim/Features/GuestProfilePrompt.swift) | 4 | 4 |
| [Features/HomeAgendaWelcome.swift](App/Ekitapligim/Features/HomeAgendaWelcome.swift) | 1 | 1 |
| [Features/HomeView.swift](App/Ekitapligim/Features/HomeView.swift) | 8 | 11 |
| [Features/IyzicoCheckoutViews.swift](App/Ekitapligim/Features/IyzicoCheckoutViews.swift) | 3 | 7 |
| [Features/LibraryView.swift](App/Ekitapligim/Features/LibraryView.swift) | 3 | 5 |
| [Features/LiveActivityView.swift](App/Ekitapligim/Features/LiveActivityView.swift) | 9 | 10 |
| [Features/LoginView.swift](App/Ekitapligim/Features/LoginView.swift) | 8 | 17 |
| [Features/MembersView.swift](App/Ekitapligim/Features/MembersView.swift) | 20 | 29 |
| [Features/MembershipDashboard.swift](App/Ekitapligim/Features/MembershipDashboard.swift) | 12 | 16 |
| [Features/MembershipFlow.swift](App/Ekitapligim/Features/MembershipFlow.swift) | 8 | 12 |
| [Features/ModernHomeComponents.swift](App/Ekitapligim/Features/ModernHomeComponents.swift) | 8 | 17 |
| [Features/ModernProfileBooksSection.swift](App/Ekitapligim/Features/ModernProfileBooksSection.swift) | 3 | 3 |
| [Features/MyAudioCommentsView.swift](App/Ekitapligim/Features/MyAudioCommentsView.swift) | 0 | 2 |
| [Features/MyCommentsView.swift](App/Ekitapligim/Features/MyCommentsView.swift) | 0 | 2 |
| [Features/NotificationsView.swift](App/Ekitapligim/Features/NotificationsView.swift) | 7 | 8 |
| [Features/PremiumView.swift](App/Ekitapligim/Features/PremiumView.swift) | 16 | 18 |
| [Features/PrivacySettingsView.swift](App/Ekitapligim/Features/PrivacySettingsView.swift) | 0 | 3 |
| [Features/ProfileEditView.swift](App/Ekitapligim/Features/ProfileEditView.swift) | 5 | 13 |
| [Features/ProfileSharedComponents.swift](App/Ekitapligim/Features/ProfileSharedComponents.swift) | 1 | 1 |
| [Features/ProfileView.swift](App/Ekitapligim/Features/ProfileView.swift) | 12 | 15 |
| [Features/ReaderSettingsView.swift](App/Ekitapligim/Features/ReaderSettingsView.swift) | 10 | 13 |
| [Features/ReaderView.swift](App/Ekitapligim/Features/ReaderView.swift) | 10 | 13 |
| [Features/ReportContentView.swift](App/Ekitapligim/Features/ReportContentView.swift) | 6 | 10 |
| [Features/SettingsView.swift](App/Ekitapligim/Features/SettingsView.swift) | 2 | 9 |
| [Features/StatsView.swift](App/Ekitapligim/Features/StatsView.swift) | 0 | 1 |
| [Features/TermsAcceptanceView.swift](App/Ekitapligim/Features/TermsAcceptanceView.swift) | 2 | 4 |
| [Notifications/PushRegistrationStatusView.swift](App/Ekitapligim/Notifications/PushRegistrationStatusView.swift) | 1 | 1 |
| [Reader/ReaderAppearance.swift](App/Ekitapligim/Reader/ReaderAppearance.swift) | 2 | 3 |
| [Reader/ReaderOpeningTransition.swift](App/Ekitapligim/Reader/ReaderOpeningTransition.swift) | 1 | 1 |
