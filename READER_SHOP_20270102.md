# Reader shop and Jeton (1.1.9)

## What is native
- Frames, portraits, lettering and panoramas on every avatar, name and profile (`ReaderStyle.swift`, `ShopPicture.swift`).
- Wallet card, daily Jeton card, reward messages, one-touch book vote and promoted requests.
- One `ReaderShopModel` serves all screens. It asks again every 30 to 60 seconds for visible readers and right after the shop closes.

## What stays on the website
Prices, purchases, balances and the shelf on a profile. `ShopBrowser` shows `magaza/`, `magaza/cuzdan/`, `magaza/premium/`, `magaza/kazan/` and the promotion window of `book-requests/`. Every other address opens the matching native screen.

`mobil-magaza/` on the server exchanges the app's bearer token for a web session and answers the summary, vote and activity requests. **It must be live before this version is released.**

StoreKit and the existing iyzico Premium checkout are unchanged.

## App Review
Jeton is bought on the website through iyzico. State this in the reviewer notes and check the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#payments) before submission.

## Checks
Core tests run on Windows. SwiftUI screens need the `ios-reader-shop-validation` Codemagic workflow, which tests on iPhone and iPad and publishes nothing.
