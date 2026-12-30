# iOS API Documentation

## Reader account and profile changes after build 57

The local iOS client calls two existing HTTPS website endpoints with the signed-in mobile bearer. The production account repository uses an ephemeral session without cookies and rejects redirects. The account ID must match the active session before and after each request. The server remains responsible for permissions.

| Request | Purpose |
| --- | --- |
| POST `/iyzico/mobil-abonelik` with `operation=account_menu` | Read the set of optional card IDs. This action does not initiate payment. |
| POST `/mobil-hesap/index.php` | Submit form fields `owner` and `request`. The JSON request specifies section, action and page. The response contains owner, section, page, values, items and more. |
| DELETE `me/avatar` or `me/banner` relative to the API base | Remove the current user's profile image after confirmation. These authenticated requests have no body. |

The account service supports reads of security, privacy, preferences, newsletter, signature, connected, applications, bookmarks, reactions, following, ignored and audio_comments. The existing audio comments screen keeps its own API. Editable pages send changed fields with their original values for conflict detection. Removals require a removable row and explicit confirmation. A stale edit keeps its local draft until the user chooses to reload. An unauthorized request may refresh the session once. Owner, page or section mismatches prevent display.

The local XenForo fixture produced 12 decodable section responses. Production signed-in writes and password changes were not exercised. See [the local verification record](IOS_INTERACTION_AUDIT.md).

## Reading-room presentation (2026-11-15)

The existing `GET book-requests` response can include `request_quota`: `is_premium`, `limit`, `used`, `remaining`, `can_request`, `resets_at` (Unix seconds), and `timezone` (IANA identifier). iOS displays the server's allowance and renewal date without updating membership or enforcing a local monthly counter. Absent quota preserves the legacy request form. This route already delegates to MobileApi; no server code or endpoint was changed in this design pass.

Conversation messages decode the deployed `message_raw` field first, then optional `rich_message`; legacy `message` and inbox `preview` remain fallbacks. The presentation layer converts book embeds, URL/IMG BBCode and HTML anchors into plain copy and native cards. Book metadata uses the existing book repository and permission checks. Only HTTPS links are actionable; supported first-party book links open native details. First-party public image URLs can display inline without a bearer; external images stay explicit browser links. URLs beyond the ten-card rendering limit remain in selectable message text.

The existing `GET conversation-detail/{id}` returns the latest page by default. Optional `page=N` requests earlier pages; `pagination.page` and `pagination.pages` drive the native load-earlier action. The client validates conversation/page identities and merges message IDs chronologically. `images: [{id, filename}]` entries use `GET conversation-detail/{id}?image_id={attachment_id}` through the authorized first-party transport. The existing server checks conversation membership and exact message/attachment association. Redirects, cookies and persistent cache are disabled; bytes are capped at 20 MiB and image MIME is validated. No new route or server implementation was introduced.

Message replies and request votes require an explicit successful acknowledgement. Drafts survive failures and typing during an in-flight request. Account changes and stale refreshes cannot overwrite current state. A `book_request_monthly_limit` rejection refreshes the real quota; no client-side renewal date is invented. See [deep review and verification](DEEP_REVIEW_20261115.md).

## Premium profile decoration (2026-11-03)

`MemberDTO` now reads existing `is_premium` and `role_type` fields, including nested `role` fallback, for the visited member's premium frame. A premium flag or `role_type=premium` enables decoration. The username, custom title, staff flag and verification badge alone do not imply premium. Existing own-profile subscription precedence applies. [Validation](PREMIUM_AVATAR_VALIDATION.md).

## Book Agenda photos — IosApi 1.0.40 (2026-11-03)

Photo publishing binds the capability lookup and multipart write to the initiating session. Replacing the account or signing out during lookup cannot publish the draft under another account. A verified refresh of the same session remains supported. Three client regressions cover replacement, sign-out and normal refresh.

Existing feed ordering, tabs, post IDs, navigation and text-only form POSTs are unchanged. iOS uses the existing `/ios-api/v1/book-agenda` routes:

- `GET book-agenda?media_capabilities=1`: `image_upload_version: 1`, `can_upload_images`, `maximum_bytes` (bytes, bounded to 8 MiB and the XenForo attachment limit). Upload support requires view/create/upload plus the native attachment handler permission. Old servers without this explicit version cannot enable the photo control or receive a photo POST.
- `POST book-agenda`: text-only requests retain the existing form contract. A photo uses **one multipart request** with `image_upload=1`, `image` (JPEG, filename `agenda.jpg`) and the existing message/type/visibility/book/review/progress fields. Standard posts may contain only a photo. Existing UGC terms/text validation, scopes, flood controls, book requirements and Social moderation apply. The server generates the temporary attachment hash, validates the native handler constraints, stores the file and uses Social Creator to associate it in the post transaction. Failed post creation deletes the pending file; failed upload never publishes text alone.
- `GET book-agenda/{post_id}?image_id={attachment_id}`: original image bytes after Social post visibility, ignored-author and exact attachment/content association checks. Private `no-store` response; no public fallback after denial. Invalid/hidden/mismatched IDs return 404. Uses the existing read scope and optional mobile bearer.
- Feed/detail/create attachment DTOs add `width`, `height`, `protected_image`. Secure inline `[IMG]` URLs are included with stable IDs and no API bearer; image/attachment BBCode is removed from display text. Original images take priority over small/empty thumbnails. Malformed/duplicate attachment rows do not invalidate the post.

The native PhotosPicker exposes one selected photo, preview, replace and remove. ImageIO applies orientation and downsamples to 2048 pixels, exports a fresh JPEG without source EXIF/GPS, and rejects oversized/invalid input. Selected data remains in memory; publishing rechecks server support. Original selection limit is 40 MiB; prepared upload limit is 8 MiB or the smaller server limit. Display fetches have a 20 MiB compressed-data cap, MIME checks, cancellation and no redirect/cookie/disk cache. Protected image 401s use the existing coordinated token refresh once. Remote inline URLs never receive credentials.

Deploy the reviewed backend package **before** distributing this client. The local package/tests do not establish deployment or real iPhone/iPad behavior. See [validation and native gate](AGENDA_MEDIA_VALIDATION.md).

## Community presentation and device-registration recovery (2026-11-03)

