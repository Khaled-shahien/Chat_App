# Real-Time Chat — Architecture

_Status: revised 2026-12-13 for a zero-cost stack. Sections marked **(superseded)** keep the
original Blaze design for reference only._

## 0. ADR-001 — Zero-cost infrastructure (owner decision, 2026-12-13)

**Constraint:** no paid plan and no payment method on any service.

**Consequences:** Firebase stays on the **Spark** plan. Spark has no Cloud Functions and new
projects cannot create a Cloud Storage bucket. Media storage and the trusted push sender move to
**Supabase Free** (no card required). No other vendor is added.

| Concern | Free-tier design |
|---------|------------------|
| Auth | Firebase Auth (email/password; Google later) |
| Messages, conversations, groups | Firestore. **Every write is from the client and enforced only by security rules.** Multi-document invariants use batched writes checked with `getAfter`/`existsAfter`. |
| Conversation summary | Sender updates `lastMessage` in the same batch as the message; rules require the message to be created in that batch. |
| Unread counts | Not stored. Computed with a `count()` aggregation of messages newer than the member's `lastReadAt`, only for conversations whose `lastActivityAt` is newer. |
| Per-user list state | Member docs carry `uid`; one collection-group listener `members where uid == me`. (`userConversations` index removed.) |
| Groups and roles | Created client-side with the creator as sole owner; members added/removed one per batch with `lastMembershipChange {action, uid, by, at}` so rules can check block status, roles and permissions. |
| Blocks | Directional docs `blocks/{blocker}_{blocked}` written by the blocker; rules check both directions. |
| Presence | Realtime Database read directly: `/status/{uid}/sessions/*` (online = any session) and `/lastSeen/{uid}`, both via `onDisconnect`. Visibility via `/privacy/{uid}` (`everyone` / `nobody`). No Firestore mirror. |
| Typing | RTDB `/typing/{typingKey}/{uid}`. `typingKey` is a random ≥22-char secret stored on the conversation, readable only by members, so only members can find the node. |
| Media | Supabase Storage, private bucket. Upload and download only through short-lived **signed URLs** issued by a Supabase Edge Function after it verifies the Firebase ID token and conversation membership (Firestore REST). Client order: resize on device → request upload URL → PUT bytes → write the message batch → notify. The message is written only after the bytes are stored. |
| Push | Supabase Edge Function `notify`, called by the sender's app after a message commits. It verifies the Firebase ID token, re-reads the message and conversation from Firestore with a service account, checks sender, recency, mutes and privacy preference, and sends FCM HTTP v1. Idempotent per message id. Service account key lives only in Supabase secrets. |

**Accepted limitations (documented, not hidden):**
- Spark quotas: Firestore 50k reads / 20k writes / 20k deletes per day and 1 GiB stored; RTDB
  100 simultaneous connections and 1 GB stored. Enough for development and a small pilot.
- Supabase Free quotas apply to storage, egress and function invocations, and an inactive free
  project is paused after about a week; it must be resumed from the Supabase dashboard.
- Without server triggers, delete-for-everyone clears text but media files are removed by the
  Edge Function on request, not automatically; account deletion is a client-driven flow.
- Presence visibility supports `everyone` / `nobody`; `contacts` needs a server and is deferred.
- Push depends on the sender's app calling `notify` after commit. If the sender goes offline
  before the call, the message still syncs but that one notification is not sent; the outbox
  retries the call when connectivity returns.
- Rule evaluation stays within Firestore's limits (the expression limit is reached only on paths
  that are denied anyway; covered by tests).

## 1. Backend selection (superseded where it conflicts with ADR-001)

| Criterion | Firebase | Supabase | Weight for this app |
|-----------|----------|----------|---------------------|
| Real-time messaging | Firestore snapshot listeners, per-query, mature | Postgres changes / broadcast channels, mature | Equal |
| Offline | Built-in persistent cache + queued writes in the Flutter SDK | None built in; must hand-roll cache + outbox | **Firebase** |
| Push (FCM) | Same project; Functions trigger on writes | Needs a separate Firebase project for FCM credentials | **Firebase** |
| Presence after crash | Realtime Database `onDisconnect` handled server-side | Realtime presence channels (works, but tied to socket) | Slight Firebase |
| Authorization | Security Rules (document-level) | RLS (row-level SQL) — more expressive | Supabase |
| Search | No full-text | Postgres full-text | Supabase |
| Cost model | Per read/write/delete; reads dominate | Per instance + egress; predictable | Depends on usage |
| Flutter SDK | FlutterFire, first-party, very mature | supabase_flutter, mature | Equal |
| Ops complexity | One vendor, serverless | One vendor + Firebase for FCM | **Firebase** |

