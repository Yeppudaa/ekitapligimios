# Premium checkout: card (iyzico) and App Store (2026-12-06)

The product owner chose to offer both payment methods on iOS:

- **Kredi kartı ile öde** — the website's iyzico checkout and subscriptions as in Android 1.2.88.
- **App Store ile öde** — StoreKit 2 purchase and server-verified restoration of subscriptions and permanent purchases.

App Review risk: The embedded card checkout for digital membership can block App Review in Türkiye under
Guidelines 3.1.1 and 3.1.1(a). The owner chose to keep both buttons. Disclose both payment methods in
the reviewer notes. [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#payments)

## iOS 1.1.7 (57) card payments

The Turkish copy follows the Android checkout, subscription consent, plan comparison and membership center. StoreKit retains its own provider name, prices, disclosures, purchase, restore and management actions.

The catalog and single purchases use `/iyzico/mobil`. Lifetime and VIP are single purchases. For these two plans the client supplies Türkiye and the city followed by Türkiye as the two extra website billing fields. The four recurring intervals use authenticated form POSTs to `/iyzico/mobil-abonelik`. The account must match before and after each request.

| Operation | Contract |
| --- | --- |
| `upgrade_options` | Read current term, eligible target prices and blocked status. Recheck before payment. |
| `subscription_start` | Send plan ID, expected amount in minor units, four buyer fields and explicit recurring consent. |
| `upgrade_stop`, `upgrade_start` | Match the source, plan, mode, end date and target. Require separate stop confirmation where necessary. Recheck the new quote and require immediate switch and recurring consents. |
| `subscription_status` | Only ACTIVE followed by account synchronization can confirm access. Resume only an unfinished PENDING form before provider return. |
| `membership_center` | Read summary, subscriptions, history filters and pages. |
| `membership_refresh`, `membership_card`, `membership_stop` | Bind actions to the subscription ID, expected status and paid-through date. Require confirmation to turn off renewal. |

Provider HTML stays in memory. The bank callback goes through `/abonelik-ve-odemeler/donus` before `/iyzico/mobil-sonuc`. The app verifies the result on the server. Test fixtures do not charge a card or stop a real renewal.

## Flow
1. Plan cards are radio options; the yearly plan is preselected. Each card shows the website (TRY) price.
2. The selected plan expands to show the two methods with separate prices and localized billing terms.
3. Card: invoice form (name, surname, mobile, city) → iyzico page in a non-persistent
   WKWebView → iyzico returns to `/iyzico/mobil-sonuc`, the page closes and the order is checked.
4. The order card (open, waiting, paid, failed, expired) appears above the plans while an order exists.
   A paid order reloads `me/subscription`; "Üyeliği eşitle" retries if the tier is not active yet.
5. VIP Destekçi offers the same two buttons on its card.

## Code
- Core (tested on Windows): `IyzicoCheckout.swift` (models, URL/navigation rules, TRY formatting, errors),
  `IyzicoCheckoutRepository.swift` (`/iyzico/mobil`, `ms_at_` bearer, refresh on 401, no cookies or
  redirects), `IyzicoCheckoutController.swift` (state machine, serialized requests, account isolation,
  same client key on retry), `PremiumOffer.swift` (pairs website plans with StoreKit products).
- App: `IyzicoCheckoutModel`, `IyzicoCheckoutViews.swift` (form, payment page, result, order card),
  `PremiumCheckoutPanel` / `PremiumAppStoreButtonLabel` in `PremiumDesign.swift`, VIP card card-button.
- The server needs no change: IosApi and MobileApi share the `ms_at_` session table and `MeSubscription`.

## Rules kept from Android
- The initial hosted URL accepts `cpp.iyzipay.com?token=…`, `cpp.iyzipay.com/?token=…`, or a `/checkoutform` URL from `api.iyzipay.com`. Production and sandbox use distinct hosts. Build 54 rejected the first form and displayed a connection error after invoice submission. [iyzico Checkout Form example](https://docs.iyzico.com/en/payment-methods/checkoutform/cf-implementation/cf-sample-imp.)
- Single-payment WebView uses HTTPS. On ekitapligim.com only `/iyzico/donus` loads and `/iyzico/mobil-sonuc` closes the page.
- A page that does not render in 45 s, an HTTP error or a crashed web process shows "Ödeme sayfası yüklenemedi".
- The result stays visible for a newly paid order while the membership syncs. Historical paid orders are shown while their plan is active.
- Membership is never granted by the app; only the server's verified order status counts.

## Validation

- Codemagic build 23 verified the signed Production IPA for commit `2eec884`, version 1.1.5 build 54. The Core suite passed 603 tests. The native StoreKit and layout suite passed 33 tests, and the iPhone UI test verified both VIP payment options, the invoice form, and the disabled payment action before billing details are complete. [Codemagic](https://codemagic.io/app/6a5221a644ecae83eeea61ec/build/6b156fbbdbe73ff72bf19314)
- App Store Connect shows build 54 as Testing for Ekitapligim Internal Testers. The six current App Store payment products are approved. [TestFlight build](https://appstoreconnect.apple.com/teams/5349caa7-6ba1-477f-ba50-1f52e9446819/apps/6789584323/testflight/ios/bcaaac8e-fa44-4c33-bf73-568496468d94)
- Windows Debug and clean Release Core, source and accessibility audits, and the library, reader transfer, chat, notification and social state harnesses passed. The API route source audit matched 74 paths. The local XenForo mirror lacks `me/audio-comments`. Production returned 401 for that protected route without an account.
- The production guest catalog returned all six expected TRY amounts. The reviewer login returned HTTP 403.
- The iyzico controller keeps a newly paid order visible while membership propagates and retries the same hosted page without creating a new order. Account changes discard payment state and bearer refresh uses the rejected token.
- An offline HTTP-to-controller regression covers authenticated invoice submission, opening the hosted URL, callback followed by pending status, and membership synchronization after the server reports paid. The WebView recognizes the first-party result during redirects and in embedded frames.
- Codemagic gates the 1.1.5 TestFlight archive on Core tests, native StoreKit tests, Premium layout checks, and opening the VIP invoice form from the paired payment buttons. The signed IPA is verified before TestFlight upload.
- In TestFlight, use an Apple sandbox account to verify subscription purchase and restore. With an iyzico sandbox merchant profile, verify successful and rejected 3‑D Secure, closing the hosted form, resuming an open order, and membership activation. Compare the verified status with the signed-in account's membership and confirm that an unresolved payment blocks starting a second one.

## Android design refresh (2026-12-06)

The selected plan is the dark scenic card (gold radio, daily download badge, two benefits). The payment
methods sit right under it with no separate summary box: gold card button with a shield note, outlined
App Store button with an info note, then the outlined "Satın almaları geri yükle" pill. The restore row in
the actions list only appears when no plan can be shown.