The guest, conversations and members redesign retains existing API contracts/capability checks. Live actor/book links use their own validated IDs rather than sharing the general event destination. Existing `me/device-token` POST/DELETE scopes and ownership remain unchanged; iOS retries authorization/registration on foreground and discards stale token uploads after account loss. Cold-start notification acknowledgment waits for session restoration. The new synthetic display test is device-local and sends no API request or unread mutation. No server deployment was performed. [Validation and remaining real-device gate](COMMUNITY_DESIGN_VALIDATION.md).

## Book-opening visual handoff (2026-11-03)

Book detail now starts its existing native reader after the 1640 ms opaque-paper milestone of a cancellable cover-opening animation. Reader session authorization, file loading/validation, real download progress, errors, saved position and shelf/progress writes still use their existing services and payloads. Cancellation before handoff does not mount the reader or create a reader session. The animation adds no endpoint or backend permission decision. See [implementation and pending native checks](READER_OPENING_VALIDATION.md).

## Personal audiobook comments — IosApi 1.0.38 (2026-10-18)

`GET /ios-api/v1/me/audio-comments?page=1&per_page=30` requires the existing authenticated mobile bearer session and `user:read`. It returns `scope: "audio"`, equivalent `comments`/`items` arrays of `ForumPostDTO` fields, and `pagination: {page, per_page, perPage, total, pages}`. Page starts at 1; empty history has `pages: 1, total: 0`; per-page defaults to 30 and is bounded to 1...50. Ordering is `post_date DESC, post_id DESC`. Only the visitor's visible replies to published, viewable audiobooks are counted. The canonical AudioBooks `ProfileLibrary::comments` selector supplies the audiobook boundary; post/thread permissions are checked again before pagination. Missing/inactive AudioBooks dependencies return 503 `audio_unavailable`; mutations are unsupported.

The native profile action uses this dedicated route, validates the response scope and pagination, and opens each comment's `thread_id` as a native audiobook. It has loading, empty, retry, refresh and pagination states. Account changes discard private content and stale responses. An older server's missing endpoint shows a retryable unavailable state. This endpoint adds no website fallback, data collection, entitlement, purchase or token-storage behavior. Source and offline tests do not establish server deployment or native device verification; see [validation](AUDIO_COMMENTS_VALIDATION.md).

## Book agenda permission and comment handling (2026-10-18, source patch)

`GET /book-agenda`, `/book-agenda/{id}` and `/book-agenda/{id}/comments` preserve the shared XenForo serializer's actual `can_create`, `can_comment`, `can_react`, `can_edit` and `can_delete` decisions. The iOS adapter mirrors snake/camel aliases without granting rights based on authentication or content ownership. Missing permissions remain denied. Every write continues through the existing server permission and UGC policy checks. Deploy the updated `Api/Controller/UgcControllerTrait.php` with the next IosApi rollout; this source patch has not been deployed.

The native detail screen fetches the dedicated comment list, exposes read errors with retry, preserves the draft after write failures, and increments/decrements the server's comment total independently of the number of loaded or blocked comments. Feed query revisions and account revisions discard stale responses. There are no new routes, request fields, data collection, entitlements or purchase behavior. See [Book agenda validation](BOOK_AGENDA_VALIDATION.md) for executed and pending checks.

## Native audiobook addition (2026-10-17)

`AudioRepository` uses the same first-party origin under `/mobile-api/v1/` independently of the unchanged `/ios-api/v1/` client. GET: `audio-books` (search/order/duration/language/category/author/page), `audio-books/{id}`, `audio-library?tab=...`; POST: `audio-books/{id}/manifest`, `/progress`, `/shelf`, `/bookmark`; authenticated HEAD/GET Range: `/stream?chapter_id=...`. See `AudioRepository.swift` and `AudioFilters.queryItems` for exact parameter encoding. The existing Keychain mobile session is accepted by the shared server session table; 401 coordinates with existing refresh and does not introduce a second login implementation.

Premium permission is required at manifest and stream on the server. Same-origin HTTPS, no redirects, account checks, ordered progress leases and a 512 KiB bounded media transport are required. `ProfileVisitRecorder` uses POST `/mobile-api/v1/members/{id}/visit` with no user impersonation fields, sharing MobileApi 1.0.155's web/app policy. Existing payment, membership and Google endpoints are unchanged. Backend dependencies and validation limits: [MODERN_ANDROID_IOS_PARITY.md](MODERN_ANDROID_IOS_PARITY.md).

## Renewable catalog — IosApi 1.0.36 (2026-10-13)

New purchases offer `com.ekitapligim.app.premium.monthly` (1 month), `.quarterly` (3 months), `.semiannual` (6 months), and `.yearly` (1 year), all auto-renewable subscriptions. `.lifetime` remains non-consumable. Apple supplies the signed expiration for every renewable interval; the server must never add calendar months to a renewal. The four subscriptions must be configured in the same App Store subscription group at the same service level.

`POST /billing/app-store/verify` with `prepare_purchase=1` now also returns `supported_product_ids: [String]`. The client requires explicit support for quarterly/semiannual before opening Apple's payment sheet. This prevents charging against an older backend that would reject the new product. The field is additive; old clients retain their preparation and verification contracts. Deploy 1.0.36 before distributing this catalog.

Previously sold `.three_months`, `.six_months`, and `.yearly_once` remain non-renewing, accepted for verification, restore and signed notifications, and retain the 1.0.35 unused-time preservation rules. They are no longer offered in the new client. Existing purchases are never silently converted into recurring billing. Unprefixed legacy monthly/yearly IDs remain restorable. All account ownership, signature, revocation and permission-delivery checks remain mandatory. See [renewal validation and rollout](SUBSCRIPTION_RENEWAL_VALIDATION.md).

## Purchase duration preservation and device-token errors — IosApi 1.0.35

Fixed App Store terms are derived from verified purchase history in purchase-date order, with unused fixed time and overlapping verified subscription coverage carried forward. Repeated verification does not add time twice. Refunds remove only the refunded contribution; lifetime and Apple renewable expiration values remain unchanged. Account-level locking and transaction rollback protect concurrent purchases. Production and Sandbox timelines are separate. Pre-ledger grants without signed state are preserved. Recalculation occurs when a transaction is verified or a notification is processed, not as a bulk install migration.

Preparation retains `success` and `app_account_token`, adding optional `has_lifetime`, `has_active_subscription`, and `has_fixed_term` booleans. Existing clients may ignore these; tokenless legacy paid transactions remain supported. New clients use the advice before opening Apple payment, never to reject already-paid verification. Deploy this server before distributing the client that describes carryover. No product IDs, prices, permissions or authentication routes change.

