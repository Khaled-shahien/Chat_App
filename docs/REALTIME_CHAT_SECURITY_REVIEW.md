# Real-Time Chat — Security Review

_Phase 2 threat model and control plan. Controls are **designed, not yet implemented or tested**;
each row gets a test reference when Phase 9/12 verifies it._

## Trust boundaries (free-tier model, ADR-001)

1. Flutter client — untrusted.
2. Firestore and RTDB security rules — the **only** enforcement for data writes (no Cloud
   Functions on Spark). Roles, membership, summaries and blocks are all rule-validated batches.
3. Supabase Edge Functions — trusted; hold the Firebase service account (Supabase secret) and
   are the only path to media (signed URLs) and FCM sending. They verify the caller's Firebase
   ID token and membership on every call.

## Controls

| Threat | Control | Verified by |
|--------|---------|-------------|
| Presence / typing snooping | RTDB rules: own sessions only, `nobody` hides status and last seen; typing nodes keyed by a member-only secret | tests/rules ✔ |
| Reading others' conversations | Rules require member doc for conversation, messages, members, pins | tests/rules ✔ |
| Spoofing sender | `request.resource.data.senderId == request.auth.uid` | tests/rules ✔ |
| Editing others' messages | Update allowed only for sender; field allow-list; 15 min window | tests/rules ✔ |
| Escalating group role | Role changes rule-checked: admins promote members, only owner demotes admins, owner role only via atomic transfer | tests/rules ✔ |
| Posting in admin-only group | Rule reads `permissions.send` and caller role | tests/rules ✔ |
| Messaging a blocker | Rules check both block directions for direct chats, chat creation and group adds | tests/rules ✔ |
| Harassment inside a shared group | A block cannot stop someone posting to a group others are in, so for the blocker their messages, reply quotes and list preview are collapsed, and `notify` reads `blocks/{recipient}_{sender}` with the service account and sends no push (mentions included). The blocked person is not told | widget tests, live: push sent before the block, skipped after, other member unaffected ✔ |
| Malformed documents | A member could store a field with an unexpected type, and the app ended the stream for everyone in that chat. The app reads such fields as missing; the rules check the shape of attachments (one file, under its own message), quotes (a real message and its real author), member state, previews and descriptions | rules tests, unit tests ✔ |
| Made-up quotes | The quote inside a reply is written by the person who replies. The rules check the quoted message and its author; the text cannot be checked, so the app shows the original when it is loaded | rules + widget tests ✔ |
| Tampering with others' reactions | Members may write only `reactions.{their uid}` on a message (the rule checks the map diff touches only that key), with a bounded string, never on deleted messages, and only when they may post (direct-chat blocks, group send permission). Reactions from people I blocked are hidden in groups | rules tests, live ✔ |
| Group photos | Stored in the private bucket; viewed only by members via 1-hour signed URLs. Upload URLs are issued only to members allowed to edit group info, for a server-chosen path `cid/photo/<uuid>.<ext>` (5 MB, images only); rules accept only such a path for that group. Cleanup only deletes files that are not the group's current photo | Deno + rules tests, live ✔ |
| Profile photos | Stored in the private bucket at a server-chosen path in the owner's folder (`profiles/<uid>/`); the rules accept `photoPath` only in that folder. `media-url` gives a 1-hour signed URL to the owner, or to another signed-in user for the current photo only, and refuses (403) when either of the two blocked the other; the app also shows initials for people I blocked. Old files are deleted by the server. The photo is as public as name and username to signed-in users; there is no "contacts only" setting yet |
| Group invite links | Codes are 22 random letters/digits (~131 bits) from a secure generator; `invites` cannot be listed. Only the group's current code works: the rules check `inviteCode` and the invite doc on every join, and a reset or turn-off deletes the old doc in the same batch. A joiner can add only themself, as a plain member, with a matching line. `invite-preview` returns name, photo (10-minute signed URL) and member count only for a current code, rate-limited; it never lists members. Anyone holding the link can join, so the app replaces the link whenever a member is removed; App Links are verified with the debug key only |
| Name and bio | Owner-only writes; name 1–60 and bio ≤140 characters as text, enforced by the rules. The rules now require the search key to equal the lowercased name, so nobody can hide extra search terms (for example to show up for other people's names); all existing profiles matched before deploying. Bios are public to signed-in users, like names |
| Profile delete | Owner-only (`isSelf`), previously denied for everyone. Deleting your profile takes you out of search; it cannot touch anyone else's. Chats keep the uid and show "Deleted account" |
| Image disk cache | Chat images only, in the app-private cache folder, file names derived from storage paths with unsafe characters replaced (no path traversal). Cleared on sign-out so a next account on the device sees nothing. Someone removed from a group keeps images they already saw on disk, the same as any screenshot. Profile and group photos are not cached on disk, so a block still hides them |
| Upload retry (upsert) | Upload URLs overwrite only while `conversations/{cid}/messages/{mid}` does not exist, so another member (or the sender after sending) cannot replace a delivered file. Message ids are random and unknown to others before the doc is written |
| Read receipts off | Reads in direct chats go to `users/{uid}/reads/{cid}` (owner-only, server time, member of the chat) instead of the member doc the other person can read. Group chats always share reads, and the setting says so |
| Delete for me / clear chat | The old `hiddenMessages` rule allowed any owner write with no shape check; it now requires the starred-style shape (ids matching, server time, member of the chat). Hidden ids and cleared times live under `users/{uid}`, readable only by me, not on the shared member doc |
| Group system lines | Written by the actor in the same batch as the change; rules require the line to match that change (membership change record, role before/after, owner before/after, name before/after), with only fixed fields and server time, so members cannot post fake "X added Y" lines | rules tests, live ✔ |
| Starred messages | Stars live under `users/{uid}/starred`, readable and writable only by that user; creating one requires membership of the chat, a doc id matching chat and message, and server time; no text is copied, so a star never shows content the user can no longer read | rules tests, live ✔ |
| Search index | `searchTokens` copies words of the message, so it is readable only by chat members (same rule as the text) and is removed with the content on delete for everyone. Only the sender writes it (with the text, on edit, or once on an old message); the rules cap its size but cannot check it matches the text, so a sender could only mislabel their own messages. No search across chats, so no new cross-chat read path | rules tests, live ✔ |
| Pin tampering | Pins are a ≤3-id list on the conversation; the rule allows only that field to change, at most one new id (placed first) that must be a live message of the same chat, no duplicates, group edit-info permission, and no block in a direct chat. Pin previews are read through normal message reads, so a pin never reveals more than the reader can already see | rules tests, live ✔ |
| Forwarding as a way to read another chat's files | `media-url` `forward` copies files only when the caller is a member of both chats, the source message exists and is not deleted, and every stored path sits under that message's own folder (`cid/mid/`), so a hand-written message pointing at someone else's file is refused. Copies get new paths in the target chat; download checks stay per chat. The message write itself goes through the normal create rule (`forwarded` must be `true`, blocks and group send permission apply). Spam: 5 chats per forward, plus the existing 60 calls/min limit on `media-url` | Deno + rules tests, live ✔ |
| Deleted content lingering | Delete for everyone clears the message fields in the rules-checked update and blanks the list preview in the same batch; the stored file is removed by `media-url` (sender only, message must already be deleted) and any new download link is refused with 410. Remaining exposure: notifications already delivered, files a recipient already saved, and reply quotes stored in other messages | rules tests, unit tests, live ✔ |
| Media access by non-members | Private Supabase bucket; signed URLs issued only after membership check | edge function tests (pending) |
| Oversized / wrong-type uploads | Edge function validates size/type before issuing an upload URL; bucket has size and MIME limits | pending |
| Covert recording | Microphone is used only after the user taps record, with a visible timer and red dot; permission requested at that moment, never at start-up; temp file deleted after upload or discard | code review, live check ✔ |
| Malicious or oversized documents | Allow-list of document types by extension in the app and by MIME in `media-url` and the bucket (executables, APKs and HTML refused: `.exe` got 415 live); 50 MB cap checked before reading the file; display name stripped of control characters and shortened; local file name stripped of path characters and `.`/`..`; files are opened by another app, never parsed or rendered by this app | unit + widget tests, live check ✔ |
| Document storage on device | Downloaded copies live in the app's private cache folder (not shared storage); no storage or media permissions are requested; another app sees a file only through a temporary content URI when the user taps it | live check ✔ |
| Location disclosure | Read only after the user taps Attach › Location, and sent only after they confirm the shown point and accuracy (Cancel sends nothing); foreground permission only (no background location in the manifest); a single fix, never tracked or updated; the platform LocationManager is used, so no Google "Location Accuracy" data sharing is needed; no third-party map or geocoding service sees the point unless the reader taps it | widget tests, live check ✔ |
| Forged location messages | Rules require `location` exactly when `type == 'location'`, with only `lat`/`lng`/`accuracy`, numbers in range (lat ±90, lng ±180, accuracy 0–100 km) | rules tests ✔, live: lat 95 refused |
| Enumerating emails/phones | Only `profiles` is searchable; email lives in owner-only `users/{uid}` | tests/rules ✔ |
| Spam / flooding | Message size/field limits in rules; edge functions rate-limit per uid; reports. Per-message rate limiting in rules dropped (would double write cost) | partial |
| Forged notifications | FCM sent only from the `notify` edge function, which re-reads the message server-side and checks sender == caller; no server keys in the app | pending |
| Stolen FCM tokens | Device docs readable only by owner. Signing out removes the device doc and drops the token itself; without a connection the token is dropped before the next account registers | tests/rules ✔ (read), unit tests ✔ |
| Abuse of backend from scripts | App Check enforced in production | deployment checklist |
| Secret leakage | `google-services.json` / `firebase_options_dev.dart` are app identifiers, not secrets; service-account key only in Supabase secrets; `.gitignore` blocks `*service-account*.json` | repo scan |
| Sensitive logging | Logger strips message text and tokens; Crashlytics custom keys never include content | code review |
| Lock-screen exposure | Per-user preview setting applied in `notify` when building the payload | pending |

## Encryption statement

Data is encrypted in transit (TLS) and at rest (Google Cloud default encryption).
**The application does not provide end-to-end encryption and must not be described as doing so.**

## Open items

- Decide moderation workflow for `reports` (console review vs admin tool) — Phase 9.
- Penetration-style test with a second account against the emulator — Phase 12.
