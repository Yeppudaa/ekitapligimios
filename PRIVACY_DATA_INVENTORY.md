# Privacy Data Inventory

## Reader shop and Jeton (1.1.9)

The shop, wallet and earning pages are the website's own pages inside one WKWebView. The bearer token is sent once in an Authorization header to the first-party bridge, never in an address. The resulting web session lives in a non-persistent data store and is dropped on sign-out. Card numbers are entered only on the payment provider's page.

While the app is on screen the first-party site receives one signal per minute of activity, so active time can earn Jeton. It contains the account and the last reward number, no touch positions or page contents. The server measures the time. The device stores only the day on which the daily card was closed.

Members can choose a photo or film for their own shop portrait inside the shop. iOS may offer the camera there, which is why `NSCameraUsageDescription` exists. The app itself never opens the camera. Existing UserID, PurchaseHistory, ProductInteraction, PhotosorVideos and OtherUserContent declarations cover this data. No SDK, tracker or new recipient is added.

## Seasonal appearance

The existing public statistics response may set one device-local Boolean in UserDefaults (`appearance.new_year_2027`). The app keeps the last explicit value across sessions. The snow controls are per-view state. The shelf uses the existing first-party HTTPS cover host. Its public titles and identifiers ship in the app. This appearance adds no account fields, trackers, analytics events, permissions or new external recipients. The existing UserDefaults declaration applies.

## Card payments through iyzico (1.1.7)
Premium plans can be paid by card through the website's iyzico Checkout Form, next to the unchanged
App Store purchase. Before opening iyzico, the app sends the signed-in account's bearer token and the
billing details the user types (first and last name, mobile phone, city) to the first-party website.
For lifetime and VIP purchases, `/iyzico/mobil` also receives the default country Türkiye and a city-based
billing address. Recurring purchases use `/iyzico/mobil-abonelik` with the plan, quoted price and consent
flags. The same endpoint returns account-specific transaction history, status, renewal and plan dates
and supports card replacement and renewal cancellation. These responses stay in memory for the session.
The server passes the required billing details to iyzico for
the invoice and the payment, as the website and Android app already do. Card numbers are entered only on
iyzico's hosted page inside a non-persistent WKWebView; the app never reads or stores them. The form
values live in view state only and are discarded when the form closes. The request uses an ephemeral
URLSession without cookies, credential storage, disk cache or redirects.

The privacy manifest now declares PhoneNumber and PhysicalAddress (linked, no tracking,
AppFunctionality); Name, PurchaseHistory and UserID already covered the rest. App Store Connect's
privacy answers must add Contact Info: phone number and physical address before release. iyzico is a
payment processor acting for Ekitaplığım; its retention follows the payment and invoicing law.

## Reading-room presentation (2026-11-15)

Local request illustrations are bundled assets reused from Android. Message book cards read metadata through the existing book repository; content is held in view state and the inbox is recreated on account revision. Message formatting is local, with no analytics or new upload. Linked images load inline only for HTTPS public images on the existing `ekitapligim.com`/`www.ekitapligim.com` hosts, without adding an Authorization header. External links require an explicit user tap and open through the system URL handler.

Private conversation image attachments use the existing authorized conversation-detail endpoint and server membership checks. Their bounded image transport disables redirects, cookies and persistent cache; display pixels are downsampled to 2048px and held only in memory. Account/source changes clear the displayed image and invalidate pending results. No Files export, photo-library write, new upload, tracker or SDK was added. Existing user-content/PhotosorVideos declarations, privacy manifest and entitlements remain applicable and unchanged. Native ImageIO/SwiftUI validation is pending; [deep review](DEEP_REVIEW_20261115.md).

## Agenda photos (2026-11-03)

PhotosPicker returns only the image explicitly selected by the user; no broad library or camera permission is added. A bounded, orientation-correct 2048px JPEG is prepared in memory without copying EXIF/GPS metadata. The file is uploaded to the existing first-party agenda POST only when Share is pressed, stored as XenForo Social user content, and follows the post's existing visibility/moderation/deletion policy. Failed creation cleans its pending attachment. Drafts and decoded images are memory-only; account change clears the selected draft and restarts image loading.