Missing `device_token` in POST/DELETE now returns HTTP 400 `missing_device_token` instead of a PHP TypeError. DELETE also accepts the shipped clients' `application/x-www-form-urlencoded; charset=utf-8` body when XenForo's exact MIME comparison leaves it unparsed. Fallback is restricted to form MIME, at most 8192 bytes, and a string token. Valid registration/deletion and user-scoped ownership checks are unchanged. Empty requests never delete all device tokens. The submitted log does not expose the raw request body.

## APNs token lifecycle — IosApi 1.0.34 (2026-10-12)

HTTP 410 `Unregistered` from Apple is counted as an undelivered notification with quiet device-token cleanup rather than a XenForo server error. Cleanup is constrained by selected token row, owner, saved registration time and Apple's millisecond invalidation timestamp; a late failure cannot delete a newer registration or one reassigned to another user. Same-second registrations are conservatively retained. If Apple omits the timestamp, cleanup uses the request-start time. Other APNs failures still log sanitized status/reason/request ID, without raw device URLs, JWT or notification payloads. The device registration routes, fields, tables, mobile sessions and purchase contracts are unchanged. See [APNS_UNREGISTERED_VALIDATION.md](APNS_UNREGISTERED_VALIDATION.md).

## Session reliability and chat presentation — IosApi 1.0.33 (2026-10-12)

Refresh commits and invalidations atomically compare the current Keychain session with the initiating session. API requests and protected reader downloads share one refresh coordinator. A retried resource 401/403, generic refresh 401/403, temporary network error, malformed payload or temporarily inaccessible Keychain no longer signs out the user. Only an explicit invalid/expired/revoked refresh-token response invalidates matching credentials. A legacy session without a refresh token remains stored; it cannot renew automatically. Refresh responses cannot change account identity; optional stable `user_id` is retained in the existing Keychain item, and older saved sessions remain decodable. Missing/blank returned refresh tokens retain the previous value. Auth login failures do not refresh the old signed-in account.

Protected reader downloads retry once after a first-party API 401 using that same coordinator. Foreign hosts, ports, embedded URL credentials and non-API paths cannot receive a bearer or trigger refresh. A second rejection is surfaced without clearing the session. File signature validation and server reader permissions/quotas still apply.

IosApi 1.0.33 adds display-only `is_premium` and `role_type` fields to chat messages. `announcement_member` is null unless a trusted ChatStyle upgrade announcement (category 9301) has matching author, recipient and leading `[USER=id]` identity. When present it contains `user_id`, `username`, and `body` (announcement text after the name). Native clients link that recipient to the existing member profile; old clients keep the unchanged `message` field. Premium decoration does not grant permissions or modify memberships.

This source update and its package are not a production deployment. See [SESSION_CHAT_COVER_VALIDATION.md](SESSION_CHAT_COVER_VALIDATION.md) for executed checks and remaining native/staging gates. Purchase products, verification, entitlement delivery and Android sources are unchanged.

## Gift wheel: independent PremiumWheel API (2026-09-27)

`GiftWheelRepository` uses `https://ekitapligim.com/hediye-carki-api/`, separately from MobileApi and IosApi routing. The existing native Keychain `ms_at_` bearer session is required for all three endpoints. Cookies, XF API keys, redirects and disk caching are disabled. One 401 refresh reuses the existing iOS session coordinator; it retains the exact spin request body/key.

| Method | Path | Contract |
|---|---|---|
| GET | status | `api_version=1`, ready/availability/revision, 12 indexed segments, quota (`limit`, `remaining`, `wait_seconds`), wallet (`seconds`, `running`), history |
| GET | winners | `api_version=1`, winners with username, days and Unix `created_at` |
| POST | spin | Form `request_key` (32–64 lowercase hex), positive `revision`; returns result (`prize_index`, days, promoted, replayed), quota and wallet |

Errors use `{error:{code,message}}`. Only explicit 400/409 spin rejections clear the pending key; uncertain responses retain it for recovery. A replay from an older ordering maps by server-awarded days. Invalid versions, geometry or mismatched non-replayed results fail closed. The server remains the sole authority for awards and XenForo eligibility. See `GIFT_WHEEL_VALIDATION.md` for evidence and pending authenticated/device checks. No backend source changed.

The native iOS app consumes the standalone XenForo add-on `Ekitapligim/IosApi` at:

Android continues to use `https://{host}/mobile-api/v1/` through `Ekitapligim/MobileApi`. The route paths below are identical; only the base URL prefix differs for iOS.

Base URL must be public HTTPS:

```text
https://{host}/ios-api/v1/
```

Production iOS builds must not use `localhost`, private IPs, or HTTP.

## Authentication

Successful password, registration, Google, and Apple authentication returns a random `ms_at_` access token and `ms_rt_` refresh token. Access tokens expire after one hour. Refresh tokens expire after 30 days and rotate on every successful refresh. The server stores only SHA-256 token hashes. Send access tokens as `Authorization: Bearer {token}`; never send a refresh token in that header.

### POST `/auth/register`
Auth: none.
Body: `username`, `email`, `password`.
Response: auth payload with user.
Client behavior: the native registration form requires password confirmation plus explicit Terms of Service and Privacy Policy acceptance before this request can be submitted. A successful response is stored through the same Keychain-only session path as login.

### POST `/auth/refresh`
Auth: none; the refresh token is accepted only in the request body.
Body: `refresh_token`.
Response: new auth payload. The previous access and refresh tokens are revoked atomically. **Routing clarification (2026-10-12):** the public `/ios-api/v1/auth/refresh` and logout routes in 1.0.32–1.0.34 still delegate to MobileApi's controllers/service. Upgrading IosApi alone does not change that deployed refresh implementation. The standalone IosApi `MobileSession` source contains the bounded retry below, but its direct service tests are not proof that the public route executes it. The local reference MobileApi also contains this retry; the production MobileApi version/code must be checked before claiming that behavior live.

When the routed MobileApi service supports the reviewed retry, the same rotated refresh token within **120 seconds** returns the exact still-active successor pair, recovering a lost response. This does not create another session or extend expiry. The retry is rejected at the 120-second boundary, after explicit logout/user revocation, if the successor has rotated/expired, or if the account is no longer eligible. Rotation tokens use the existing server secret and domain-separated HMAC; only hashes are persisted. Access lifetime remains one hour and refresh lifetime 30 days. No schema migration or raw-token storage is added.

