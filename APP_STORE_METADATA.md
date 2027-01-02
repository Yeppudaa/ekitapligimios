# App Store Metadata Draft

## 1.1.9 (60) adayı

Okur Mağazası, Jeton cüzdanı ve Jeton Kazan uygulamada. Çerçeveler, isim yazıları ve profil panoraması tüm sayfalarda görünür. Kitaplara tek dokunuşla puan verilir. Kitap istekleri Jetonla öne çıkarılır.

İnceleme notunda Jetonun sitede iyzico ile satıldığı açıkça yazılmalıdır. Ayrıntı: [READER_SHOP_20270102.md](READER_SHOP_20270102.md)

## TestFlight 1.1.8 (59) adayı

Ana sayfadaki arama alanına dokunduğunuzda klavyenin açıldığını kontrol edin. “gizli anlarin yolcusuu” yazıp düzeltme önerisini ve Ayşe Kulin’in kitabının iki baskısını deneyin. Ardından bir yazar ve yayınevi arayın. Aramayı temizleyince önceki önerilerin kaybolduğunu kontrol edin.

Kitap İstekleri’nde tüm isteklerin sayısını bekleyen, rafa eklenen ve uygun bulunmayan isteklerin toplamıyla karşılaştırın.

Bu paket yalnızca TestFlight içindir. [30 Aralık tarihli Apple sürüm sorgusu](https://codemagic.io/app/6a90147f8e10fa41794a8aef/build/6b3504a367357fbc819e38f9) 1.1.7 (58) için `READY_FOR_SALE` döndürdü. İmzalama sırasında build numarası yeniden kontrol edilir.

## TestFlight 1.1.7 (58)

İç test erişimi doğrulandı. Apple’daki test notları [release_notes_tr.txt](release_notes_tr.txt) dosyasındadır. [App Store incelemesine](https://appstoreconnect.apple.com/apps/6789584323/distribution/reviewsubmissions) 1.1.7 (58) gönderildi. Apple gönderimi Waiting for Review durumuyla doğruladı. Onaydan sonra tüm kullanıcılara otomatik yayın seçildi.

## Ek test taslağı

Profilim üzerinden Hesabımı yönet kartlarını, aramayı ve gizlilik ayarlarını kontrol edin. Okur Sohbeti’nde yönetici, Premium ve VIP hesaplarının fotoğraflarını, Kitap Gündemi’nde dört paylaşım türünü ve yan menüde Üyeler ile Kitap İstekleri bağlantılarını deneyin. Fatura formunu kapatıp yeniden açın. Gerçek kart kullanmayın.

Bu taslak Apple’a gönderilmedi. [Doğrulama kapsamı](IOS_INTERACTION_AUDIT.md)

## 2027 yeni yıl görünümü için Türkçe güncelleme taslağı

Yeni yıl kitaplığındaki 14 kitabı keşfedin. Karlı İstanbul manzarası eşliğinde kitap kapaklarına dokunarak yakından bakın. Ana sayfada ve kitap detayında kar tanesi düğmesiyle yağışı durdurup yeniden başlatabilirsiniz.

## Premium and VIP pricing — 6 December 2026

App Store Connect confirmed the following customer prices for Türkiye. The selected Apple price points are the closest available to a 30% increase.

| Product | Previous price | New price | Effective date |
| --- | ---: | ---: | --- |
| 1 month | ₺100,00 | ₺129,99 | 7 December 2026 |
| 3 months | ₺239,99 | ₺309,99 | 7 December 2026 |
| 6 months | ₺400,00 | ₺519,99 | 7 December 2026 |
| 1 year | ₺750,00 | ₺979,00 | 7 December 2026 |
| Lifetime | ₺2.500,00 | ₺3.249,99 | 6 December 2026 |
| VIP | ₺4.999,99 | ₺6.499,99 | 6 December 2026 |

The four subscription changes apply to new subscribers in Türkiye. Existing subscribers retain their current prices. Lifetime and VIP use Türkiye as the base storefront and Apple generates equivalent prices for the other storefronts. The app reads localized App Store prices from StoreKit. [App Store Connect subscriptions](https://appstoreconnect.apple.com/apps/6789584323/distribution/subscriptions) · [In-app purchases](https://appstoreconnect.apple.com/apps/6789584323/distribution/iaps)

## TestFlight 1.1.7 (57)

29 Aralık 2026'da [Codemagic #33](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b334ae97d35140716818ffa) imzalı Production IPA'yı yükledi. `verify-testflight-ipa.py` dosyanın sürümünü, imzasını, üretim API adresini ve yetkilerini doğruladı. Apple [build 57](https://appstoreconnect.apple.com/teams/5349caa7-6ba1-477f-ba50-1f52e9446819/apps/6789584323/testflight/ios/1b04a6d7-cca7-4563-ad6d-e3ea2825dcd8) için işlemeyi tamamladı. TestFlight beta incelemesinin başlangıç durumu `WAITING_FOR_REVIEW` idi. App Store incelemesi veya otomatik yayın başlatılmadı.

[Apple durum kontrolü ve Türkçe not doğrulaması](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b33520addf4d4e19cd333ba) sırasında build `VALID`, iç testler `IN_BETA_TESTING` ve dış testler `WAITING_FOR_BETA_REVIEW` durumundaydı. Aşağıdaki Türkçe not Apple'dan geri okunarak [release_notes_tr.txt](release_notes_tr.txt) ile eşleştirildi.

Apple'ın 90725 numaralı uyarısı yüklemeyi engellemedi. Bu derleme iOS 26.2 SDK ile oluşturuldu. Apple, Nisan 2027'den itibaren yüklemelerde en az iOS 27 SDK ve Xcode 27 kullanılmasını istiyor.

### Türkçe TestFlight notu

2027 yeni yıl görünümünü iPhone ve iPad’de deneyin. Ana sayfada ve kitap detayında karın otomatik başladığını, kaydırırken kar düğmesinin yerinde kaldığını kontrol edin.

Katalogda kategori seçimini, Premium ve VIP ekranlarının açılışını, fatura formunu ve abonelik yönetimini kontrol edin.

Gerçek kartla ödeme denenmedi. TestFlight’ta iyzico üzerinden gerçek ücret alınabilir. Gerçek kart kullanmayın.

### Test coverage

Review the 2027 appearance on iPhone and iPad, including the book detail toolbar, category picker, grouped navigation and Premium comparison. Signed-in users can open subscription management from Profile or Premium. When available, card checkout through iyzico offers recurring monthly, quarterly, six-month and annual plans and one-time lifetime or VIP purchases. Card details and card updates use the payment provider's form. StoreKit purchases and restoration remain available. The website checkout can process real payments even in TestFlight. Use test accounts and a verified sandbox for any transactional checks.

## TestFlight 1.1.5 — 6 December 2026

Premium and VIP Supporter show App Store payment and, when the first-party catalog offers it, one-time card payment using iyzico's hosted checkout. The draft for testers covers plan selection, purchase, cancellation, recovery after closing the payment page, and restoring purchases. The device test plan and the App Review limitation for external payments are documented in [Premium checkout validation](PREMIUM_CHECKOUT_PARITY_20261206.md).

## VIP Premium — 19 November 2026

App Store Connect product `com.ekitapligim.app.premium.vip` (Apple ID `6836663345`) is a one-time non-consumable purchase. The display name is VIP Premium in Turkish and US English. All 175 storefronts are selected. The Türkiye base price is ₺4.999,99, with Apple-equivalent prices elsewhere. The iPhone review screenshot was uploaded and the [product submission](https://appstoreconnect.apple.com/apps/6789584323/distribution/reviewsubmissions/details/cc5fa247-f67d-49f3-a155-6d9a9e9ccf59) is Waiting for Review. See [VIP Premium validation](VIP_PREMIUM_PARITY_20261118.md) for the current availability and test status.

[App Store 1.1.4 (53)](https://appstoreconnect.apple.com/apps/6789584323/distribution/reviewsubmissions/details/4f697e56-a54f-4a4d-aa5b-2ecdae0a58a8) was submitted separately and is Waiting for Review. Automatic release after Apple approval is selected. Turkish What's New:

> VIP Premium ile Ekitaplığım deneyiminizi genişletin. Tek ödemeyle süresiz Premium erişimi, günde 50 kitap indirme, ayda 20 kitap isteği, özel VIP profil görünümü ve öncelikli destek sizi bekliyor.
>
> • Kitap isteklerinde güncel bilgileri görün ve arşivlenen isteklerden ilgili kitaba geçin.
> • Canlı sohbette yanıtı iptal ettiğinizde klavye kapanır. Premium üye adları VoiceOver ile daha anlaşılır okunur.
> • Büyük yazı boyutlarında yazar ve yayınevi listeleri daha akıcı. Ana sayfadaki kitaplık sayaçlarının hizası düzeltildi ve uzun listelerde Daha fazla göster düğmesine ulaşmak kolaylaştı.

## Unreleased design notes — 2026-11-15

Draft Turkish release copy: “Kitap Gündemi artık görselli, bütünleşik bir alanda. Mesajlarda kitap önizlemeleri, paylaşılan görseller ve önceki mesajlara erişimi geliştirdik. Kitap isteği bilgilendirmelerini yeniledik; yorum ve mesaj gönderimindeki hata durumlarını iyileştirdik.”

These changes are local source work. Version/build identifiers, subscription products and purchase copy are unchanged. Native iOS builds, updated screenshots and device/UI validation are still required; this is not a submitted or release-ready build. [Design evidence](ANDROID_DESIGN_REFRESH_20261115.md), [deep review](DEEP_REVIEW_20261115.md). The 15 November public GET probe observes agenda `image_upload_version=1`; authenticated uploads and device behavior remain unverified in this review.

## Current candidate 1.1.2 — 2026-11-03

Draft only: the source is under [general release review](RELEASE_REVIEW_20261103.md). New device screenshots, signed-device authentication/APNs/purchase tests and the photo API deployment remain required. Earlier descriptions of submitted builds and attached recordings refer to those historical versions, not this candidate.

The current UI offers Google sign-in/registration and first-party username/password access. The user explicitly chose not to add Apple login. Do not describe this candidate as first-party-only or assert App Review 4.8 compliance; the equivalent privacy-preserving login/exception remains unresolved. [Apple login-services guideline](https://developer.apple.com/app-store/review/guidelines/#login-services).

## Premium profile appearance draft (2026-11-03)

Draft release note after native verification: “Premium profiller için kitap simgeli, ışık geçişli altın avatar çerçevesi eklendi. Onay ikonu kullanıcı adının sonunda görünür.” Run the native frame/profile checks before submission. [Evidence and remaining checks](PREMIUM_AVATAR_VALIDATION.md).

## Agenda photo feature review note (2026-11-03)

Draft release note: “Kitap Gündemi paylaşımlarındaki fotoğraflar artık ana sayfada ve detaylarda daha iyi görünüyor. Paylaşımlarına fotoğraf ekleyebilir, yayımlamadan önce önizleyip değiştirebilirsin.”

Before submitting this claim, install/review IosApi 1.0.40 and complete native PhotosPicker, HEIC orientation, image+text, photo-only, failure/retry, large text and VoiceOver checks on iPhone/iPad. Existing User Content / Photos or Videos privacy disclosures cover the new selection flow; no camera permission or purchase change. Current Windows evidence is not App Store readiness. [Validation](AGENDA_MEDIA_VALIDATION.md).

## Author / publisher directory draft (2026-11-03; native validation pending)

Performance follow-up release-note addition after native validation: “Yazar ve yayınevi listelerinde harfler arasında geçiş hızlandırıldı.” This describes independent counter loading, larger candidate pages and short-lived memory snapshots; it makes no live-device timing guarantee. [Validation](DIRECTORY_PERFORMANCE_VALIDATION.md).

Proposed Turkish release note: “Yazarlar ve yayınevleri sayfalarını görsel başlıklar ve daha okunaklı kartlarla yeniledik. Harf seçiminde sonraki sayfalardaki sonuçlara erişimi iyileştirdik.” No version bump, submission or changed data/permission declaration. Publish after the native gates in [directory validation](DIRECTORY_DESIGN_VALIDATION.md).

## Profile editor and directory draft (2026-11-03; native validation pending)

Proposed Turkish release note: “Profil düzenleme ekranını yeniledik. Profil fotoğrafı, afiş ve kişisel bilgilerinize daha kolay ulaşabilirsiniz. Yazarlar ve yayınevlerinde harf seçimi ve sonraki sayfalara erişim iyileştirildi.” Existing account, privacy and purchase declarations remain applicable. No version bump or submission is included; publish only after the native visual, media upload, save and live directory checks in [validation](PROFILE_DIRECTORY_VALIDATION.md).

## Guest/community design draft (2026-11-03; native validation pending)

Proposed Turkish release note: “Misafir profilini, mesaj kutusunu ve üye sayfalarını daha sade bir tasarımla yeniledik. Google ile giriş ve kayıt seçeneklerine daha kolay ulaşabilir, canlı akıştan kitaplara ve üye profillerine doğrudan geçebilirsiniz. Cihaz bildirim ayarlarını ve bildirim kaydını uygulama içinden kontrol edebilirsiniz.” Publish only after native visual/authentication checks and a real iPhone APNs delivery test. The local notification test is a display diagnostic, not proof of server delivery. No version bump or submission is included. See [validation](COMMUNITY_DESIGN_VALIDATION.md).

## Book-opening animation draft (2026-11-03; native validation pending)

Proposed Turkish release note: “Kitap kapağının açıldığı yeni animasyonla okumaya geçiş artık daha akıcı. Hareketi Azalt ayarına uygun sade geçiş de eklendi.” Book detail opens the existing native reader through the Android cover/paper sequence. Reviewer steps: sign in, open a permitted book, tap Kitap Oku, inspect the cover-to-paper transition and saved reading position; close/reopen and repeat with Reduce Motion. No version bump, submission or upload is part of this source change. Publish these notes only after the native build, visual and accessibility gates in [READER_OPENING_VALIDATION.md](READER_OPENING_VALIDATION.md) pass.

## Version 1.1.1 App Store search correction (2026-10-22)

The user requested App Store submission after successful TestFlight delivery of
1.1.1 (49), with automatic public release after Apple approval. App Store Connect
confirmed **Waiting for Review** on 22 October 2026 at 23:56 Europe/Istanbul.
Submission: `29215adf-243d-4fc4-88c8-71f571ec6e46`.
**Automatically release this version** and **Release update to all users
immediately** are selected. No additional developer release approval is required.
Existing purchase settings, screenshots and reviewer credentials were preserved.
Turkish release notes saved: `AppStore/1.1.1/whats-new.tr.txt`.
Review notes describe the search correction, executed tests and device-test limits.
Evidence: `.codex-artifacts/catalog-search-testflight-20261022/appstore-1.1.1-waiting-review.jpg`
and `appstore-1.1.1-auto-release.jpg`. Submission confirms receipt by Apple;
approval and public availability remain pending.

Apple rejected the 1.1.0 upload because that
marketing version was already approved; 1.1.1 is the required patch increment.
App/core/test sources passed 467 Core, 65 native, and 3 search UI tests each on
iPhone and iPad. Packaging must preserve those exact sources and purchase behavior.
Proposed Turkish test notes: “Ana sayfadaki arama alanına dokunarak kitap arayın.
Kitaplar ekranında aramanın görünür kaldığını ve aramayı temizleyince listenin
yenilendiğini kontrol edin.”

## Version 1.0.9 App Store submission (2026-10-12)

After TestFlight delivery, the user explicitly requested public release. Version 1.0.9/build 42 was selected and submitted to App Review. App Store Connect confirms **Waiting for Review**, submission `9b547783-41e9-451c-8e3a-e058cdf3a1ac`, submitted on 12 October 2026 at 21:53 Europe/Istanbul. **Automatically release this version** remains selected, with immediate availability after Apple approval. This confirms submission, not approval or public availability. Review notes were updated to identify build 42, successful CI #167 and Codemagic build 53, and the unexecuted physical-device/live Sandbox transaction checks. Existing reviewer credentials, screenshots, pricing and purchase products were preserved. Evidence: `artifacts/release-20261012/appstore-1.0.9-waiting-review.jpg`.

## Version 1.0.9 TestFlight upload (2026-10-12; App Store submission pending)

At the user's request, TestFlight takes priority over public App Store submission. Codemagic build 53 (`3ebafec`) uploaded version 1.0.9/build 42 after 114 native unit and 26 UI tests passed with zero failures, signed Production archive creation, and production APNs entitlement verification. App Store Connect TestFlight shows build 42 as **Waiting for Review**, assigned to the existing Ekitapligim Internal Testers group (2 testers). GitHub CI #167 also completed successfully for the exact release source: https://github.com/Yeppudaa/ekitapligimios/actions/runs/38290344490 . Public App Store version 1.0.9 remains **Prepare for Submission**; it was not submitted for public release. TestFlight test notes request install-over-existing-build, session/reader/chat/cover, Sandbox purchase/restore, remaining-time and second-device/account-change checks. These device/transaction checks remain unexecuted by the agent.

Proposed Turkish What's New after native validation: “Oturumun korunması ve kitap okuma bağlantılarında iyileştirmeler yapıldı. Canlı sohbette Premium üye adları ve profil bağlantıları güncellendi. Kapağı olmayan kitaplar için yeni kitap kapağı görünümü eklendi.”

The purchase follow-up adds warnings before moving between renewable and fixed/lifetime products, prevents unnecessary new payment when lifetime is already active, and corrects lifetime expiration display. IosApi 1.0.35 carries unused fixed App Store time forward. Products, prices, signature/ownership checks and privacy categories are unchanged. The live XenForo installation-complete page confirms IosApi 1.0.35 installed successfully on 2026-10-12. Native version is now 1.0.9; local build baseline is 42 and Codemagic assigns the next available App Store build number. CI #166 passed the native code on iPhone/iPad and a clean Production build. Signed publication and physical/Sandbox follow-up are separate from that result; see `PURCHASE_FIX_VALIDATION.md`.

Turkish What's New: “Oturumun korunması ve kitap okuma bağlantıları iyileştirildi. Canlı sohbette Premium üye görünümü ve profil bağlantıları güncellendi. Kapağı olmayan kitapların görünümü yenilendi. Premium satın alma öncesindeki açıklamalar ve ömür boyu üyelik gösterimi iyileştirildi.”

Review notes draft: “Version 1.0.9 updates native SwiftUI session recovery, book-reader connection recovery, Premium chat/profile links and missing-cover presentation. StoreKit 2 warns before moving between renewable and fixed-term/lifetime products and prevents redundant new payment when lifetime is already active; existing purchase and restore verification remains in place. Use the existing reviewer account. Inspect chat member/profile links, read a permitted PDF/EPUB, and inspect Premium purchase/restore. Public HTTPS API: https://ekitapligim.com/ios-api/v1/ . IosApi 1.0.35 is installed. GitHub CI #166 passed 114 native unit tests (including 20 purchase tests) and 26 UI tests on each of iPhone/iPad, plus 353 Core tests and clean Production compilation. Physical-device and live Sandbox transactions were not executed in that CI run.”

## Version 1.0.8 App Store submission (2026-10-04)

At the user's explicit request, version 1.0.8/build 41 was submitted to App Review after the Codemagic/TestFlight upload. App Store Connect confirms **Waiting for Review** for submission `3df94232-e3e6-4c46-a788-09d540c0c6bd`. **Automatically release this version** is selected, with immediate availability after approval. This is submission evidence, not Apple approval or current public availability of 1.0.8. Existing screenshots, reviewer sign-in information, purchase products, pricing and entitlements were preserved. The IosApi 1.0.32 server installation and physical cross-device reply/reaction notification delivery remain unconfirmed; the user was asked about installation.

Turkish What's New saved: “Canlı sohbet görünümü yenilendi. Uzun mesajların tamamının görünmesi, dar ekranlarda metin düzeni ve profil fotoğrafından kişi profiline geçiş iyileştirildi. Profilde kaldığınız yerden devam et bilgisi için güncelleme sorunları giderildi.”

Review Notes saved: “Version 1.0.8, build 41 updates the native SwiftUI live chat layout and profile reading progress. Sign in with the existing reviewer account above. Open live chat to inspect full multiline messages, narrow-screen and large-text layout, and tap a member avatar to open their profile. Open a permitted book, advance the reading position, close the reader and revisit Profile to inspect Continue Reading. Reply and reaction controls use the server-provided chat API. Existing StoreKit 2 purchase/restore implementation, products and entitlements are unchanged in this update. Codemagic Production build and 102 native unit plus 24 UI tests passed with zero failures. API: https://ekitapligim.com/ios-api/v1/ Support: https://ekitapligim.com/diger/iletisim”

Evidence: `artifacts/testflight-20261004/appstore-1.0.8-waiting-review.jpg` and `APPSTORE-GONDERIMI.md` in that directory.

## Version 1.0.8 TestFlight candidate (2026-10-04)

Turkish testing note: “Canlı sohbette uzun mesaj görünümü, profil bağlantıları, alıntılı yanıtlar ve ifadeler iyileştirildi. Profilde kaldığın yerden devam et bilgisi güncellenir.” Version 1.0.8/build 41 at aacc7fa was uploaded successfully by Codemagic build 52 after 102 native unit and 24 UI tests passed with zero failures. App Store Connect shows TestFlight Waiting for Review and the existing Ekitapligim Internal Testers group (2 invites). App Store public submission remained disabled. Purchase implementation, products and entitlements are unchanged; only version/build metadata changed in configuration. Actual cross-device notification delivery remains a separate device check. Local evidence: artifacts/testflight-20261004/TESTFLIGHT-RAPORU.md.

## Version 1.0.7 (2026-10-01)

Turkish What's New saved in App Store Connect: “Kitap okuma bağlantıları ile Premium satın alma ve geri yükleme işlemlerinde güvenilirlik iyileştirmeleri.” Version 1.0.7 build 40 was uploaded to TestFlight and submitted to App Review; App Store Connect shows Waiting for Review. Codemagic Production build and native tests passed; GitHub CI #157 passed iPhone/iPad simulator tests, Production build, API/source checks and screenshot generation. The tester reported successful monthly purchase/restore and the four other current products in TestFlight. This report does not cover second-device, wrong-account, refund, expiry or notification-retry scenarios.

## Purchase reliability draft (2026-10-01; pending native/Sandbox validation)

Proposed Turkish release note after validation: “Satın alma ve satın almaları geri yükleme işlemlerinde bağlantı kesintisi sonrası toparlanma ve hesap eşitleme iyileştirildi.”

Review the five current products and legacy restore IDs with the same Ekitapligim account on a second device. A purchase linked to another app account must show the localized account explanation. Local StoreKit tests inject a verifier; TestFlight must exercise the public server with Apple-signed transactions. Do not publish this reliability claim until the gates in `PURCHASE_AND_API_AUDIT.md` pass.

## Reader draft addition (2026-09-28; pending native validation)

Turkish copy: “Tam ekran okuma alanında sepya, beyaz veya gece görünümünü seç. Kitabın yüklenirken aktarılan dosya boyutunu, sunucu toplam boyutu bildirdiğinde yükleme yüzdesini takip et. Kaldığın yerden okumaya devam et.”

Reviewer steps for the next validated binary: open a permitted PDF or EPUB from book detail or continue reading; inspect full-screen/tools and paper themes, advance the reading position, close and reopen the book. Check that settings and preview notices preserve the current position. With a large PDF, verify transfer progress, the separate preparation stage and retry behavior after a failed connection. Themes are stored only on the device. The DEBUG-only reader fixture is for development tests and is not a production feature or review-account substitute. Publish this copy only after the native gates in [READER_EXPERIENCE_VALIDATION.md](READER_EXPERIENCE_VALIDATION.md) pass; Windows core tests do not establish device appearance or App Store readiness.

## Gift wheel draft addition (pending device validation)

Turkish copy: “Hediye Çarkı'nı ücretsiz çevir, 30 güne kadar Premium süre sürprizini keşfet. Kazandığın hediye sürelerini ve son çevirişlerini uygulamada takip et.”

Reviewer steps: open **Hediye Çarkı** in the side menu. Guests can inspect the wheel and sign in; the server determines member eligibility and available spins. A successful request runs a ten-second animation before showing the server result. Test cooldown, gift wallet, history and recovering an interrupted response. This feature adds no purchase flow or external digital-purchase link. Publish this copy only after the gift-wheel release gate in `GIFT_WHEEL_VALIDATION.md` passes.

## App Information
- App name: Ekitaplığım
- Subtitle: PDF ve EPUB Kitap Okuyucu
- Primary category: Books
- Secondary category: Social Networking
- Age rating planning assumption: 13+ on iOS 26+ because the app contains user-generated forum content and private messaging. Complete the current App Store Connect questionnaire; Apple calculates global and regional ratings, so this draft is not final rating evidence.

## Promotional Text
Kitapları keşfedin, PDF ve EPUB okuyun, kaldığınız yeri eşitleyin ve Ekitaplığım okur topluluğuna katılın.

## What's New
- Giriş ve kayıt öncesinde Apple Standard EULA ve topluluk kuralları onayı zorunlu.
- Forum konuları ve tekil mesajlar, kitap yorumları, Kitap Gündemi, sohbet, özel mesajlar ve kitap isteklerinde Report / Block & Report.
- Üye profilinden Block / Unblock ve Block & Report; Engellenenler listesinden kaldırma.
- Engellenen kullanıcıların içerikleri istemci ve sunucu tarafında gizleniyor.
- Uygunsuz terim filtresi kayıt öncesi; moderatör e-posta kuyruğu, 20s hatırlatma / 24s yükseltme.
- Topluluk Güvenliği ekranı ve 24 saatlik moderasyon taahhüdü.

## Description
Ekitaplığım, Ekitapligim.com kitap kataloğunu ve okur topluluğunu iPhone ve iPad’e taşıyan native bir uygulamadır.

Kitap, yazar, yayınevi, kategori veya ISBN ile arama yapabilir; liste ve ızgara görünümleri arasında geçebilir; kitap ayrıntılarını, yorumları ve benzer kitapları inceleyebilirsiniz. Desteklenen içerikleri PDF veya EPUB biçiminde okuyabilir, okuma ilerlemenizi hesabınızla eşitleyebilir ve izin verilen kitapları çevrimdışı kullanım için indirebilirsiniz.

Kitaplığınızda okuduğunuz, okumakta olduğunuz ve favori kitapları takip edebilirsiniz. Yazar ve yayınevi dizinlerini gezebilir, kitap isteği oluşturabilir ve mevcut isteklere oy verebilirsiniz.

Topluluk bölümünde forumları ve konuları görüntüleyebilir, kullanım şartlarını kabul ettikten sonra yetkiniz dahilinde cevap yazabilir, özel mesajlarınızı yönetebilir, uygunsuz içeriği bildirebilir ve kullanıcıları engelleyebilirsiniz.

Premium abonelikler daha yüksek veya sınırsız okuma ve indirme hakları sağlayabilir. Satın alma ve geri yükleme Apple In-App Purchase ile yapılır; entitlement yalnız Apple işlemi sunucuda doğrulandıktan sonra etkinleşir.

Uygulama içinden hesap oluşturabilir, şifrenizi sıfırlayabilir, profil ve güvenlik bilgilerinizi yönetebilir ve tüm hesabınızın silinmesini başlatabilirsiniz. Hesap silme talepleri genellikle 30 gün içinde tamamlanır ve sonuç kayıtlı e-posta adresine bildirilir.

Kullanım Koşulları (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

Gizlilik Politikası: https://ekitapligim.com/yardim/gizlilik-politikasi/

## Keywords
ekitap,kitap,pdf,epub,okuyucu,kütüphane,yazar,yayınevi,forum,türkçe

## URLs
- Support URL: https://ekitapligim.com/diger/iletisim
- Marketing URL: https://ekitapligim.com/
- Privacy Policy URL: https://ekitapligim.com/yardim/gizlilik-politikasi/
- Terms of Service URL: https://ekitapligim.com/yardim/kurallar/

## Copyright
© Ekitapligim.com. All rights reserved.

## Review Notes Draft
GUIDELINE 1.2 RESUBMISSION — v1.0.1 (build 24)

- Before Sign In / Create Account: Apple Standard EULA + community rules must be accepted (controls stay disabled until accepted). Accepted terms version is recorded by the server with successful authentication.
- Visible ellipsis safety menus on UGC: forum topic rows, individual forum posts, book comments, Book Agenda posts/comments, chat messages, private messages, and book requests → Report / Block & Report.
- Forum post actions now follow XenForo's server-provided edit/delete permissions; successful moderation and deletion responses update the visible thread immediately without exposing unauthorized actions.
- Member profiles: Block, Unblock, and Block & Report. Blocked Members list supports unblock to reset the reviewer account.
- Report → XenForo moderation queue (book requests → iOS UGC event queue) with reason. Block notifies moderators and hides that author’s content immediately on the current screen; ignore list is also filtered server-side on subsequent API responses.
- One-to-one conversations with a blocked member are refused; in group chat, that member’s messages stay hidden.
- Pre-persistence filtering against administrator-managed blocked terms + XenForo spam checks; rejected content returns HTTP 422 and is never published.
- Moderator email queue (no PM bodies/tokens); 20-hour reminder and 24-hour escalation; human action within 24 hours (remove content / eject offender when required).
- Community > Community Safety: prohibited-content guidance, support contact, blocked users, 24-hour commitment.
- Production API: https://ekitapligim.com/ios-api/v1/ — Sign-In only via App Store Connect reviewer credentials. Demo report/block content is prepared on that account.
- Physical iPhone + iPad recordings of EULA acceptance, report, and block + immediate hide are attached in Notes / Resolution Center.

Ekitaplığım is a native SwiftUI iOS/iPadOS app (not a WKWebView wrapper).

Suggested review flow:
1. Login/Register: confirm EULA + rules links; Sign In stays disabled until acceptance.
2. Log in with App Store Connect reviewer credentials.
3. Community > Community Safety: prohibited content, support, blocked users, 24h SLA.
4. Forum: ellipsis on topic and on an individual post → Report, then Block & Report; author content disappears.
5. Repeat on book comment, Book Agenda, book request, chat message, and private message.
6. Member profile: Block / Block & Report; confirm hide; unblock from Blocked Members.
7. Try a blocked test phrase in a composer → rejection, content not published after refresh.
8. Continue catalog, reader, library, StoreKit with rights-cleared demo books.

Backend prerequisite: IosApi 1.0.13+ on production with non-empty `ekIosUgcModeratorEmails` and `ekIosUgcBlockedTerms`.

## Version 1.0.10 App Store submission — 2026-10-13

At the user's request, version 1.0.10/build 43 and the new six-month auto-renewable subscription were submitted together to public App Review. App Store Connect shows both **Waiting for Review** in submission `6072d278-5f92-4b53-ad13-acfb1b700c05` at 22:48 Europe/Istanbul. The three-month subscription remains in separate submission `3595d57f-0341-4783-b8b0-58a051a02552`, also Waiting for Review. Its separate six-month submission `0de1214d-00b7-4009-b9a9-abecfe3fb93a` was withdrawn solely to combine that product with the app version. The selected build is 43; reviewer notes explain both submissions and StoreKit purchase/restore. Turkish What's New: “Premium seçenekleri yenilendi: aylık, 3 aylık, 6 aylık ve yıllık abonelikler dönem sonunda otomatik yenilenir; süresiz üyelik tek seferliktir. Satın alma doğrulaması ve satın alınanları geri yükleme iyileştirildi. Kitaplığınız hep yanınızda.” **Manually release this version** is selected. Submission is not approval or public availability; live Sandbox and physical-device purchase/restore checks remain open. Evidence: `artifacts/purchase-recheck-20261013/appstore-1.0.10-submitted.png`.

## 1.0.10 TestFlight review draft — 2026-10-13

Four renewable Premium intervals (1/3/6/12 months) and single-payment lifetime. Restore explicitly synchronizes with Apple before verifying entitlements, so purchases from another device can be discovered even when a local monthly subscription exists. A paid transaction awaiting verification prevents starting another payment; users see recovery guidance and can restore. Existing non-renewing purchases keep their original rights. Native, server and deployment evidence is recorded in SUBSCRIPTION_RENEWAL_VALIDATION.md. This was the original TestFlight-only scope; the later public submission request and outcome are recorded above.

## In-App Purchase Review Notes
Subscription group: `ekitapligim.premium`

Product IDs:
- `com.ekitapligim.app.premium.monthly`
- `com.ekitapligim.app.premium.quarterly`
- `com.ekitapligim.app.premium.semiannual`
- `com.ekitapligim.app.premium.yearly`
- `com.ekitapligim.app.premium.lifetime`
- `com.ekitapligim.app.premium.vip`

The four approved subscriptions auto-renew at their own intervals until cancelled. They are in one group at service level 1. Lifetime and VIP are one-time non-consumable purchases. Earlier `three_months`, `six_months`, and `yearly_once` purchases retain their original non-renewing terms and restoration support. [Current Türkiye price schedule](#premium-and-vip-pricing--6-december-2026)

2026-10-13 update: IosApi 1.0.36 was deployed and the new product records were created and submitted in App Store Connect. Complete the [rollout and Sandbox checks](SUBSCRIPTION_RENEWAL_VALIDATION.md) before manual public release. Store approval and real transaction validation cannot be inferred from local StoreKit configuration.

Turkish plan descriptions: monthly “Her ay yeni kitaplarla tanışın.”; three months “Kitaplığınız hep yanınızda.”; six months “Sevdiğiniz hikâyelere daha çok zaman ayırın.”; yearly “Bir yıl boyunca keşfedin, okuyun, ilham alın.”; lifetime “Okuma yolculuğunuzda Premium hep sizinle.” Renewal intervals, charging and cancellation terms remain visible separately before purchase.

The app displays localized names and prices returned by StoreKit. It provides purchase, restore, Manage Subscriptions, Terms, Privacy Policy, and auto-renewal disclosure. A verified Apple transaction JWS is sent to the backend; premium is not granted for unverified or server-rejected transactions.

## App Review Reply Draft (Resolution Center)

Hello App Review Team,

Thank you for your review and for the clear guidance under Guideline 1.2 – Safety – User-Generated Content.

We have revised the app and our backend moderation controls, and we are resubmitting a new binary (version 1.0.1, build 24).

How we address Guideline 1.2:

1. EULA / Terms before login or registration
Users must view and accept the Apple Standard EULA and our community rules before Sign In or Create Account can continue. Acceptance is required in the login/register UI, and the accepted terms version is recorded by our server with a successful authentication request.

2. Filtering objectionable content
New and edited user-generated content is checked against an administrator-managed blocked-terms list and XenForo spam checks before it is saved. Rejected content returns an error to the user (HTTP 422) and is not published.

3. Flagging / reporting
Visible Report controls are available on user-generated content surfaces, including forum topic rows, individual forum posts, book comments, Book Agenda posts and comments, chat messages, private messages, and book requests. Reports are sent to our moderation queue with a reason.

The latest binary also uses XenForo's server-provided permissions for individual forum post actions and updates the visible thread immediately after a successful moderation or deletion response.

4. Blocking abusive users
Users can Block and Block & Report from content menus and member profiles. Blocking notifies our moderation team and immediately removes that user’s content from the reporting user’s feed. Blocked users are also filtered server-side on subsequent API responses. Users can unblock from the Blocked Members list. One-to-one conversations with a blocked member are refused; in group conversations, the blocked member’s messages remain hidden.

5. Acting within 24 hours
Moderators receive queued email notifications for open reports (without private message bodies or tokens). Open reports trigger a reminder at 20 hours and escalation at 24 hours. We act on objectionable content reports within 24 hours by removing the content and ejecting the user who provided the offending content when required.

Where to verify in the app:
- Login / Register: EULA and community rules acceptance (button remains disabled until accepted)
- Community > Community Safety: prohibited-content guidance, support contact, blocked users, and the 24-hour moderation commitment
- Forum topics and posts, Book Agenda, chat, messages, and Book Requests: ellipsis menu → Report / Block & Report
- Member profile: Block / Unblock and Block & Report
- Blocked Members: unblock to reset the reviewer account

Review environment:
- Public HTTPS API: https://ekitapligim.com/ios-api/v1/
- Reviewer Sign-In credentials are provided only in App Store Connect Sign-In Information
- Prepared demo content for report/block testing is available on the reviewer account

We have attached (or will attach) physical-device screen recordings for iPhone and iPad that demonstrate:
- EULA / terms acceptance before login or registration
- Flagging objectionable content
- Blocking an abusive user and immediate removal of that user’s content from the feed

Please let us know if you need any additional information.

Thank you,
Ekitapligim Team

### App Review Information → Notes (short)

Guideline 1.2 resubmission — v1.0.1 (build 24).
Before login/register: EULA + community rules must be accepted.
UGC: Report and Block & Report on forum topics/posts, comments, Book Agenda, chat, messages, and book requests. Member profile Block / Block & Report. Blocking notifies moderators and hides content immediately (client + server).
Filtering: objectionable terms screened before save (HTTP 422 if rejected).
SLA: moderator emails; 20h reminder / 24h escalation; human action within 24 hours.
API: https://ekitapligim.com/ios-api/v1/
Sign-in: use App Store Connect reviewer credentials.
Physical iPhone + iPad recordings of EULA, report, and block flows are attached in Notes / Resolution Center.

## Screenshot Checklist
- Home with live catalog statistics.
- Catalog grid with real covers and filters.
- Book detail with related books and comments.
- PDF reader with progress/bookmark.
- EPUB reader with progress.
- Library shelves and secure downloads.
- Community forum/thread and report/block actions.
- Profile and Giriş ve Güvenlik.
- Premium plans with real localized StoreKit prices.
- Account deletion disclosure and confirmation.

## App Privacy Draft
- Tracking: No.
- Contact Info / Email Address: linked, app functionality.
- Contact Info / Other User Contact Info: linked, app functionality; optional profile website.
- Location / Coarse Location: linked, app functionality; optional user-entered profile location, not device GPS.
- Identifiers / User ID: linked, app functionality.
- Purchases / Purchase History: linked, app functionality.
- Usage Data / Product Interaction: linked, app functionality; library, progress, downloads, notification activity.
- User Content / Other User Content: linked, app functionality; profile text, comments, posts, requests, reports, and private messages.
- Other Data: linked, app functionality/security; retained IP address, user-agent/device-session and security records described by the published privacy policy.
- Diagnostics: not collected by an app analytics/crash SDK in the current binary.

## AI Assistant draft addition (pending release validation)

Turkish feature copy: “AI Asistan ile kitap keşfet, okuma tercihlerine uygun öneriler al ve kitaplar hakkında sorular sor. Kullanım hakları üyelik durumuna göre sunucu tarafından belirlenir.”

Reviewer steps: open AI Asistan in the side menu or floating launcher; verify remaining daily quota; send a book question; open a recommended book and return; inspect/delete history. Test a guest, standard member and entitled member. Confirm server-disabled features remain hidden and exhausted quota blocks suggested prompts as well as the composer. Any data-changing AI proposal must show a preview and require confirmation. No external digital purchase prompt is added.

Do not submit this addition until SwiftUI build/UI/accessibility evidence and live account/group checks in AI_ASSISTANT_VALIDATION.md pass.
## Live chat/profile draft addition (2026-10-03, pending native/staging checks)

“Canlı sohbette mesajları alıntılayarak yanıtlayın, sitenin ifadeleriyle tepki verin ve profil fotoğrafından okurun profilini açın. Sohbet etkileşimi bildirimleri yalnızca mesajınıza verilen yanıt ve ifadelere yöneliktir. Profilinizde güncel okuma konumundan devam edin.”

Reviewer checks: use two accounts in a live room, verify multiline text and narrow/large-text layout, quote/cancel/send, select/change/remove a configured reaction, and follow the avatar/profile route. Verify exactly the intended author receives reply/reaction APNs, while ordinary messages, mentions and Siropu private/external chat do not create chat APNs. Verify current profile reading progress after closing/reopening the reader and account changes. Existing purchase flow/configuration is unchanged. Do not publish this copy until the gates in `CHAT_PROFILE_STABILITY_VALIDATION.md` pass.