Authenticated attachments use the first-party API with read permissions and `private, no-store`. External HTTPS inline images may contact their original image host, which sees the ordinary network request/IP; these requests carry neither the API bearer nor web cookies. No photo analytics, tracking or new SDK is added. The existing manifest declaration `PhotosorVideos`, linked to the user for AppFunctionality, covers selected agenda photos as well as profile images. Existing entitlements/StoreKit settings and directory-based project source inclusion need no change. Native PhotosPicker/ImageIO/device validation remains pending macOS; see [evidence](AGENDA_MEDIA_VALIDATION.md).

## Profile editor and directory filters (2026-11-03)

Directory performance follow-up: up to six query/initial result snapshots, each at most 2,000 entries, are retained in the current screen/account model's memory for 120 seconds. They are never written to disk or sent to another recipient, and the existing session-bound view identity discards them on account replacement. No collected-data category, permission, SDK or manifest change is introduced. [Validation](DIRECTORY_PERFORMANCE_VALIDATION.md).

Profile fields and chosen media continue to use the existing authenticated first-party profile endpoints. PhotosPicker-selected data is decoded/re-encoded to JPEG in memory before upload, subject to the existing 12 MB limit; no additional photo-library authorization or data recipient is added. Unsaved text remains view-model memory and resets on account replacement. Directory initial/search queries use existing public first-party `q` requests. No new SDK, tracking, permission category, required-reason API or collected-data category is introduced; existing manifest/entitlements remain applicable. [Validation](PROFILE_DIRECTORY_VALIDATION.md).

## Community design and notification diagnostics (2026-11-03)

The redesign reuses existing public member, conversation and activity data. Notification settings are read on device; registration uses the existing authenticated device-token service. Only an explicit test-button tap schedules a local notification with localized synthetic text, no account identifiers/private content/route, and no network call. A cold-start notification tap is kept in memory until session restoration and consumed once. Diagnostics never log token/payload values. No new SDK, tracking, data recipient, permission category or collected-data category is introduced; existing notification declarations/entitlements remain applicable. [Validation](COMMUNITY_DESIGN_VALIDATION.md).

## Book-opening transition (2026-11-03)

The book-detail read action creates a transient in-memory image of its own presenting window and crops the visible cover for the native transition. These UI pixels may include already displayed account content. They are not written to disk, logged, uploaded, analyzed or sent to another service; references are discarded at transition completion/cancellation, dismissal or account replacement. This adds no collected-data category, permission, required-reason API, tracking or recipient. The existing local reader-theme preference and privacy manifest remain applicable. DEBUG-only native test attachments use synthetic offline content. See [validation](READER_OPENING_VALIDATION.md).

## Native audio and profile visit addition (2026-10-17)

First-party audio requests use the existing Keychain bearer session. Account-linked audio shelf, chapter position, listening progress/credit, speed, bookmark labels and optional note/quote text are sent to the same site for app functionality. Public live activity may expose the server-permitted audio event and book/member identity. Profile visits use the same server privacy/preference policy as Android/web. These use the existing UserID, ProductInteraction and OtherUserContent declarations; no advertising/tracking SDK or new third-party recipient is introduced.

Audio manifest, range buffers (at most 512 KiB per read) and player state are memory-only, cleared on close/account change, with cookies/credential storage/disk cache disabled. Native background audio adds `audio` to UIBackgroundModes; microphone access is neither requested nor used. Notification permission is requested only after explicit user action; existing APNs registration is unchanged. Server retention/deletion for audio progress, annotations and public activities remains the operator's first-party policy and must be included in account deletion validation. Existing purchase/authentication data handling, privacy manifest and entitlements are unchanged.

