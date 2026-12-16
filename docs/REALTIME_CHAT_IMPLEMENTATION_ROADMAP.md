# Real-Time Chat — Implementation Roadmap

Single source of truth for progress. Statuses: `[ ]` Not Started · `[/]` In Progress ·
`[x]` Completed · `[!]` Blocked. A task is Completed only when implemented **and** its listed
verification has run.

Branch: `feat/realtime-chat-foundation`.

## Phase 1 — Audit

| ID | Task | Pri | Deps | Status | Files | Verification / result |
|----|------|-----|------|--------|-------|-----------------------|
| P1.1 | Audit project, toolchain, platforms | P0 | — | [x] | REALTIME_CHAT_TECHNICAL_AUDIT.md | Found blank template; recorded |
| P1.2 | Owner decisions (backend, state, app ID, git) | P0 | P1.1 | [x] | audit §6 | Firebase+Blaze, Riverpod, `com.khaledshahien.chat`, local git |
| P1.3 | Initialise git, baseline commit | P0 | P1.2 | [x] | — | `e2eafa8` on `main` |

## Phase 2 — Architecture

| ID | Task | Pri | Deps | Status | Files | Verification / result |
|----|------|-----|------|--------|-------|-----------------------|
| P2.1 | Architecture & backend rationale | P0 | P1 | [x] | REALTIME_CHAT_ARCHITECTURE.md | Design doc; reviewed against brief |
| P2.2 | Data model, indexes, retention | P0 | P2.1 | [x] | REALTIME_CHAT_DATABASE_SCHEMA.md | Design doc |
| P2.3 | Threat model & control plan | P0 | P2.1 | [x] | REALTIME_CHAT_SECURITY_REVIEW.md | Controls listed; tests pending |
| P2.4 | Deployment + testing plans | P1 | P2.1 | [x] | DEPLOYMENT_GUIDE, TESTING_REPORT | Plan only |

## Phase 3 — Backend foundation

