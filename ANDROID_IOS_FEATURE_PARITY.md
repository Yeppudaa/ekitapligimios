# Android To iOS Feature Parity

## Android 1.2.88 (101) local changes after iOS build 57

See [the screen comparison](WINTER_2027.md) and [checks and limitations](IOS_INTERACTION_AUDIT.md). The drawer removes Forum in both themes while preserving direct links. Reader profiles, account cards, the assistant, directory picks, book agenda and chat have new native presentations. A matched iPhone and iPad screenshot review is still pending.

## Android 1.2.87 (100) seasonal appearance

[Winter 2027](WINTER_2027.md) covers the seasonal iOS screens, the 14-book shelf, centered cover preview, accessibility behavior, manual rollback, and validation limits. iOS retains native navigation, search, reader, download and checkout flows.

## Premium avatar frame (2026-11-03)

The Android book-emblem gold frame is implemented in native SwiftUI on own profile, members and visited member profile. It uses the same geometry, 4.8-second continuous light sweep and 3.4-second sparkle timing. Premium verification follows the username. Visited membership comes from that member's existing server role. REA APK evidence, 535 passing core tests and pending native device checks are recorded in [PREMIUM_AVATAR_VALIDATION.md](PREMIUM_AVATAR_VALIDATION.md).

## Agenda media update (2026-11-03)

Native iOS now includes agenda photos on the home preview, feed and detail, plus a swipeable multi-image display. The existing composer adds a system photo picker, preview, replace/remove and atomic image+text publishing (including photo-only standard posts). The iOS-specific API 1.0.40 extends existing routes; shared Android code and agenda ordering are unchanged. Upload permissions/limits come from XenForo and server support fails closed. Source/offline regression coverage is recorded in [AGENDA_MEDIA_VALIDATION.md](AGENDA_MEDIA_VALIDATION.md); physical device and live server parity are not yet verified.

## Author / publisher scenic design and matching batches (2026-11-03)

The supplied Android screenshots and current `SiteDirectoryScreen.kt` now guide dedicated native scenic headers, integrated search/alphabet cards and illustrated directory rows. Letter loads collect at least 30 new matching entries or exhaust server pages, rather than stopping at the first one or two matches. Subsequent batches have no total-result cap; whole-page overflow is retained. Existing directory-to-books navigation is unchanged. Native screenshot/build verification is pending macOS; see [scoped validation](DIRECTORY_DESIGN_VALIDATION.md).

## Profile editor and directory letters (2026-11-03)

Android `ProfileEditScreen.kt` now guides the native profile editor's full-width cover, avatar, cream/green cards, labelled fields, activity switch and save button. Existing account navigation and endpoint contracts are preserved. Authors/publishers now send the selected initial through the existing search endpoint and page past nonmatching contains-search candidates; Turkish initials, query intersection, stale responses and retry are covered. 510 Core tests passed in normal/clean optimized runs and 21 actual-model tests passed with the portable Combine shim. Native build, rendering, PhotosPicker and UI tests remain pending macOS. [Evidence and runner](PROFILE_DIRECTORY_VALIDATION.md).

## Guest/community screens and notification diagnostics (2026-11-03)

Updated Android guest/login, messages and member/profile source/screenshots now guide the native cream/green SwiftUI screens. Google actions precede credentials; search/sort remain reachable for empty member results. Activity actor/book labels and cards route independently, including audiobook IDs. Notification permission now starts APNs registration from the settings screen, foreground rechecks it, and device status distinguishes banner permission, server registration and a local display test. Cold-start taps and token/account races are guarded. 504 Core and 10 portable manager tests passed; native rendering, Google flows and actual iOS push delivery remain pending. See [scope and evidence](COMMUNITY_DESIGN_VALIDATION.md).

## Book-opening animation (2026-11-03)

Book detail's signed-in read action now uses the native cover lift, left-edge perspective hinge, expanding theme-colored paper and 2160 ms reveal from Android `ReaderOpeningTransition.kt`. The displayed cover/window are captured transiently to keep the source image and position stable. A cancellable clock, account-change dismissal, close/VoiceOver escape and a reduced-motion crossfade protect the handoff into the existing PDF/EPUB reader. The second source review preserves an already mounted reader when a child notice interrupts the transition and guards empty/invalid layout measurements. 495 Core tests passed in normal and clean optimized builds, including the extracted geometry; native iPhone/iPad builds, authored visual/UI tests and device appearance remain pending on Windows. See [validation and native runner](READER_OPENING_VALIDATION.md).