**Original decision: Firebase (Blaze plan). Replaced by ADR-001 (Spark + Supabase Free).** Two vendors are not combined. Search is
handled within Firestore's limits (§7).

Services used: Firebase Auth, Cloud Firestore, Realtime Database (presence only), Cloud Storage,
Cloud Functions 2nd gen (TypeScript, Node 22 runtime), FCM, App Check, Crashlytics.

## 2. Layers

```
lib/
  app/                 bootstrap, router, theme, DI (Riverpod providers)
  core/                design system, services (audio, haptics, connectivity, clock), Result/Failure types
  features/
    auth/              sign-in, sign-up, username claim
    profile/           own profile, other users, privacy settings
    conversations/     list, create 1:1, create group, group management
    chat/              message list, composer, bubbles, message actions
    media/             attachment picking, compression, upload queue, viewers, voice recorder/player
    presence/          presence + typing
    notifications/     FCM token registry, foreground display, deep links, preferences
    safety/            block, report
    search/
  each feature:
    presentation/      widgets + Riverpod Notifiers (ViewModels)
    application/       use cases orchestrating repositories
    domain/            entities (freezed), repository interfaces, value objects
    data/              Firestore/Storage/RTDB/Drift implementations, DTO mappers
functions/             Cloud Functions (TypeScript)
firestore.rules  storage.rules  database.rules.json  firestore.indexes.json
```

Rules:
- `domain` imports nothing from Firebase or Flutter UI.
- Presentation never touches Firestore directly; it goes through repositories via providers.
- Every repository has an interface; tests use fakes or the Firebase emulator suite.


**Provider retry policy.** Riverpod 3 retries a failing provider up to 10 times (~40 s) and reports
it as loading meanwhile, which hid error screens behind spinners. The root `ProviderScope` uses
`appRetry` (`lib/core/retry_policy.dart`): only connection problems (`NetworkFailure`, auth
network errors, Firestore `unavailable` / `deadline-exceeded`) retry, 3 times at 0.3/0.6/1.2 s;
permission, not-found and other failures show at once, and screens offer their own Try again.

## 3. Write path (sending a message) (superseded where it conflicts with ADR-001)

```
Composer ──► SendMessage use case
              │ 1. generate clientMessageId (UUIDv7) — idempotency key
              │ 2. insert into Drift outbox (status = sending) → UI shows it immediately
              ▼
         MessageRepository.send
              │ 3. if attachment: upload to Storage first (resumable), record progress in outbox
              │ 4. Firestore set conversations/{cid}/messages/{clientMessageId}
              │    with createdAt = serverTimestamp()
              ▼
   Firestore (security rules validate sender is a member, not blocked, can post)
              │
              ▼ onDocumentCreated trigger (Cloud Function `onMessageCreated`)
              │ 5. update conversation summary (lastMessage, lastActivityAt)
              │ 6. increment unread for other members (member docs)
              │ 7. fan-out FCM to recipients' tokens, respecting mute / prefs / active chat
              ▼
   Recipient device listeners ──► message appears; device writes deliveredAt
```

Using `clientMessageId` as the document ID makes retries idempotent: a retried `set` on the same
ID cannot create a duplicate.

## 4. Message status semantics

| Status | Meaning | Source of truth |
|--------|---------|-----------------|
| sending | In local outbox, not acknowledged | Drift outbox |
| sent | Document exists on server (`hasPendingWrites == false`) | Firestore metadata |
| delivered | A recipient device received it | `receipts/{uid}.deliveredAt` written by recipient |
| read | A recipient opened the conversation past it | member `lastReadAt` watermark |

Read state uses a **watermark** per member (`lastReadAt`, `lastReadMessageId`) instead of one
receipt per message per user, keeping writes O(1) per read session. Delivery uses the same
watermark approach (`lastDeliveredAt`). For groups, per-participant status is derived by comparing
watermarks with the message timestamp. Users with read receipts disabled don't publish
`lastReadAt` to others (stored in a private subdoc; unread counters still work).

## 5. Presence and typing (superseded where it conflicts with ADR-001)

- Each app session writes `/status/{uid}/sessions/{sessionId}` in **Realtime Database** with
  `onDisconnect().remove()`. A user is online iff at least one session exists — correct across
  multiple devices and crashes.
- Cloud Function `onPresenceChange` mirrors `online` / `lastSeenAt` to `users/{uid}/public` so
  Firestore UI can read it. Writes only happen on transitions, not heartbeats.