### POST `/auth/google`
Auth: none.
Body: `id_token`; optional `username` when creating a new XenForo user.
Response: auth payload.
iOS behavior: Google Sign-In requests a server ID token whose audience matches the Android-compatible backend web client. Existing connected accounts and matching-email users sign in directly. A new account receives `409 username_required` with `suggested_username`; the native app prompts for a forum username and retries without repeating Google authorization. Sign in with Apple remains available alongside Google login.

### POST `/auth/apple`
Auth: none.
Body: `identity_token`, `authorization_code`, raw one-time `nonce`.
Response: auth payload.
Permission behavior: validates the Apple JWS signature and SHA-256 nonce, exchanges the code before creating/linking a XenForo user, and rejects subject mismatches between the original and exchanged Apple identity tokens.

### POST `/auth/logout`
Auth: user token.
Response: success. The presented access-token session is revoked server-side.

### POST `/auth/forgot-password`
Auth: none.
Body: `email`.
Response: empty success.
Privacy behavior: the backend returns the same generic success response whether or not the address exists, preventing account enumeration. The native client mirrors that wording.

## Books

### GET `/book-stats`
Auth: none.

The iOS client accepts an optional JSON boolean `new_year_2027` for the seasonal appearance. Home caches the last explicit value in local preferences. Omitted, null and malformed values leave that choice unchanged. A classic build always uses the original design. No new request, authorization scope or server change is required.

Response: site totals for books, authors, publishers, categories, downloadable books, books with covers/summaries, and the last statistics rebuild timestamp. The native home screen uses the four primary totals and supports refresh/retry states.

### GET `/books`
Auth: optional.
Query: `page`, `per_page`, `q`, `category`, `author`, `publisher`, `isbn`, `order` (`latest`, `popular`, `rated`), and `premium_only` (`0` or `1`). If the installed BookThreads schema has no premium-book field, `premium_only=1` fails closed with an empty result instead of returning non-premium books.
Response: paged books.

The native catalog and the Book Agenda picker use the same public index as Android, `GET https://ekitapligim.com/mobil-arama/`. The request sends no bearer or cookies. It includes `q` (2–160 characters, whitespace collapsed, optional ISBN prefix and separators normalized), `page` (one-based), `per_page=30`, `order` (0 relevance, 1 title, 2 rating, 3 downloads), `length` (0 any, 1 for 1–200 pages, 2 for over 200 pages) and an optional positive `category` node ID. Empty queries and explicit author, publisher or ISBN field constraints continue to use `GET /books`.

The version 1 response carries `books`, `pagination` (`page`, `pages`, `per_page`, `total`), optional `corrected`, `authors` and `publishers`. The catalog uses the first page for suggestions and results. It preserves server ordering, distinct edition IDs and spelling corrections for subsequent pages. A missing or incomplete page produces a retry state. Corrections and directory suggestions are available on the first page without category or length constraints. Only validated directory slugs are used for native archive navigation. Book details and reading access continue to use the existing API. No separate XenForo deployment is required for this search path.

Native genre discovery uses the Android-compatible catalog taxonomy (IDs `6`–`30` and `32`–`38`) for `category` destinations. The Home showcase displays the first eight in Android order and does not require `GET /forums` to succeed. Optional live forum metadata enriches known entries; missing counts remain unknown. This client taxonomy does not grant access: `GET /books?category={id}` continues to enforce server visibility and XenForo permissions.

The Home “Çok okunanlar” panel now shows up to four randomly selected novels. `HomeNovelRepository` requests `category=6&order=latest&page=1` to read pagination, then at most one randomly chosen page of the same category. It shuffles distinct valid books from that page; a short, empty or failed sampled page may use the first Roman page to fill the selection. It never falls back to an unfiltered catalog. The selection is stored until the Home data reloads. No new endpoint or unsupported `order=random` value is used.

### GET `/book-detail/{thread_id}`
Auth: optional.
Response: book detail with up to eight visible same-category books in `book.similar_books`/`book.similarBooks`; the current book is excluded.

### GET/POST `/books/{thread_id}/comments`
Auth: POST requires login.
GET query: optional `page`; returns visible non-first posts with post ID, username, cleaned message, image URLs, rating, timestamp, and pagination.
POST body: `message`, optional `rating` from 1 through 5; XenForo enforces thread reply/rating permissions, spam checks, validation, per-user post flood limits, and normal reply notifications.
Response: comments or created comment. A comment can be reported through `POST /posts/{post_id}/report`; reporting enforces XenForo's `canReport` permission, report flood limit, validation, persistence, and moderator notifications.

### POST `/books/{thread_id}/issue-report`
Auth: login required.
Body: `type`, `message`.
Response: empty success.

### GET `/books/{thread_id}/reader/access`
Auth: optional.
Response: read/download permission and quota status.

The signed-in iOS reader sends its bearer token on this request so the response reflects the member tier and current daily quotas.

### POST `/books/{thread_id}/reader/session`
Auth: login required.
Body: `purpose`.
Response: temporary reader token, source URL, file type.

The client must create a purpose-specific session before opening content, including when a validated offline copy exists. This keeps read/download quota enforcement on the server. Remote PDF/EPUB responses are downloaded to protected local storage and validated by file signature before native rendering; Google Drive sharing URLs are converted to binary download URLs without exposing the underlying URL to the reader UI.

Client loading update (2026-09-28): URLSession downloads to disk and reports transferred bytes; a percentage is shown only when a positive expected size is available. Authorization, saved-position lookup, download, validation and native opening have distinct UI stages. The client uses a 180-second request timeout and a 30-minute resource timeout, decodes legacy base64 JSON book envelopes in bounded chunks off the main actor, and accepts bounded HTTPS source-link response chains. Redirects retain bearer authorization only for approved first-party API URLs. File validation remains required before rendering; connection, timeout and storage failures expose a retry action. These are client changes; endpoint contracts, quota/session enforcement and progress payloads are unchanged. See [READER_EXPERIENCE_VALIDATION.md](READER_EXPERIENCE_VALIDATION.md) for evidence and pending device checks.