## Native personal audiobook comments (2026-10-18)

Profile's audiobook-comments action now opens a native SwiftUI personal list and native audiobook detail pages. The server selector matches the website's `filter=comments&audio=1` semantics through AudioBooks `ProfileLibrary::comments`; generic forum history is not substituted. Requires IosApi 1.0.38 deployment. Core/controller/model tests run offline; iOS navigation and narrow-device UI checks remain pending. See [validation](AUDIO_COMMENTS_VALIDATION.md).

## Modern native design and audiobooks (2026-10-17)

Current scope, protected purchase/authentication areas, native audiobook contracts and executed/pending validation are tracked in [MODERN_ANDROID_IOS_PARITY.md](MODERN_ANDROID_IOS_PARITY.md). Historical pass counts below do not validate this update. The new test-only Codemagic workflow captures real iPhone/iPad SwiftUI evidence without publishing.

## Session, chat and cover corrections (2026-10-12)

Compared with the user's Android checkout at `C:\Users\Monster\Downloads\startdesign (1)` and the rendered local `sosyolojik-dusunmek.4326` page. Native iOS now uses the site's cream/teal title-and-author artwork for missing or failed cover images across catalog, home, book details, library, profiles and other book cards. Real cover images retain their existing rendering.

Live chat uses the site's gold crown/name treatment for premium senders while retaining staff presentation. Verified upgrade-announcement names open the recipient's native profile. Older API responses remain readable. The native app shares token refresh with reader downloads; the standalone iOS backend ports Android's bounded lost-refresh-response recovery. Billing, membership grants and Android files are unchanged. Executed tests and pending iPhone/iPad visual checks: [SESSION_CHAT_COVER_VALIDATION.md](SESSION_CHAT_COVER_VALIDATION.md).

## Reader experience update (2026-09-28)

The native reader follows Android `ReaderScreen.kt` with sepia (`#F4ECD8`), white and night paper themes, full-screen presentation, collapsible reading tools and page status. PDFKit retains continuous/paged reading, zoom, bookmarks, thumbnails and saved-page restoration; Readium retains EPUB CFI restoration. The paper choice is a local app preference. Continue-reading selection and server progress contracts remain unchanged.

Large files download directly to disk with actual byte counts and a percentage when the server supplies a total size; unknown sizes use an indeterminate indicator. Validation/opening are separate visible stages, base64 book envelopes decode in bounded chunks, and file-backed PDF preparation runs off the main actor. Retry messages distinguish connection, timeout and storage failures.

Current evidence: `Scripts/swift-test-windows.ps1` passed **287 XCTest tests (14 new)** and the workspace audit passed. A DEBUG-only native reader fixture and iOS tests were added but have not run on this Windows host. Native clean/release builds, iPhone/iPad screenshots, accessibility and large-file/resume scenarios remain pending; earlier dated counts below are historical, not validation of this update. See [READER_EXPERIENCE_VALIDATION.md](READER_EXPERIENCE_VALIDATION.md).

## Gift wheel addition (2026-09-27)

Native code follows Android `GiftWheelScreen.kt`: violet/gold 12-slice Canvas disc with fixed rim/hub/pointer, reader-club hero, spin/recovery/login states, gift wallet, prize legend, winners, instructions and history. Same separate PremiumWheel API, server-awarded result and 10-second motion curve. Side-menu and web/native route support added; iPad stage adapts to two columns. API/state/motion tests executed; iPhone/iPad screenshot parity remains unverified on this Windows host. See `GIFT_WHEEL_VALIDATION.md`. This addition does not inherit earlier visual sign-off and does not change purchases.

## Executive gap report (2026-08-24)

Automated gate (2026-08-26): `.\Scripts\parity-audit.ps1` → **PASS=303, WARN=1, FAIL=0** (133 Swift tests, 62/62 routes, prod smoke + auth mutations). IosApi **v1.0.5** live. Only remaining WARN: Mac visual screenshots.