| ID | Task | Pri | Deps | Status | Files | Verification / result |
|----|------|-----|------|--------|-------|-----------------------|
| P3.1 | Rename app ID to `com.khaledshahien.chat` (Android, iOS, macOS, Linux) | P0 | P1.2 | [x] | android/app/build.gradle.kts, MainActivity.kt (moved), *.pbxproj, AppInfo.xcconfig, linux/CMakeLists.txt | grep finds no `com.example.chat`; debug APK builds |
| P3.2a | Create Firebase project `khaledshahien-chat-dev` | P0 | — | [x] | .firebaserc | Created via CLI 2026-12-13 |
| P3.2b | ~~Upgrade project to Blaze~~ | — | — | [x] | — | Cancelled by ADR-001: owner requires zero cost. Project stays on Spark |
| P3.3 | Register Android + iOS apps (`flutterfire configure`) | P0 | P3.1 | [x] | lib/firebase_options_dev.dart, android/app/google-services.json | Apps registered; APK builds. iOS `GoogleService-Info.plist` not written on Windows — iOS init uses `firebase_options_dev.dart`; re-run on macOS before an iOS build |
| P3.3b | Enable APIs; create Firestore + RTDB (europe-west1); email/password auth | P0 | P3.2a | [x] | firebase.json | Firestore + RTDB ACTIVE; `firebase deploy --only auth` enabled email/password |
| P3.3c | Google sign-in provider | P1 | P3.3b | [ ] | — | Needs OAuth support email + SHA fingerprints |
| P3.3d | ~~Cloud Storage default bucket~~ | — | — | [x] | storage.rules removed | Cancelled by ADR-001; media moves to Supabase Storage (P3.9) |
| P3.3e | prod flavor / project | P2 | P3.2b | [ ] | — | Deferred until dev is verified |
| P3.4 | Skeleton: bootstrap, Riverpod, go_router, theme, Crashlytics, Firestore offline cache | P0 | P3.1 | [/] | lib/main.dart, lib/app/*, lib/features/auth/presentation/auth_state_provider.dart, test/widget_test.dart | `flutter analyze` clean; `flutter test` 1/1; debug APK builds. CI workflow not yet added |
| P3.5 | Emulator config | P0 | — | [x] | firebase.json (emulators), .firebaserc | Firestore emulator runs with JDK 21 |
| P3.6 | Rules v1: Firestore, RTDB, Storage + Firestore rules tests | P0 | P3.5 | [/] | firestore.rules, database.rules.json, storage.rules, firestore.indexes.json, tests/rules/* | Firestore rules: 26/26 tests pass on emulator; deployed to dev. RTDB rules deployed, untested. Storage rules untested, not deployed (bucket blocked) |
| P3.7 | ~~Cloud Functions~~ | — | — | [x] | — | Cancelled by ADR-001; server logic moved into rules (P3.6b) and Supabase Edge Functions (P3.10) |
| P3.6b | Rules v2 for zero-cost model: client-written summaries, groups, roles, membership changes, directional blocks, collection-group member state; RTDB presence/privacy/typing | P0 | P3.6 | [x] | firestore.rules, database.rules.json, firestore.indexes.json, tests/rules/firestore.test.js, tests/rules/database.test.js | 52/52 emulator tests pass (46 Firestore, 6 RTDB); deployed to dev 2026-12-13 |
| P3.8 | Auth: email sign-up/in, username claim, profile | P0 | P3.3b, P3.4 | [x] | lib/features/auth/**, lib/features/profile/**, lib/app/router.dart | Sign-up, sign-in, reset, profile setup and auth/profile redirects. Verified live on the Pixel 7 Pro emulator against dev |
| P3.9 | Supabase Free project + private `chat-media` bucket | P0 | — | [x] | supabase/config.toml, supabase/migrations/20261213000000_chat_media_and_notify.sql | Project `chat-dev` (ref `rgsqetlqpqfcnjpjiqzm`, eu-west-1, Free) in org FreeComp; migration applied via Management API; bucket private, 50 MB cap, 19 MIME types; RLS on both tables |
| P3.10 | Edge Functions `media-url` and `notify` | P0 | P3.9, P3.11 | [x] | supabase/functions/**, tests/rules/*.e2e.mjs | Deployed. Policy unit tests 4/4; live e2e 11/11. FCM delivery to an Android emulator verified 2026-12-13 (`push.e2e.mjs`). Fixed: service_role lacked table grants, so every notify call reported a false "duplicate" (migration 20261213010000) |
| P3.11 | Firebase service account key stored only as a Supabase secret | P0 | P3.9 | [x] | — | One key for `firebase-adminsdk-fbsvc` created via IAM API and written straight to Supabase secrets (`FIREBASE_SERVICE_ACCOUNT`, `FIREBASE_PROJECT_ID`); never on disk or in git |

Environment notes:
- Firebase emulator requires JDK 21+. A portable Temurin 21 lives in `%USERPROFILE%\.jdks\jdk-21.0.13.1+2`; set `JAVA_HOME` to it before `npm test` in `tests/rules`.
- Supabase CLI token (scoped to `chat-dev`, expires 2026-12-20) is stored at `%USERPROFILE%\.config\chat-dev\supabase_token`, outside the repo. Renew it in Supabase › Account › Access Tokens.
- Leftover e2e data on dev: test conversations `d_<uid>_<uid>` and one 1×1 PNG under `chat-media/`; test users are deleted by the script.
- `android/gradle.properties` sets `kotlin.incremental=false` (cross-drive cache bug); `compileSdk = 37`, `minSdk = 23`, core library desugaring on.

## Phase 4 — Core messaging
- [x] P4.1 direct conversation create (deterministic id), user search by username/name
- [x] P4.2 send/receive text (Firestore offline queue; a dedicated outbox UI is still `[ ]`)
- [x] P4.3 conversation list (memberIds query + member states, pinned first)
- [x] P4.4 message pagination (growing live window, 30 per page)
- [x] P4.5 unread counts (`count()` aggregation since lastReadAt) and read watermark on open
- [x] P4.6 archive / pin / mute / mark unread; delete for me (long-press, any message but system
  lines) and Clear chat (Contact info / Group info), both private to me in
  `users/{uid}/hiddenMessages/{cid}_{mid}` and `users/{uid}/cleared/{cid}`, so other members
  cannot see what I hid. The list preview goes blank for a hidden last message. Verified live
  2026-12-14.
- Verified live on the emulator: receive, reply, sent tick. Read ticks covered by unit tests only.

## Phase 5 — Advanced messaging
- [x] Groups: create with members, info/edit, add/remove members, admin roles, permissions
  (send / add members / edit info), ownership transfer, leave. Rule-validated client batches
  (ADR-001), no callables. Verified live on the emulator 2026-12-13.
- [x] Group bubbles: sender photo beside the newest message of each run from one sender (2026-12-14)
- [x] Replies (compose, render, quoted author, tap quote to jump with highlight, swipe to reply with a haptic tick; RTL-aware) · [x] delete for everyone · [x] edit · [x] reactions · [x]
  forwarding · [x] pins · [x] starred · [x] search (in a chat)
- [x] Group system lines: added / removed / left, made or dismissed as admin, ownership handed
  over, and renamed each write a centered line (`type: system`, `event` map) in the same batch as
  the change. The rules check every line against the change it came with, so a line cannot be
  faked; lines cannot be deleted for everyone and do not change the chat list preview.
  Verified live 2026-12-14.
- [x] Group photos: Group info › camera button (for whoever may edit group info) › Choose /
  Remove photo. Picked from the gallery, resized on device (≤640 px), uploaded to the private
  `chat-media` bucket at `cid/photo/<uuid>.<ext>` through the `media-url` function (`group-photo`
  checks the edit-info permission; 5 MB, jpeg/png/webp), then `photoPath` is set with a
  "changed / removed the group photo" line. Members see it through signed URLs in the chat
  list, chat header, forward sheet and group info. `group-photo-cleanup` deletes replaced files.
  Verified live 2026-12-14.
- Known gaps (group photos): no cropping (centre-cut to a circle); no camera option.
- [x] Profile photos: chat-list menu › Profile (name, username, photo) › camera button ›
  Choose / Remove photo. Same resize as group photos, uploaded through `media-url`
  (`profile-photo`, path `profiles/<my uid>/<uuid>.<ext>`, chosen by the server), then
  `profiles/{uid}.photoPath` is set. Shown via signed URLs in the chat list, chat header,
  forward sheet, new-chat search, member picker and group member list; initials otherwise.
  Visible to any signed-in user except when either of the two blocked the other (checked by
  the function). `profile-photo-cleanup` deletes replaced files, and files older than a
  removal at once. Verified live 2026-12-14.
- [x] Edit name and bio: Profile › Name / About open an editor (name 1–60 characters, bio up to
  140, empty bio removes it); search follows the new name. Tapping a direct chat's header opens
  Contact info (photo, name, @username, About, Block/Unblock, Report). Verified live 2026-12-14.
- [x] Retry spinners: an app-wide retry policy retries only connection problems (3 quick tries);
  permission, not-found and other errors show at once instead of ~40 s of spinner. Replaces the
  invite-preview-only fix. Verified live 2026-12-14.
- [x] Deleted accounts: a person whose profile is gone shows as "Deleted account" everywhere
  (chat list, header, group members, reactions, search, starred) and Contact info says the account
  was deleted. Owners may delete their own profile; the test-bot cleanup now does. 42 leftover
  bot profiles/usernames on chat-dev removed 2026-12-14.
- Known gaps (name and bio): usernames cannot be changed; group member lists show no bio;
  old system lines show the current name, not the name at the time.
- Known gaps (profile photos): no cropping or camera option; message bubbles in groups show no sender photo; installed with a profile build on the
  emulator (debug APK did not fit its storage).
- [x] Invite links: Group info › Invite via link (for whoever may add members) › create, copy,
  reset or turn off `https://khaledshahien-chat-dev.web.app/join/<code>` (22-character random
  code). Tapping the link opens the app (Android App Links, verified via `assetlinks.json` on
  free Firebase Hosting; without the app a short page shows) or paste it in chat list ›
  Join with link. The join screen shows name, photo and member count from the
  `invite-preview` function; Join adds me as a plain member with a "joined via invite link"
  line, checked only by the rules. A link opened while signed out or starting is kept until
  the app is ready. Verified live 2026-12-14.
- [x] Share link: opens the system share sheet with `Join "<group>" on Chat: <link>`
  (`share_plus`, user-requested). Verified live 2026-12-14.
- Known gaps (invite links): no admin approval; anyone with the
  link joins, including someone an admin blocked or removed earlier (until the link is reset);
  `assetlinks.json` lists only the debug signing key; no QR code.
- Known gaps (system lines): changes made before this have no lines; description and
  permission changes write none; group creation has no "created the group" line.
- [x] Starred messages: long-press › Star / Unstar (my own private list in
  `users/{uid}/starred`, rules tightened 2026-12-14). Starred bubbles show a small star. Chats ›
  ⋮ › Starred messages lists them newest first with sender › chat; each message is read live, so
  deleted or no-longer-readable ones say "no longer available". Tapping opens the chat at the
  message (`/conversation/:id?focus=`); the star button unstars. Verified live 2026-12-14.
- Known gaps (starred): the list reads each message one by one (up to 200); stars survive
  leaving a chat (shown as unavailable until unstarred).
- [x] Search in a chat: search icon in the chat's app bar. Each message carries `searchTokens`
  (schema change + composite index, user-approved 2026-12-14): words and word beginnings,
  lowercased, Arabic marks removed and letter variants folded. Firestore is asked for the
  longest query word; the app keeps messages holding every word. 50 newest results; tapping one
  jumps to it (same jump as pins). People I blocked are left out in groups. The first search in
  a chat on a device indexes my own messages among the 500 newest that predate search.
  Verified live 2026-12-14.
- Known gaps (search): no search across all chats; no matching inside words ("eting"); others'
  messages sent before search exist only once their own app indexes them; only the newest 500
  of my old messages are indexed; the word index is readable by chat members just like the text.
- [x] Pinned messages: long-press › Pin / Unpin. Up to 3 per chat in `pinnedMessageIds` on the
  conversation (schema change, user-approved 2026-12-14); pinning a 4th drops the oldest (with a
  notice). Groups follow the edit-info permission (admins by default); direct chats allow either
  member unless blocked. A bar under the app bar shows one pin at a time ("Pinned message 2 of 3"),
  loaded live so edits show and deleted ones disappear; tapping it scrolls to the message (loading
  older pages if needed), tints it, and moves on to the next pin; × unpins. Verified live 2026-12-14.
- Known gaps (pins): no system line saying who pinned; no push; across a block neither side can
  unpin either; a pin of a message from someone I blocked shows only the hidden-message text.
- [x] Forwarding: long-press › Forward on any message that is not deleted or a system line
  (messages with files only once they reached the server). A sheet lists the chats I can post
  in (no direct chat with someone I blocked, group send permission respected) and takes up to 5.
  Each chat gets a new message with `forwarded: true` (rule-checked) and the same type, text,
  files or location; no reply quote or mentions are copied. Files are copied inside Supabase by
  the new `media-url` `forward` action (user-approved 2026-12-14), which checks I am in both
  chats, that the source message is not deleted and that each file sits under that message's
  own folder; so the copy keeps working if the original is deleted. Bubbles show "Forwarded".
  Verified live 2026-12-14.
- Known gaps (forwarding): no "forwarded many times" marker or original sender; if the message
  write is refused after the files were copied (for example the other person blocked me), the
  copies stay in storage unused; text forwards say "Forwarded" before the server answers and
  then report a refusal.
- [x] Edit: long-press › Edit on my own text message within 15 minutes (only once it reached
  the server). The composer switches to edit mode (banner with the original, Cancel, a check
  button, no attach). One batch writes the text and `editedAt` (server time) and, when it was the
  chat's last message, the list preview (new `summaryEdited` rule). Bubbles show "edited".
  Verified live 2026-12-14 (bot sees new text, `editedAt`, updated preview).
- [x] Reactions: a `reactions: {uid: emoji}` map on the message (schema changed, user-approved
  2026-12-14), so the open chat's message listener carries them at no extra reads. Long-press
  shows 👍 ❤️ 😂 😮 😢 🙏 plus "+" for any keyboard emoji (one grapheme); tapping my current one
  removes it. Chips under the bubble, mine highlighted; tapping them lists who reacted, and my
  row removes mine. Reactions from people I blocked are left out. Verified live 2026-12-14.
- Known gaps (reactions): no push for reactions; the chat list does not show them; a deleted
  message keeps the map in Firestore (hidden in the app).
- Known gaps (edit): no edit history; pushes already delivered and reply quotes keep the old
  text; mentions are not re-parsed on edit.
- [x] Delete for everyone: long-press › Delete for everyone on my own message within 1 hour, with
  a confirm dialog. One batch clears text/attachments/location/mentions and, when it was the
  chat's last message, sets only the list preview to "This message was deleted" (new
  `summaryDeleted` rule). Then the app asks `media-url` to remove each stored file; the server
  checks the caller is the sender and the message is deleted, and refuses download links for
  deleted messages (410). Reply quotes of a deleted message show the placeholder. Verified live
  2026-12-14 (bot: delete of my file 403, list preview updated, content gone, new link 410, a
  signed URL issued before the delete stops working).
- Known gaps: push notifications already on other devices keep the text;
  copies a recipient already downloaded or opened stay on their device; a reply's stored quote
  keeps the text in Firestore (only hidden in the app while the original is loaded).
- Known gap: deleted accounts keep a searchable profile and username claim (rules forbid profile
  deletion). Needs an account-deletion flow (Phase 9).

## Phase 6 — Media
- [x] Attachment pipeline: upload first via `media-url` signed URL, then the message batch, so no
  message ever points at a missing file. Per-conversation upload queue that survives leaving the chat.
- [x] Images: gallery (up to 10) or camera, resized on device (long edge 1600, quality 80), caption
  on the first photo, upload progress, "Not sent" with retry/discard, bubble with signed-URL loading
  (URL cached until 5 min before expiry), sender sees own bytes without re-downloading, zoomable
  full-screen viewer. Verified live on the emulator 2026-12-13.
- [x] Voice messages: the mic replaces send while the composer is empty; tap to record (AAC-LC
  mono 48 kbps in m4a, 15 min cap, under 1 s discarded), live level bar, discard or send. Uploaded
  through the same upload-first queue with `durationMs` and a 40-bar waveform. Bubble: play/pause,
  tap or drag on the waveform to seek, position/length, 1× / 1.5× / 2×; one note plays at a time
  and audio stops when leaving the chat. Microphone permission is asked on first tap only; refusal
  shows a message. Verified live 2026-12-13 (send, receive, seek, speed, refusal, retry).
- [x] Documents: attach › Document opens the system file picker (no storage permission; the
  permissions open_filex adds are removed in the manifest), filtered to PDF, DOC/DOCX, XLSX, PPTX,
  ZIP and TXT, up to 50 MB; type and size are checked again in the app and by `media-url`.
  Same upload-first queue as images; the message is `type: 'file'` with the display name kept
  in the attachment. Bubble: type icon, name, type and size; tap downloads through a signed URL
  into the app's cache folder and hands it to an installed app (open_filex), reusing the local
  copy next time. Verified live 2026-12-13 (send, receive, open PDF in the system viewer,
  "Open with" for TXT, offline message, `.exe` refused by the server with 415).
- [x] Location (one-off, not live): attach › Location asks for "while using the app" permission
  on that tap only, takes one GPS fix through the platform LocationManager (not Google Play
  services, so Google's "Location Accuracy" opt-in is never required), and shows the point and
  its accuracy for confirmation before anything is sent. Stored as `location: {lat, lng,
  accuracy}` (5 decimals, whole metres), validated by the rules. Bubble: pin, coordinates,
  accuracy; tap opens the Google Maps URL in a maps app or the browser. No map tiles, API keys
  or billing. Verified live 2026-12-13 (deny then allow, send, bot reads exactly the confirmed
  point, invalid latitude refused by the rules, received point opens in Google Maps, cancel
  sends nothing).
- Known gap: no in-app map preview and no live location; GPS-only fixes can be slow indoors.
- Known gap: the bubble's download arrow stays after the file is cached; documents are not
  saved to the user's Downloads folder (share from the opening app instead).
- Known gap: a document is read into memory before upload (50 MB cap keeps it bounded).
- Known gap: no background playback or lock-screen controls, and playback is not paused for an
  incoming call; recording stops if the app is killed (nothing is sent).
- Known gap: the stored duration comes from a stopwatch. On the emulator the audio driver pads
  silence, so the file ran longer (17.9 s for 11.5 s); the player shows the file's real length once
  loaded. Check on a physical device.
- [x] On-disk image cache: chat images are kept in the app's private cache folder by storage path
  (paths are never reused, so nothing goes stale), up to 200 MB, least recently seen dropped first,
  cleared on sign-out. My own uploads go there too. A restart opens them with no signed URL or
  download, even offline. Profile and group photos are not cached on disk, because a block ends
  access to them. Verified live 2026-12-14.
- [ ] Thumbnails (`thumbPath`): deferred. Images are already resized on device before upload, and
  thumbnails would need a second upload plus matching forward, delete and cleanup paths.
- [x] Upload retry after a lost response: `media-url` issues overwriting upload URLs, but only
  while the message doc does not exist yet (once sent, nobody can swap its file). Reproduced the
  409 against the old function with `bots.e2e.mjs upload-retry`; Deno test passes. Deployed
  2026-12-16 and verified live: a second URL for the same message id is 200, and after the message
  is sent the request is refused with 409 "message already sent".
- Known gap: discarded or deleted messages leave their object in `chat-media` (no cleanup job on
  the free tier yet).

## Phase 7 — Presence & delivery
- [x] Presence on RTDB (no mirror function; Spark has none): one session node per app instance at
  `status/{uid}/sessions/{sid}`, removed by `onDisconnect`, and `lastSeen/{uid}` stamped with the
  server time on disconnect. Online only while the app is in the foreground. Header shows
  "online" / "last seen today at HH:mm" / yesterday / weekday / date. Verified live 2026-12-13.
- [x] Privacy: `privacy/{uid}` {online, lastSeen} = everyone | nobody, Privacy screen in the menu.
  Hidden values are refused by the RTDB rules, not just hidden in the UI (verified: a member got
  permission-denied). No reciprocity rule yet (hiding yours does not hide others' from you).
- [x] Typing: `typing/{typingKey}/{uid}` with a per-conversation secret key from the conversation
  doc, refreshed every 3 s, stopped after 4 s idle / on send / on leaving, removed on disconnect,
  ignored by readers after 6 s (server-time offset). Shown in the chat header and the chat list
  ("X is typing…", "X and Y are typing…", "N people are typing…" in groups).
- [x] Delivered receipts and message info: the app stamps `lastDeliveredAt` when the chat list
  sees a newer message from someone else (one write per new message); ticks go sent → delivered
  (grey double) → read (coloured) once every member who was in the chat at the time got there.
  Long-press › Info on my own message lists Read by / Delivered to / Not delivered yet, live.
  Verified live 2026-12-14 in a 3-person group.
- [x] Read receipts setting (Privacy › Read receipts). Off: in direct chats my read time goes to
  `users/{uid}/reads/{cid}`, which only I can read, instead of the member doc. The other person
  sees "Delivered", and in return I don't see their reads; unread counts use the later of both
  times. Group chats always share reads. Verified live 2026-12-14 (bot saw no read time while off;
  my tick showed Delivered, then Read once turned back on).
- [x] Delivered from a background push: the background message handler stamps `lastDeliveredAt`
  when a message push arrives while the app is closed or in the background (signed-in user,
  server time; best effort). Verified live 2026-12-14 with the app process killed: delivered
  moved 10 s after the bot's message, read unchanged.
- Known gaps (receipts): muted chats get no push, so their delivery is recorded only when the app
  opens; no per-person read times.
- [ ] "my contacts" privacy option

## Phase 8 — Push
- [x] Token registry (`users/{uid}/devices/{deviceId}`, refresh, removal on sign-out)
- [x] Fan-out with preview privacy (Edge Function `notify`) · Android channels messages/groups/mentions
- [x] Foreground display (local notification, suppressed for the open chat)
- [x] Deep links: background tap and cold-start tap both open the chat (list underneath, so Back
  returns to it). The cold-start tap used to land on the chat list because it was pushed before
  sign-in loaded; taps now wait for a signed-in profile (`PendingChatTap`). Verified live 2026-12-14.
- [x] Per-chat mute: 8 hours / 1 week / Always from the chat list (long-press), Contact info and
  Group info, with "Muted until 20:30" / "Muted until Mon 21 Dec" / "Muted" labels. "Always" is a
  `mutedUntil` in year 9999, so rules and `notify` need no change; mentions still break through.
  Verified live 2026-12-14 (notify sent 1 → skipped 1 while muted → sent 1 after unmute).
- [ ] iOS (blocked by B2)

## Phase 9 — Privacy & safety
- [x] Block / unblock from the direct chat menu (confirm dialog), blocked list in Privacy ›
  Blocked. Enforced by the existing Firestore rules (`blocks/{blocker}_{blocked}`): no messages either
  way in the direct chat, no new direct chat, no adding to groups. The blocked person is not told;
  their send is refused and shows "This message could not be sent." Verified live 2026-12-13.
- [x] Report a person (chat menu) or a message (long-press), reason + optional note (≤500), with
  "also block". Create-only `reports/*`, unreadable from any client; reviewed in the Firebase console.
- [x] A block also hides online / last seen both ways, enforced by the RTDB rules through a mirror
  `blocks/{blocker}/{blocked}: true` that the app keeps in step with Firestore (written only by the
  blocker; a false entry can only hide the writer and that one person from each other). Typing from
  people I blocked is filtered out on my side; the blocker's composer is closed, so they send none.
  Denied presence reads are retried every 20 s, so a lifted block or privacy change reappears
  without reopening the chat. Verified live 2026-12-13.
- [x] Blocks in shared groups: the blocked person can still post (one member cannot silence
  another for the whole group), but for the blocker their messages collapse to "Message from
  someone you blocked · Show" (Show lasts for the current visit), reply quotes of their messages
  and a chat-list preview of their last message are hidden too, and `notify` skips anyone who
  blocked the sender, mentions included. The block dialog says so. Verified live 2026-12-14.
- Known gaps: the blocked person still sees the blocker's typing and messages in a shared group
  (by design: they are not told about the block); no moderation tooling or report retention job
  yet.
- [ ] Rate limits · "my contacts" privacy option. Presence privacy settings: done in Phase 7.

## Phase 10 — UI/UX
Design system tokens (light/dark) · bubbles · composer · animations · audio service · haptic
service · accessibility pass — all `[ ]`.

## Phase 11 — Reliability
Sync service · interrupted uploads · ordering · performance pass — all `[ ]`.

## Phase 12 — Testing
Unit · widget/golden · rules · functions · integration (emulator, two users) · performance — all `[ ]`.

## Phase 13 — Production
Prod project · App Check enforce · release signing · backups · final build — all `[ ]`.

## Blockers

| ID | Blocker | Needed from owner |
|----|---------|-------------------|
| — | No open blockers | B1 (Supabase) and B3 (service account) resolved 2026-12-13 |
| B2 | iOS push | Apple Developer account + APNs key (can be deferred; Android first) |

## Sequencing note

ADR-001 (2026-12-13): Blaze cancelled; Cloud Functions tasks replaced by rule-validated client writes
and Supabase Edge Functions. Auth and messaging UI (P3.8, Phase 4) do not depend on Supabase and
continue while B1/B3 are open.