- Privacy: visibility (`everyone` / `contacts` / `nobody`) is enforced by mirroring into a
  restricted document readable only by allowed users; the "nobody" case is never mirrored.
- Typing: RTDB `/typing/{conversationId}/{uid} = serverTimestamp`, set at most every 3 s while
  typing, removed on stop / leave / `onDisconnect`. Clients ignore entries older than 6 s.
  Never written to Firestore.

## 6. Notifications (superseded where it conflicts with ADR-001)

- Tokens: `users/{uid}/devices/{deviceId}` `{ fcmToken, platform, locale, updatedAt }`.
  Refreshed on `onTokenRefresh`; deleted on sign-out; invalid tokens pruned by the function when
  FCM returns `registration-token-not-registered`.
- Sending is **only** from Cloud Functions using the Admin SDK's default credentials. No key in
  the app.
- Payload: data message plus notification block, built according to the recipient's preview
  preference (`full` / `senderOnly` / `generic`). Android channels: `messages`, `groups`,
  `mentions`, `system`. `tag = conversationId` groups notifications.
- Suppression: skip the sender, muted conversations (a mention still gets through) and people
  who blocked the sender. A push for the chat on screen is sent, and the app does not show it:
  keeping that state on the server silenced a chat after a crash.
- Deep link: `chatapp://conversation/{id}` handled by `go_router`; tap handlers for
  foreground, background and terminated states all route through one `NotificationRouter`.

## 7. Search

- Conversations: client-side filter over the cached conversation list.
- Users: prefix search on `usernames` (lowercased) and `searchName` — exposes only public profile.
- Messages: per-conversation search over messages cached in Drift (FTS5), plus loading older
  pages on demand. Global search covers locally cached messages and is labelled as such.
  Server-side full-text (e.g. Typesense/Algolia extension) is a documented future extension,
  not built now.

## 8. Offline and sync

- Firestore persistence enabled (cache size bounded).
- Drift tables: `outbox`, `upload_tasks`, `messages_fts`.
- `SyncService` listens to connectivity; replays outbox in `clientMessageId` order with backoff.
- Ordering: server `createdAt`; pending local messages sort after the last server message by
  local enqueue time, then re-sort when acknowledged.
- Pagination: messages queried `orderBy(createdAt desc).limit(30)`, older pages via `startAfter`.
  Only the newest page has a live listener.

## 9. Security model (summary — full detail in REALTIME_CHAT_SECURITY_REVIEW.md) (superseded where it conflicts with ADR-001)

- Membership is the root of every rule: `exists(conversations/{cid}/members/{uid})`.
- Message create: `senderId == auth.uid`, schema validated, sender may post (group setting),
  no block between 1:1 participants.
- Message update: owner only, only `text`/`editedAt` within 15 min, or `deletedForEveryone`
  within 1 h. Reactions written to a separate subcollection keyed by uid.
- Group admin actions (add/remove members, roles, settings, ownership transfer) go through
  **callable Cloud Functions** that check roles server-side; clients cannot write member roles.
- Storage: `chats/{cid}/{messageId}/{file}` readable only by members (rule reads Firestore
  membership), size and content-type limits.
- App Check enforced on Firestore, Storage, RTDB and callables in production.
- Rate limiting: per-user counters in a function-only collection; callable functions reject
  bursts; message creation throttled by a rule using `request.time` against `users/{uid}.lastSentAt`.

## 10. Extensibility

- Calls: `CallSignaling` interface reserved; future WebRTC signalling can reuse Firestore docs.
  No WebSocket service is needed for current requirements: Firestore + RTDB cover real-time.
- E2EE: **not implemented and not claimed.** Transport is TLS; data at rest encrypted by Google
  Cloud. A future Signal-protocol design would need a separate review.
- Web/desktop clients: the domain and data layers are platform-neutral; media recording and FCM
  background handling are the mobile-specific pieces.

## 11. Key dependencies (to be added in Phase 3) (superseded where it conflicts with ADR-001)

`firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_database`, `firebase_storage`,
`firebase_messaging`, `firebase_app_check`, `firebase_crashlytics`, `cloud_functions`,
`google_sign_in`, `flutter_riverpod`, `go_router`, `freezed`, `json_serializable`, `drift`,
`flutter_local_notifications`, `image_picker`, `flutter_image_compress`, `file_picker`, `record`,
`just_audio`, `audio_session`, `cached_network_image`, `connectivity_plus`, `uuid`,
`permission_handler`.
Added later: `share_plus` (system share sheet for invite links, 2026-12-14).