| Core UGC/library flow | iOS code | ios-api/v1 contract | Prod verification | Blocker |
|---|---|---|---|---|
| Book requests create/vote | ✅ | ✅ `book-requests` | Unauth POST **401**; auth create + vote **PASS** | — |
| Forum topic create | ✅ guest sheet matches Android | ✅ `forums/:id/threads` POST | Unauth POST **401**; auth create **PASS** | — |
| Forum reply | ✅ | ✅ `threads/:id/posts` POST | GET **200**; unauth POST **401**; auth reply **PASS** | — |
| Chat send | ✅ | ✅ `chat/rooms/:id/messages` | Unauth POST **401**; auth send **PASS** | — |
| Book agenda post | ✅ | ✅ `book-agenda` POST | Unauth POST **401**; auth post **PASS** (429 retry) | — |
| Book comments | ✅ | ✅ `books/:id/comments` POST | Unauth POST **401**; auth create **PASS** | — |
| Shelf sync | ✅ | ✅ `me/library` PUT | Unauth PUT **401**; auth PUT **PASS** | — |
| Screen appearance | ✅ in-repo (heroes, copy, gold-trim forum cards, library meta, vote controls) | N/A | No screenshot evidence | Mac/Xcode side-by-side |

### Prod UGC write-route probes (no auth)

Public smoke probes every scoped write route without credentials. Expected: **HTTP 401/403** (route exists, auth enforced).

| Route | Prod status |
|---|---|
| `POST book-requests` | ✅ 401 |
| `POST book-agenda` | ✅ 401 |
| `POST books/:id/comments` | ✅ 401 |
| `PUT me/library/:id` | ✅ 401 |
| `POST chat/rooms/:id/messages` | ✅ 401 |
| `POST threads/:id/posts` | ✅ 401 |
| `GET threads/:id/posts` | ✅ 200 |
| `POST forums/:id/threads` | ✅ 401 |

### Next actions (in order)

1. **Visual (only blocker):** On Mac, capture side-by-side screenshots for all 10 scoped screens (see `.\Scripts\visual-parity-checklist.ps1`).
2. Save PNGs under `release-archive/visual-parity/ios/` and `release-archive/visual-parity/android/`.
3. Copy `release-archive/visual-parity/manifest.example.json` → `manifest.json`, set each screen `"pass": true`, run `.\Scripts\verify-visual-parity-evidence.ps1` then `.\Scripts\parity-audit.ps1` (expect **WARN=0**).
4. **Status:** `.\Scripts\parity-completion-report.ps1` prints GOAL STATUS when manifest verifies.

### In-repo locks (2026-08-24)

- Chat composer matches Android `ChatScreen`: read-only/no-permission keep title **Bu oda okuma modunda**; `canSend == false` still shows the field.
- Library cards: VoiceOver hint **Kitap detayını aç**, cover **… kapağı**; avatars **… profil resmi**.
- Copy tests lock remaining scoped Android strings: chat **Önceki mesajları göster** / **YÖNETİCİ** / **MODERATÖR** / edited suffix, forum **Forum görseli**, shelf **Okuyorum** / **Okudum**, agenda **Doğrulanmış**, agenda composer validation, book-request **Yazar**.
- Copy tests also lock Android **Kitap Künyesi** / **Benzer Kitaplar**, agenda tabs (**Sana Özel**), chat hero/welcome, and forum report description.
- Book detail share matches Android: 48pt gold-bordered round back/share in a custom top bar; payload is `pdfUrl` or `https://ekitapligim.com/threads/{id}/` plus `title — author`.
- Forum thread list error retry matches Android: **Yeniden dene** (`commonRetryAgain`).
- Agenda guest tabs match Android: locked tabs stay tappable, subtitle **Giriş gerekli**, tap opens login; sign-in switches to the personal tab.
- Agenda composer prompt matches Android: 42pt teal edit glyph in a mint circle and a trailing forward arrow, not the profile avatar.
- Agenda comments match Android: 38pt mint avatar, white 15pt card, purple reaction score, trailing reply submit, teal guest Giris yap.
- Agenda composer sheet matches Android: 22pt heavy title, type chips, outlined book picker, full-width purple Paylas with send glyph, no navigation toolbar.
- Book request and forum topic create match Android AlertDialog: compact sheet, rounded fields, trailing Iptal/Gonder (or Olustur), no Form navigation stack.
- Chat read-only/no-permission composer matches Android: 42pt teal visibility tile and inline ChatInk/ChatMuted copy, not a cream announcement card.
- Chat composer bar matches Android: white 22pt top-rounded surface with full ChatBorder, not a 1pt hairline divider.
- Chat welcome ready fill matches Android `ChatWelcomeNote` (`0xEAF8F7`), avatars are 35pt, and load-older uses a History glyph on 12pt corners.
- Chat loading/empty states match Android: spinner card with live-connection subtitle, Forum-icon empty card, and empty rooms no longer reuse the reconnect error chrome.
- Forum empty states match Android: 48pt Forum glyph on the thread list and centered muted empty-post copy without card chrome.
- Agenda empty/error cards use Android AutoStories 34pt chrome; load-more is 14pt purple; load-more failures show the cream Yeniden dene inline error.
- Book comments omit an empty-state string; Android `PremiumCommentsSection` shows none.
- Run gate: `.\Scripts\parity-audit.ps1`.