### GET / POST `/books/{thread_id}/reader/progress` (IosApi 1.0.24+)
Auth: login and XenForo visibility permission for this book. Both methods use the website's existing `xf_codex_book_reader_progress` record, keyed by authenticated user and thread. No schema migration.

GET response: `{ "progress": null | { "position_type": "pdf" | "epub", "position_value": "...", "progress_percent": 25.5, "last_read_date": 1700000000 }, "revision": "opaque-string", "saved": false, "success": true, "conflict": false }`.

POST form: `position_type`, `position_value`, `progress_percent`, `base_revision` (from GET/last acknowledged POST), `account_name` (the signed-in session's canonical username). PDF positions are 1-based decimal page numbers; EPUB positions are EPUB CFI strings compatible with the web reader, not Readium numeric positions. The value must fit the existing 255-byte storage limit; percent must be finite and in 0...100.

POST compares the revision under a database row lock and returns the stored representation with `saved: true`. A changed server record returns `saved: false`, `success: false`, `conflict: true` plus current progress/revision (HTTP 200); the client adopts that record. A different authenticated account returns HTTP 409 `reader_account_changed`. Invalid input returns HTTP 400; missing storage or failed save/readback returns HTTP 503. Legacy PDF POSTs without `base_revision` remain compatible; legacy `position_type=page` is normalized to `pdf`.

New clients retain account-scoped pending records locally, serialize writes and retry them when connectivity returns. A lost acknowledgement is reconciled before retransmission. GETs bypass local HTTP caching; bootstrap restoration never writes a temporary page 1. The service's opaque revision includes the stored position, percentage and server date, so same-second page changes still conflict.

### GET `/me/library` / PUT `/me/library/{thread_id}` (IosApi 1.0.24+)
The library includes viewable books with progress even without shelf membership. Items include `position_type` and `last_read_date` and are ordered by server reading recency. Shelf and favorite updates preserve all reader progress; callers must use the reader progress endpoint to change position. The independent favorite/shelf contract is documented below.

### GET `/books/{thread_id}/reader/source`
Auth: login/session token required.
Query: signed reader token `t`; optional `format=json`.
Response: ebook bytes, or base64 content with reader metadata when JSON is requested.
Missing or invalid Drive source URLs return the existing `ebook_unavailable` API error before the remote fetcher is called. Valid URLs use the shared BookThreads URL validator and continue through MobileApi's access/preview pipeline. An unavailable source must be corrected on the book record; the endpoint does not invent a replacement URL.

## Authors And Publishers

### GET `/authors` and GET `/publishers`
Auth: optional.
Query: `page`, optional `q`.
Response: `authors` or `publishers` array plus pagination. Each item includes `id`, `name`, `slug`, `book_count`, and `kind`.

Supported optional `per_page`: 1...100, server default 30. The native index requests 100 candidates to reduce round trips. Optional site statistics do not block the list. Successful query/initial snapshots are reused in memory for up to 120 seconds within the current directory/account model; explicit refresh bypasses them. No new endpoint or backend deployment is required. [Performance validation](DIRECTORY_PERFORMANCE_VALIDATION.md).

Native index behavior (2026-11-03): `q` is a contains search, not a prefix filter. With no search text, letter selection sends that Turkish letter as `q`; otherwise it sends the search text and intersects results with the selected initial locally. For a selected initial, the client accumulates at least 30 new unique matches across candidate pages or reaches the final page. Whole-page overflow is retained, and subsequent batches resume at the next server page without a total-result cap. Partial failures preserve rows and retry the failed cursor. No new prefix parameter, endpoint or response field is required. See [validation](DIRECTORY_DESIGN_VALIDATION.md).

### GET `/authors/{slug}/books` and GET `/publishers/{slug}/books`
Auth: optional.
Query: `page`.
Response: paged books using the standard books payload.

## Library

### GET `/me/library`
Auth: login required.
Response: `{ "items": [...], "library": [...] }`. Each viewable item includes `book_id`, `shelf_state`, `is_favorite`, reader progress and book presentation fields. Favorites are independent of the reading shelf: an item can have `shelf_state: "OKUYORUM"` and `is_favorite: true` at the same time.

The iOS decoder also accepts the Android-compatible direct array, `library` array and `data.items` / `data.library` envelopes. A missing or malformed collection or a blank book identifier is an error, not an empty library. A valid empty array remains authoritative. Fetches bypass local HTTP caches.

### PUT `/me/library/{thread_id}`
Auth: login, mobile write scope and XenForo permission for this book and requested shelf action.

IosApi 1.0.37 source update, 2026-10-18:

- `shelf_state` is optional: `NONE`, `OKUYORUM`, `OKUYACAGIM` or `OKUDUM`. It changes reading shelf membership and preserves the favorite flag. `NONE` removes reading shelf membership.
- `is_favorite` is optional and accepts an explicit boolean or `1` / `0` (`true` / `false` text is also supported). It changes only favorite membership and preserves reading shelves and progress. The iOS `setLibraryFavorite(bookID:isFavorite:)` operation sends only this field.
- Legacy `shelf_state=FAVORI` adds favorite membership without removing a reading shelf. New clients use `is_favorite` for both addition and removal.
- Both fields can be supplied atomically. Omitting both, supplying an invalid value or conflicting snake/camel aliases fails with HTTP 400 `library_update_invalid`. Existing camel aliases `shelfState` / `isFavorite` remain accepted.
- Legacy `progress_percent` and `last_read_page` fields remain accepted but do not alter reader progress. Position changes require the reader progress endpoint.

The body is URL encoded. Both `application/x-www-form-urlencoded` and the iOS `application/x-www-form-urlencoded; charset=utf-8` header are supported. The controller applies a bounded 8 KiB raw form fallback for XenForo versions that parse PUT bodies only with the bare MIME value; other MIME bodies are not parsed by this fallback.

Response: `{ "success": true, "item": { "book_id": "15582", "shelf_state": "OKUYORUM", "is_favorite": true } }` with the committed canonical shelf/favorite state. Invalid requests return HTTP 400, permission failures HTTP 403, and storage failures HTTP 503 `shelf_error`. These failures must not be presented as successful writes.

The iOS repository requires explicit positive acknowledgement. A missing/empty body, `success: false` or an error envelope is rejected even with HTTP 200. After acknowledgement, the app updates its shared local library while retaining any newer reader progress; later `/me/library` fetches remain authoritative. Responses from a previous account are discarded. Successful mutations notify the live activity view to refresh actual server events; the client does not synthesize feed entries.

Deployment: this contract requires IosApi 1.0.37 or later, including the updated `MeLibraryItem` controller and `LibraryShelfManager` service in the local add-on source. Source changes and local tests do not confirm that the server has been updated; deploy the reviewed add-on and verify with an authorized staging account before release.

## Book Requests

### GET `/book-requests`
Auth: optional.
Response: public request list with title, author, requester, status, and vote count. The optional `stats` object supplies board-wide `total`, `pending`, `acquired`, `rejected` and `support` counts. Both themes use these totals independently of the loaded page and local filters. Older responses without `stats` use the loaded rows. The first page needs no query string. Subsequent pages use `?page=N` with `pagination.has_more` or the page count determining whether to continue.

### POST `/book-requests`
Auth: login required.
Body: required `title`; optional `author`, `isbn`, `note`.
Controls: server-side field limits and a 30-second per-user creation interval.
Response: created request envelope.

### POST `/book-requests/{request_id}/vote`
Auth: login required.
Behavior: toggles the current user's support vote and returns `voted` plus the committed `vote_count`. The request row is locked and the support relation/count are changed in one transaction to prevent stale or racing counts.

## Community
- `GET /forums`
- `GET /forums/{forum_id}/threads`
- `GET /threads/{thread_id}/posts`
- `POST /threads/{thread_id}/posts`
- `POST /posts/{post_id}/edit` (edit own/permitted post; persists through XenForo Post Editor)
- `POST /posts/{post_id}/delete` (soft-delete own/permitted post; XenForo-compatible POST, not HTTP DELETE)
- `GET /members`
- `GET /members/{user_id}`
- `POST /members/{user_id}/follow`
- `POST /members/{user_id}/unfollow`
- `POST /members/{user_id}/block`
- `POST /members/{user_id}/unblock`
- `GET /me/blocked-members`
- `POST /posts/{post_id}/report`
- `GET /conversations` (authenticated paged list)
- `POST /conversations` (create with `recipient`, `title`, `message`)
- `POST /me/conversations/{conversation_id}/read` (authenticated, idempotent; returns current notification and conversation counts)
- `GET /conversation-detail/{conversation_id}` (collision-free iOS detail route)
- `POST /conversation-reply/{conversation_id}` (collision-free iOS reply route)

Authenticated forum replies require the current community terms, XenForo reply permission, native message validation, XenForo's configured spam/content checks, and its per-user post flood limit. Flooded requests return HTTP 429 and do not create a post. Successful replies use the standard XenForo notification service.

Conversation controllers resolve the XenForo visitor from the revocable mobile session and enforce `canView`, `canStartConversation`, and `canReply`. Message bodies must never be logged or included in notification previews.

The collision-free conversation reply and member follow/unfollow routes use XenForo action-prefix method names directly; deployment requires MobileApi `1.0.79` or newer so these routes do not fall through to a public 404.

The iOS member UI uses collision-free routes because the original dynamic `members/{id}` public route collides with XenForo's web route family:

- `GET /members` with `page`, `q`, and `sort` (`alphabetical`, `newest`, `active`).
- `GET /member-detail/{user_id}`.
- `POST /member-visit/{user_id}` records a profile visit and creates the same XenForo `profile_visit` alert the website sends (IosApi `1.0.16+`).
- `POST /member-follow/{user_id}`.
- `POST /member-unfollow/{user_id}`.
- `POST /members/{user_id}/block` and `/unblock`.

Member list and detail payloads include `is_online` / `isOnline` when served through IosApi `1.0.16+` (`GET /members`, `GET /member-detail/{user_id}`).

The backend filters valid/viewable users and applies XenForo profile privacy, online-status, follow, and block permissions.

## Account

### GET `/me`
Auth: login required.
Response: profile payload including `about`, `location`, `website`, `activity_visible`, and `can_edit`.

### POST `/me`
Auth: login required; XenForo `canEditProfile()` permission required.
Body: `about` (maximum 5,000 characters), `location` (maximum 100), `website` (maximum 200; HTTP/HTTPS only), and `activity_visible` (`0` or `1`).
Response: updated profile payload.
Security: XenForo profile validation and about-text spam checks are enforced server-side. Email and password changes are intentionally excluded from this endpoint.

Native editor (2026-11-03) retains these fields and limits. Media refreshes preserve its unsaved draft; concurrent saves/uploads are prevented and stale account results are ignored. Selected photo bytes are encoded as JPEG to match the existing profile-media multipart contract, with a 12 MB pre/post-encoding limit. No account endpoint/schema change is included.

### POST `/me/email`
Auth: login required.
Body: `current_password`, `email`.
Response: success, normalized email, and `confirmation_required`.
Security: re-authenticates the current password and uses XenForo `EmailChangeService` for permission, uniqueness, validation, confirmation mail, old-address notification, and IP logging.

### POST `/me/password`
Auth: login required.
Body: `current_password`, `new_password`.
Response: a rotated mobile auth payload for the current device.
Security: re-authenticates the existing password and uses XenForo `PasswordChangeService`. After a successful change, all active mobile sessions are revoked and a fresh access/refresh pair is issued for the current device.

### POST `/me/presence`
Auth: login required.
Response: `{ "success": true }`.
Behavior: updates XenForo session activity and `last_activity` for the current mobile visitor. IosApi `1.0.16+` also touches presence on authenticated API requests (throttled server-side). The iOS app calls this on login, foreground, and every ~150 seconds while active.

### GET `/me/notifications`
Auth: login required.
Response: XenForo alert page (`items`/`notifications`) with unread/unviewed/conversation counts. IosApi `1.0.15+` serializes the same site alerts the website shows (forum replies, private messages, chat, Kitap Gündemi, profile visits, and related types), skips a single broken alert instead of failing the whole list, and includes native `app_route` values.

### GET `/me/notifications/counts`
Auth: login required.
Response: unread/unviewed alert counts plus `conversations_unread`.

### POST, DELETE `/me/device-token`
Auth: login required.
Body: `device_token`; registration also sends `platform=ios`.
Response: registered/unregistered success. Tokens are never returned or logged. IosApi `1.0.22+` installs the token table on fresh installs and upgrades, queues newly inserted XenForo alerts through `entity_post_save`, and records redacted APNs response diagnostics.

### POST `/me/notifications/{alert_id}/mark`
Auth: login required.
Body: `unread`.
Response: empty success.

### POST `/me/notifications/mark-all`
Auth: login required.
Response: empty success. The XenForo action-prefix route requires MobileApi `1.0.81` or newer.

### GET `/me/terms`
Auth: login required.
Response: required/accepted community terms version.

### POST `/me/terms/accept`
Auth: login required.
Body: `version`.
Response: empty success.

### GET `/legal/terms`
Auth: public read.
Response: current terms version, Apple Standard EULA URL, community terms URL, privacy URL, support URL, and the 24-hour moderation SLA.

### POST `/auth/login` and `/auth/register`
Body addition: `accepted_terms_version` is mandatory and must equal the current `/legal/terms` version. Successful authentication and acceptance are recorded together; stale or missing versions return `403 terms_acceptance_required`.

### POST `/safety/reports`
Auth: login required.
Body: `content_type` (`forum_post`, `book_comment`, `agenda_post`, `agenda_comment`, `chat_message`, `conversation_message`), `content_id`, `reason_code`, optional `details`.
Response: `success`, XenForo `report_id`. Reports enqueue a privacy-safe moderator email job and are tracked for 20-hour reminder and 24-hour escalation.

### POST `/members/{user_id}/block`
Auth: login required.
Optional context: `source_type`, `source_id`, `reason_code`, `details`. With context, the endpoint verifies that the target owns the content, creates a XenForo report idempotently, blocks the member and returns `blocked_user_id` plus `report_created`.

All iOS social create/edit endpoints run the shared administrator-managed UGC policy and XenForo spam checks before persistence. Violations return `422 content_policy_violation`; rejected text is not written. Authenticated reads filter the visitor's ignored users across forum, book comments, Book Agenda, chat and private conversations.

### POST `/me/account-deletion-request`
Auth: login required.
Body: optional `current_password`, optional `reason`.
Response: idempotent accepted deletion request with request ID, `already_pending`, and `estimated_completion_days` (currently 30). An existing pending/processing request is returned instead of creating duplicates.
Client behavior: requires an explicit `SIL` confirmation, explains the expected 30-day manual-processing window, and warns that Apple subscriptions are managed separately.
Security behavior: password accounts require `current_password`; Apple-authorized accounts may omit it. The request is durably stored and mobile sessions are revoked before remote Apple revocation is attempted. A temporary Apple outage returns a successful request with `apple_revocation_pending=true` so deletion remains accessible and operations can retry.
Completion behavior: operations must delete/anonymize associated account/user content as legally permitted, notify the user, and successfully revoke Sign in with Apple authorization before deleting the user.

## Billing

Android uses Google Play verification; iOS uses the following StoreKit 2 endpoints:

### POST `/billing/app-store/verify`
Auth: login required.
Body: `signed_transaction`, `product_id`, `original_transaction_id`, and optional
`signed_renewal_info`. New clients also send `account_name`, captured before the purchase/restore starts; a mismatch with the bearer account returns `409 purchase_account_changed`. Omitting it remains supported for shipped clients. Verified renewal JWS supplies Apple billing grace periods; omitting it does not erase a newer grace state already stored.
Response: subscription entitlement, effective expiration, and optional grace-period expiration. Monthly, quarterly, semiannual and yearly subscriptions retain Apple's signed expiration (including verified grace). Previously sold three-month, six-month, and yearly-once non-renewing products deliver 3, 6, or 12 calendar months, retaining 1.0.35 unused-time preservation; a standalone legacy purchase starts on its signed purchase date. The non-consumable lifetime product has no expiration.
Security: both JWS chains are anchored to a configured Apple root, bundle/product/environment are
allowlisted, and each `originalTransactionId` is atomically bound to its first Ekitapligim account.
IosApi 1.0.28 responds from the stored, newest signed state rather than the submitted receipt alone. Ownership conflicts return `409 original_transaction_already_linked`; storage/lock/Premium group synchronization failures return `503 purchase_storage_unavailable`. A successful response means both ledger persistence and XenForo permission synchronization completed. Verified inactive transactions return HTTP 200 with `success=false`, `is_premium=false`; the app acknowledges them without granting access. Effective expiration already includes grace. Non-renewing calendar periods clamp month ends.

Purchase preparation uses the same POST route with `prepare_purchase=1` and required `account_name`, without a transaction. Response: `{"success":true,"app_account_token":"<UUID>"}`. The UUID is stable per XenForo user ID, persisted before opening StoreKit, and passed through `Product.PurchaseOption.appAccountToken`. A signed token tied to a different user returns the same ownership conflict, even before any receipt was previously verified. Unknown signed tokens return `409 app_account_token_unknown`; restore the server mapping from backup rather than reassigning ownership. Legacy tokenless transactions remain supported. Deploy 1.0.28 before distributing this client; failed preparation prevents the payment sheet from opening.

IosApi 1.0.41 verifies `com.ekitapligim.app.premium.vip` as a non-consumable with no expiration. Preparation advertises the product in `supported_product_ids` only when the configured Premium and VIP groups both exist and are distinct. `has_vip_supporter` also reports existing VIP access from other supported sales channels. A verified VIP purchase grants both groups, and a VIP refund preserves Premium access granted by a separate purchase.

### iyzico hosted card checkout

`GET https://ekitapligim.com/iyzico/mobil` returns the public TRY plan catalog. With the signed-in account's mobile bearer, it also returns purchase availability and that account's latest order. `POST` to the same endpoint with form fields `plan_id`, `amount_minor`, `client_key`, `name`, `surname`, `phone`, `city`, `country`, and `address` starts checkout. Retrying the same attempt reuses `client_key`. `POST operation=status` explicitly rechecks the latest order. The hosted page submits to `/iyzico/donus` and redirects to `/iyzico/mobil-sonuc`. The app reloads the order and then `me/subscription` after a verified paid status. The hosted page handles card details.

### POST `/billing/app-store/notifications`
Auth: server-to-server from Apple.
Response: 200 after verification and entitlement update.
IosApi 1.0.28 verifies outer, transaction and renewal JWS chains, App Store OIDs and signing dates; rejects bundle/product/environment/renewal binding mismatches; saves transaction records independently; and orders transaction/renewal state by their signed dates. Known signed app-account UUIDs identify the owner before client verification. Other unclaimed transactions are retained under user 0 without permissions, then atomically claimed on authenticated verification. Duplicate deliveries are idempotent. Invalid signatures return 400; storage or permission-sync failures return `503 notification_storage_unavailable` so Apple retries. The five-minute cron reconciles local membership expiry; it does not query Apple for lost notification history. Public Sandbox verification remains required.

## Required Deployment Work Before iOS Release
- Validate standalone IosApi `1.0.28` against the saved `1.0.27` server baseline and MobileApi `1.0.145+`, deploy to public HTTPS staging, run the purchase/recovery scenarios in `PURCHASE_AND_API_AUDIT.md`, and only then promote the identical ZIP. Never install an older 1.0.24/1.0.25 package over the 1.0.27 server.
- Configure the Apple root CA and verify StoreKit sandbox transactions and App Store Server Notifications.
- Exercise Apple login, identity changes, blocking, reporting, terms acceptance, account deletion, reader access, and subscription state with the App Review account.

## Native AI Assistant (2026-09-06)

The SwiftUI assistant uses the existing public HTTPS `mobile-api/v1/ai/` service. All other requests and token refresh remain on `ios-api/v1/`. `APIEndpoint.service` defaults to `.primary`; `.assistant` selects the AI base URL and an ephemeral, cookie-free, disk-cache-free transport. Message requests have a 180-second resource limit. AI mutations are never automatically replayed after an authentication error or timeout.

| Method | AI path | Request / response |
|---|---|---|
| GET | bootstrap | Feature flags, identity, server quota, constraints, recent conversations and discovery |
| POST | conversations | Form: title, optional context_thread_id, entry_point=ios/book_detail; conversation envelope |
| GET / POST / DELETE | conversations/{id} | Conversation envelope / message form and structured answer / success |
| DELETE | conversations | Delete this identity's history; does not reset quota or guest identity |
| GET / POST | preferences | Personalization and feature-gated digest settings; POST returns success and digest |
| POST | actions/{id}/confirm | confirmation_token, only after explicit preview and user confirmation |
| GET | collections, collections/{slug} | Feature-gated published collections |
| GET | books/{id}/profile | Feature-gated reading profile |

Signed-in requests use the existing Keychain bearer session. Anonymous requests send a cryptographically random, persistent 64-character hexadecimal `X-Guest-Key` held in a separate Keychain item. Neither this header nor conversation content may be logged. Bootstrap identity mismatch blocks sending and permits one coordinated refresh through the iOS auth endpoint. Quotas and features are never inferred from local group names or StoreKit products.

Routes: `ai-assistant`, `ai-assistant/{positiveBookID}`, `ai-collections`, `ai-collections/{slug}`, and the web `/asistan/` entry. Existing routes retain their behavior. No server quota rules or Android sources were changed.
## Live room chat interactions — IosApi 1.0.32 (2026-10-04)

- `POST /chat/rooms/{room_id}/messages`: existing `message` form field plus optional `quote_message_id`. The server resolves the original message in the same room, checks visibility, quote permissions, blocked users and write eligibility, and constructs the quote itself. The client never supplies the notification recipient. Ordinary sends retain their existing request body.
- `GET /chat/rooms/{room_id}/messages/{message_id}`: a visible same-room message envelope and the configured reactions.
- In 1.0.32, the internal route names `chat-message-reactions` and `chat-message-detail` keep specific routes ahead of the general message list in XenForo's length-sorted cache. URLs and request fields remain unchanged. The real XF router regression reproduces the previous single-message shadowing and validates GET/POST plus trailing slashes.
- `POST /chat/rooms/{room_id}/messages/{message_id}/reactions`: authenticated `reaction_id` form field. A configured active positive ID sets the desired reaction; explicit `0` removes it. Repeating the same ID is a no-op. Missing/malformed IDs are rejected, rather than removing a reaction.
- Message DTOs add `can_quote`, `can_react`, `visitor_reaction_id`, `reaction_count`, `reactions` and nullable `quoted_message` (`message_id`, `user_id`, `username`, `message`). Message-page responses contain `reaction_options` and `available_reactions`. Old servers decode safely with interactions disabled.
- Reactions use XenForo's shared `siropu_chat_room_message` content type and repository, the same as Siropu web chat and Android MobileApi. In 1.0.32, the cached visitor `Reactions` relation is cleared after a changed write so the POST response matches the persisted selection/count immediately. Existing XenForo message reaction-cache and room-action logging remain responsible for web refresh.
- Reaction options and counts include optional `sprite_mode` and `sprite_params` (`w`, `h`, `x`, `y`, `bs`) for configured image sheets. Native iOS prefers emoji, otherwise displays the HTTPS image or clipped sprite cell; invalid metadata uses an icon fallback. Older emoji/image fields remain compatible.
- Native iOS polls new message IDs and refreshes the visible history window every five seconds while active. Reaction refresh never advances the new-message cursor, and overlapping polls or stale responses cannot overwrite a completed local reaction.
- In 1.0.31, the existing `message` string retains safe quote text and the reply for shipped clients. The additive `message_body` string contains only the reply after the leading quote; updated clients prefer this field even when empty, then fall back to `message` on old servers. Every nested/inline structured quote is filtered against current same-room visibility and blocking before either field is returned. Name-only historical quotes retain baseline readability. No client update is required for ordinary chat reading/sending.
- APNs chat delivery is restricted to a proven room quote or reaction, addressed only to the original author. Room-message and reaction entity listeners support iOS and new structured web quotes; the delivery job rechecks account, room, message and block permissions. Self-interactions, removed reactions, ordinary room messages, mentions and Siropu private/external chat events produce no chat APNs. Existing XenForo conversation and non-chat notification flows retain their behavior.
- New web quote wrappers carry explicit original message/member references. Historical quotes with only a display name remain readable and cannot safely identify a notification recipient.
- Push bodies contain generic localized text and routing IDs, without chat text or usernames. No purchase endpoint, StoreKit behavior, Android API route or database schema changes are required.

This source/package update requires installing IosApi 1.0.32 through the normal XenForo upgrade process. It has not been deployed by this task. On 2026-10-04, read-only authenticated requests to the live iOS and Android APIs returned matching reaction data for 40 common messages (including two with stored reactions). A shared authenticated test session was used; no production chat writes or APNs delivery were exercised. Native build and cross-device validation remain gates in `CHAT_CROSS_PLATFORM_VALIDATION.md`.