2026-10-13 renewal catalog review: quarterly/semiannual use the existing Apple purchase-history, account UUID and entitlement processing. No new data category, tracking, SDK, permission, endpoint or raw payment storage is introduced. The existing purchase-history declaration in `PrivacyInfo.xcprivacy` and app entitlements remain applicable.

## Purchase safety follow-up (2026-10-12)

IosApi 1.0.35 derives fixed-term delivery from the existing filtered verified transaction ledger. Optional purchase-preparation booleans describe the authenticated account's current plans. No new collected category, third-party disclosure, table, SDK, entitlement or required-reason API is introduced. Existing ownership, deletion and retention controls apply. Raw payment/JWS/token values remain excluded from logs.

## APNs cleanup correction (2026-10-12)

The APNs response's invalidation timestamp is used transiently to clean existing first-party device-token registrations safely. It is not persisted and adds no collection category or tracking. Expected inactive-token responses no longer create a XenForo error entry. Operational errors retain sanitized status/reason/APNs request ID; raw cURL text that may contain device-token URLs is omitted. Existing APNs retention, device-registration data, schema, SDKs, manifest and entitlements remain unchanged.

## APNs cleanup correction (2026-10-12)

The APNs response's invalidation timestamp is used transiently to clean existing first-party device-token registrations safely. It is not persisted and adds no collection category or tracking. Expected inactive-token responses no longer create a XenForo error entry. Operational errors retain sanitized status/reason/APNs request ID; raw cURL text that may contain device-token URLs is omitted. Existing APNs retention, device-registration data, schema, SDKs, manifest and entitlements remain unchanged.

## Session and chat presentation update (2026-10-12)

The existing Keychain session optionally retains the first-party XenForo user ID to prevent account mixing during refresh; access/refresh tokens remain Keychain-only under the unchanged service/account names. The backend's short refresh retry uses existing hash-only session rows and the existing server secret without storing raw successor tokens. Chat premium display and announcement profile links use public member identifiers/names already covered by account/community app functionality. Cover artwork uses existing book title/author data locally. No new SDK, tracking, third-party destination, required-reason API or collected-data category is added; the privacy manifest and entitlements remain applicable without changes.

## Purchase reliability update (2026-10-01)

The client sends the signed transaction, optional signed renewal information and the active account name to the first-party billing endpoint. The server stores transaction/original IDs, product, environment, purchase/expiry/revocation/signing dates, upgrade state and payload hashes. The additive `xf_ekitapligim_ios_appstore_state` table contains a filtered entitlement snapshot; it does not store raw JWS, app-account tokens, payment details or secrets. Verified notifications can exist temporarily without a claimed user. Purchase-history and UserID/AppFunctionality categories already cover this; no new SDK, tracking, entitlement or required-reason API is introduced. Purchase/legal retention and account-deletion cleanup still require server-policy validation before release.

Before a new payment, the authenticated API generates or returns a stable random UUID associated with the XenForo user ID in the separate `xf_ekitapligim_ios_appstore_account` table. The client passes this pseudonymous account identifier to Apple as `appAccountToken`; Apple includes it in signed purchase data. This prevents an interrupted payment from being claimed by a different app account. It is account-linked app functionality covered by UserID and purchase history, not tracking. Logs redact both UUID field spellings. Retention/deletion must preserve ownership safely while satisfying the account-deletion policy; validate the operator's procedure before release.

## Reader experience update (2026-09-28)

The sepia/white/night paper choice is stored locally in UserDefaults under `reader.paperTheme`. It is an app-wide preference, remains across sign-out, and is not sent to the server or associated with an account. It adds no collected-data category; the existing UserDefaults required-reason declaration covers this local preference.

Loading percentages and byte counts exist only in memory for the active transfer and are not analytics. Reading downloads continue to use protected, backup-excluded reader-session storage; large base64 envelopes are decoded to temporary disk files in bounded chunks. Reader-owned presentations preserve the active document rather than starting a new reading session. Existing account-scoped reading progress retention and deletion behavior remain unchanged. No new tracking, SDK, entitlement or privacy-manifest category is introduced. See [READER_EXPERIENCE_VALIDATION.md](READER_EXPERIENCE_VALIDATION.md).