### Completion audit (2026-08-26)

**Goal remains open** until Mac visual checklist is executed with side-by-side screenshots.

| Requirement | Evidence | Status |
|---|---|---|
| iOS code parity for 7 scoped flows | `parity-audit.ps1` static checks **303 PASS** | **Done** |
| ios-api/v1 route contracts | 62/62 PASS (same gate run) | **Done** |
| Public prod smoke (UGC routes fail closed) | All scoped writes → **401**; `GET threads/1/posts` → **200** | **Done** |
| Auth mutation smoke (create/vote/post/send/PUT/reply) | `parity-audit.ps1` **exit 0**, ExerciseMutations PASS | **Done** |
| Automated unit tests | 133 PASS (same gate run) | **Done** |
| Visual screen parity | `visual-parity-checklist.ps1` not executed on Mac | **Not verified** |

Latest gate: **PASS=303 WARN=1 FAIL=0** (only WARN = Mac visual manifest). When complete: copy `release-archive/visual-parity/manifest.example.json` → `manifest.json` with PNGs and `pass: true` → audit **WARN=0**.


| Area | Android Evidence | iOS Target | Status |
|---|---|---|---|
| Home | `HomeScreen.kt`, stats API | Native SwiftUI home | Hero card, stats, continue reading, Keşif Merkezi, Kitap Gündemi rail, daily/newest/popular rails, chat preview, live activity card, and request center implemented |
| Kitap Gündemi | `BookAgendaScreen.kt`, `/book-agenda` | Native feed, composer, comments, reactions | Native tabs/filters, post types, detail/comments, create/edit/delete, detail follow action, explicit comment focus, account/query response isolation, server permission fidelity; [validation](BOOK_AGENDA_VALIDATION.md) |
| Okur Sohbeti | `ChatScreen.kt`, `/chat/rooms` | Native room tabs and message bubbles | Native rooms, 5s poll, guest read-only mode, admin/mod badges |
| Canlı Akış | `LiveActivityScreen.kt`, `/live-activity` | Native activity feed | Native cursor pagination and type-colored activity rows |
| Navigation shell | `AppMobileMenu.kt`, 6-tab bottom bar | Matching menu and tabs | 6-tab bar (Ana Sayfa, Katalog, Yazarlar, İstekler, Forum, Profilim) plus 14-item drawer with unread badges |
| Profile | `ProfileScreen.kt`, hero/stats/tabs/quota cards | Android-identical Profilim | Hero, stat band, 6 tabs, reading goal, quota cards, action grid, premium card, membership info, logout/delete |
| Library | `LibraryScreen.kt`, `/me/library` | Shelves matching Android tab indices | 5 tabs (Okuyorum, Okuyacağım, Okudum, Favoriler, İndirmeler) with `library/{tab}` routing |
| Search/filter | API query support | Native search/filter | Catalog and directory search plus advanced catalog filters implemented |
| Authors/publishers | `SiteDirectoryScreen.kt`, directory routes | Native directories and books | Native searchable/paginated directory and books flow implemented |
| Book requests | `SocialScreen.kt`, `/book-requests` | Request/vote flow | Native list/create/vote flow and backend limits implemented |
| Forum | Forum screens and XenForo routes | Forum list/topic/detail/reply | Native forum list, thread list/detail, reply, terms gate and reporting implemented |
| Members | `MembersScreen.kt`, member/follow routes | Directory/profile/follow/block | Native searchable directory, profile, follow and block implemented |
| Messages | `MessagesScreen.kt`, conversation routes | Conversations | Native list/detail/new conversation/reply implemented |
| My comments | `MyCommentsScreen.kt`, `/me/comments` | Authenticated comment history and thread navigation | Native paginated comment history with forum-thread navigation implemented |
| Notifications | Notifications controllers and `AppRoutes.routeForNotification` | Native notification center and target routing | Native list/read actions plus site-matching XenForo alerts (forum, messages, chat, Kitap Gündemi, profile visits) with trusted navigation |
| Universal links | `AppRoutes.routeFromWebUrl` | Associated-domain native routing | `.onOpenURL` validates Ekitapligim URLs and opens native book/thread/forum/directory/request destinations |
| Profile/settings | Profile and identity screens | Profile edit/settings/privacy/account access | Native profile/settings/privacy, registration, password reset, re-authenticated email change, and re-authenticated password change with mobile-session rotation implemented |
| Account deletion | MobileApi endpoint exists | Settings flow using endpoint | Re-auth confirmation UI added |
| Premium | Google Play Billing | StoreKit 2 + server verification | StoreKit 2 and verified IosApi backend at `/ios-api/v1/billing/app-store/verify`; Apple sandbox evidence remains |
| Google login | `AuthGoogle.php` | Sign in with Apple parity requirement | Sign in with Apple implemented; signed-device evidence remains |
| Blocking users | Not found as complete mobile route | Required UGC feature | iOS UI + backend scaffold added |
| Reporting content | Book issue report exists; post report appears Android-side | Required UGC feature | iOS UI + backend scaffold added |
| Terms acceptance | XenForo terms expected for UGC | Native terms acceptance before posting | iOS UI + backend scaffold added |

## Assumptions
- PDF and EPUB reader sources are quota-authorized through the existing Android-compatible reader session API, downloaded to protected temporary storage, signature-validated, and opened natively with PDFKit/Readium. Google Drive preview/share URLs are resolved to binary downloads. PDF supports continuous/paged layouts, page scrubbing, thumbnails, bookmarks, and saved-position restore.
- Ekitapligim includes user-generated forum content through XenForo.
- Premium affects online reading/download quotas and may be a digital subscription on iOS.

## AI Assistant addition (2026-09-06)

Native SwiftUI coverage includes anonymous/member conversations, history deletion, contextual book questions, structured recommendations/evidence/comparisons/follow-ups, personalized preferences, weekly digest preferences, published collections, book profiles and explicit pending-action confirmation. Collection/profile/digest visibility follows the server's feature flags. The side menu, reserved-space floating launcher and book-detail entry preserve the six existing primary tabs. The reader, login, premium screens and assistant suppress the root launcher.

The UI is implemented and local core tests execute on Windows. Device screenshots, SwiftUI builds and live member/group parity require the evidence recorded in AI_ASSISTANT_VALIDATION.md; this entry is not an App Store readiness claim.
## Chat and profile update (2026-10-03)

Native iOS chat now includes full multiline message layout, avatar/member navigation, a cancellable quote composer, configured XenForo reactions and reaction counts. Permission checks and room/account request isolation are enforced. The list refreshes visible historical reaction/edit state as well as new message IDs every five seconds while active. IosApi 1.0.32 also returns the saved visitor reaction immediately and supports web sprite metadata. The compatible interaction routes and targeted room-interaction APNs remain in place; Android source and `/mobile-api/` are unchanged. Live read-only iOS/Android API comparison matched reaction data on 40 common messages on 2026-10-04; physical iOS/Android/web write-to-display testing is still required.

Profile continue-reading now publishes restored metadata immediately, rejects older overlapping library responses and refreshes on account/foreground changes. Same-account token rotation preserves reader state. Profile and home labels wrap on narrow widths. Portable core/backend checks are documented in `CHAT_PROFILE_STABILITY_VALIDATION.md`; native device and visual parity checks remain pending macOS/iOS.