## Gift wheel addition (2026-09-27)

PremiumWheel receives the existing Keychain bearer session, random per-spin idempotency key and configuration revision. Account-associated quota, prize history, gift seconds and publicly listed winner names are read from this same first-party service. These are covered by existing UserID and ProductInteraction/AppFunctionality declarations; no tracking, third-party SDK or additional required-reason API category is introduced.

The separate ephemeral URLSession disables cookies, credential storage and disk caching. Responses are held in memory and discarded on sign-out/account change. Only pending request key/revision is saved atomically in Application Support, scoped by encoded account name (encoding is not encryption); it contains no token or purchase entitlement. It survives interruption/sign-out for safe recovery, is removed after reveal or explicit rejection, and is cleared on account deletion. Server retention/deletion of gift history requires a live release check. No new privacy manifest or StoreKit entries are necessary.

| Data | Purpose | Linked To User | Tracking | Retention |
|---|---|---:|---:|---|
| Username/email | Account login/profile | Yes | No | Until account deletion/legal retention |
| Google account name/subject/profile image | Google authentication, account linking, suggested forum identity/avatar | Yes | No | Until account deletion/account unlinking |
| Optional profile location | Profile display; user-entered, no device GPS | Yes | No | Until changed/account deletion |
| Optional profile website | Profile display/contact | Yes | No | Until changed/account deletion |
| Password | Login only, sent to backend | Yes | No | Not stored in app |
| Auth tokens | Session | Yes | No | Keychain until logout/expiry |
| IP address/user agent/session security records | Authentication, fraud prevention, account security | Yes | No | Backend security retention policy |
| Reading progress (book ID, PDF page or EPUB CFI, percent, server date, pending revision; cached title/author/cover URL) | Continue reading and two-way site sync | Yes | No | Server account retention; local account-scoped Application Support cache until account deletion or app removal. Logout preserves pending records for that account only. |
| Library/favorites | User library | Yes | No | Until user deletes/removes |
| Comments/posts/messages | Community | Yes | No | Per XenForo moderation/retention |
| Safety reports, report reason, reporter/target/content IDs and moderation timestamps | Community safety, abuse handling and 24-hour SLA | Yes | No | Per XenForo moderation/security retention; moderator email excludes content bodies and credentials |
| Terms acceptance version/time | Legal and community-rule consent | Yes | No | Account lifetime/legal retention |
| Blocked-user relationships | User safety and server-side content filtering | Yes | No | Until user unblocks/account deletion |
| Purchase transactions | Entitlements | Yes | No | Per App Store/legal retention |
| Notification activity | In-app notification center | Yes | No | Per XenForo alert retention |
| Offline book files | User-requested offline reading | No additional identifier | No | App sandbox until user removes download/app. A user-confirmed Files export copies the book to the chosen Files location. |

## App Store Privacy Label Draft
Likely data types:
- Contact Info: email address.
- Contact Info: name supplied by Google when Google authentication is used.
- Contact Info: other user contact info for optional profile website.
- Location: coarse location for optional user-entered profile location; the app does not access device location services.
- User Content: posts/comments/messages, if enabled.
- User Content: Google profile image used as the initial forum avatar when Google registration is used.
- Identifiers: user ID.
- Purchases: subscription or premium transactions, if StoreKit is enabled.
- Contact Info: name, phone number and physical address for card payment invoices (iyzico).
- Usage Data: reading progress/library activity.
- Other Data: retained IP address, user agent/device-session and security records described by the published policy.
- No analytics, advertising, tracking, ATT prompt or crash SDK is added. APNs device tokens are registered with the first-party API for account notifications, as described in the APNs inventory below.

## APNs inventory (2026-10-01)

The first-party API stores the APNs device token, user ID, platform and registration time in `xf_ios_device_tokens`. A token is unique and re-registration assigns it to the currently authenticated account. The client requests removal before revoking the logout bearer. The server removes tokens rejected as invalid/unregistered by APNs. Offline logout, expired sessions and completed account deletion still require an end-to-end retention/cleanup check; successful removal is not guaranteed without a reachable authenticated API.

Apple APNs receives the device token, notification title/body, badge and routing identifiers (alert/content/actor IDs and optional route/target URL) for delivery. Private conversation/chat message previews now use a generic body before any alert rendering. Other alert summaries may contain forum activity and usernames. Notification delivery is app functionality, linked to the account, without tracking. DeviceID is consequently declared linked in the manifest; the separate anonymous AI installation ID remains unlinked by design. Review the matching App Store Connect privacy answers before release. See Apple's [data-type definitions](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacycollecteddatatypes/nsprivacycollecteddatatype).

## Privacy Manifest
Initial manifest location: `App/Ekitapligim/Support/PrivacyInfo.xcprivacy`.

It declares no tracking, app-functionality collection including linked device IDs, email/user ID/product interaction/purchase history/user content, and required-reason API usage for file timestamps and UserDefaults. Reconcile before submission with the final dependency list and any analytics/crash SDKs.

Offline book files remain in Application Support, are excluded from iCloud/device backup, and use complete-until-first-authentication file protection. The client validates safe identifiers and PDF/EPUB file signatures before retaining a download. If the user confirms the Files export sheet after a permitted download, a copy is written to the user-chosen Files location and is no longer under the app backup-exclusion policy.

Reader progress JSON uses the same backup exclusion and file protection. It contains no credentials or ebook text. The existing Product Interaction/App Functionality declaration covers this synchronization; no new tracking, purchase data, entitlements, or required-reason API categories are introduced.

Do not declare tracking unless tracking is actually implemented. Do not request ATT unless tracking exists.

## AI Assistant privacy addition (2026-09-06)

- AI prompts and answers are user content processed by the existing server-side AI service. The app does not connect directly to an AI vendor or embed provider credentials. The assistant explains this processing before the user sends a prompt.
- Member conversations and personalization are associated with the server account. Anonymous history and daily usage use a random installation key stored separately in Keychain and sent only to the AI API. It is not an advertising identifier and is not used for tracking.
- Conversation content is held only in app memory; AI URLSession disables cookies and persistent caching. The server controls retention, history deletion, and quota. The current bootstrap publishes retention constraints; the client does not silently extend them.
- Sign-out/account changes discard in-memory AI state and cancel stale operations. Deleting history does not rotate anonymous identity or grant extra usage. Existing server account-deletion behavior must be checked for AI conversation cleanup before release.
- Existing privacy-manifest UserID, OtherUserContent and ProductInteraction categories cover these behaviors. DeviceID covers the persistent anonymous installation identifier and the account-linked APNs token described above; the aggregate category is declared linked because APNs uses it with an account. No new tracking domain, entitlement, billing product or required-reason API is introduced.
## Live chat interaction update (2026-10-03)

Reading synchronization additionally persists the attempted position, base revision and a local change UUID until acknowledgement/reconciliation. This contains the same account-scoped reading-position data already listed above and follows the same protected storage, backup exclusion and deletion rules; no new collected-data category is introduced.

The iOS chat uses existing first-party XenForo/Siropu room messages, quotes and configured reactions. Quotes send an original message ID; reactions send a reaction ID. The server derives the author and checks room access and blocks. No new SDK, tracking purpose, token store, entitlement or required-reason API is introduced. Existing user-generated content and account identifier categories cover this behavior.

The APNs job retains routing/interaction IDs until delivery and rechecks permissions; its payload contains generic localized reply/reaction text, room/message/actor IDs, and a room route, without message text or usernames. Ordinary room messages and Siropu private/external chat do not produce chat APNs. Existing XenForo private-conversation notification behavior is separate and preserved. Account deletion/retention remains governed by existing server policies. Device delivery verification is pending.
