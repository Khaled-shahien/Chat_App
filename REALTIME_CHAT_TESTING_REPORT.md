# Real-Time Chat — Testing Report

_Records results as phases complete; nothing is reported as passing until it has actually run._

## Planned test layers

| Layer | Tooling | Runs where |
|-------|---------|-----------|
| Unit | `flutter_test`, fakes for repositories | CI + local |
| Widget / golden | `flutter_test` | CI + local |
| Security rules | `@firebase/rules-unit-testing` against emulators | CI + local |
| Edge Functions | Deno tests with mocked Firestore/FCM | local |
| Integration | `integration_test` against emulators, two signed-in users | local device/emulator |
| Push | Manual on a physical device (FCM cannot be fully emulated) | manual, documented |

## Results log

| Date | Phase | Suite | Result |
|------|-------|-------|--------|
| 2026-12-13 | P3.6 | Firestore rules (`tests/rules`, emulator) | 26/26 pass: membership, sender spoofing, server timestamps, edit/delete windows, roles, counters, reactions, usernames, profiles, reports, blocks |
| 2026-12-13 | P3.4 | `flutter analyze` | No issues |
| 2026-12-13 | P3.4 | `flutter test` | 1/1 pass (theme) |
| 2026-12-13 | P3.4 | `flutter build apk --debug` | Success |
| 2026-12-13 | P3.6b | Rules v2 (Firestore 46 + RTDB 6, emulator) | 52/52 pass: direct/group creation, membership add/remove, roles, ownership transfer, permissions, summaries, blocks, presence privacy, typing keys |
| 2026-12-13 | P3.10 | Edge policy unit tests (`node --test --experimental-strip-types`) | 4/4 pass |
| 2026-12-13 | P3.10 | Live e2e `tests/rules/edge.e2e.mjs` (dev Firebase + Supabase) | 11/11 pass. FCM delivery to a real device: not yet tested |
| 2026-12-13 | P3.8/P4/P8 | `flutter analyze` | No issues |
| 2026-12-13 | P3.8/P4/P8 | `flutter test` (unit + widget with fakes) | 23/23 pass. Found and fixed a bug: a member with no read watermark was ignored, so messages showed as read too early |
| 2026-12-13 | P3.8/P4/P8 | `flutter build apk --debug` | Success |
| 2026-12-13 | P8 | Live on Android emulator (Pixel 7 Pro, API 36, Google Play) vs dev | Pass: sign-up → profile setup → empty list; a bot user's message produced a real FCM notification while backgrounded; tapping it opened the chat; reply sent with sent tick. Found and fixed: Supabase service_role lacked table grants, so `notify` silently sent nothing |
| 2026-12-13 | P3.10 | Live e2e `edge.e2e.mjs` after the fix | 11/11 pass (dedupe check now meaningful) |
| 2026-12-13 | P5 groups | Rules (emulator) incl. app-shaped batches (arrayUnion/arrayRemove/deleteField, transfer then leave) | 57/57 pass |
| 2026-12-13 | P5 groups | `flutter test` (GroupPolicy unit + GroupInfoScreen widget by role) | 32/32 pass; `flutter analyze` clean |
| 2026-12-13 | P5 groups | Live on Android emulator with two bot users (`tests/rules/bots.e2e.mjs`) | Pass: create group with 2 members; bot message shows with sender name; push skipped for the open chat; promote to admin; "admins only" sending rejects the member (permission-denied) and allows the admin; remove member (they lose access); transfer ownership; leave. Not tested: group push while backgrounded |
| 2026-12-13 | P6 images | `flutter test` (upload queue: order upload→message→notify, failure+retry keeps id, caption on first, size limit, discard; MediaPolicy; image bubble widget) | 41/41 pass; `flutter analyze` clean |
| 2026-12-13 | P6 images | Live on Android emulator vs dev backend with bot users | Pass: system photo picker (no storage permission needed), send preview with caption, upload placeholder → sent message; bot downloaded my photo through a signed URL, bytes identical (24,716 B JPEG after on-device resize); bot photo rendered in the app; viewer; list preview "📷 From Alpha"; airplane mode → "Not sent" → reconnect → Retry → delivered and downloadable. Not tested: camera capture, multi-select of several photos, iOS |
| 2026-12-13 | P7 presence | `flutter test` (presence labels, privacy map, TypingPolicy expiry and labels, TypingSender throttle/idle stop, typing provider expiry with a fake repo) | 49/49 pass; `flutter analyze` clean |
| 2026-12-13 | P7 presence | Live on Android emulator vs dev RTDB with a bot user | Pass: bot online → header "online", bot disconnect → "last seen today at 18:29"; bot typing → "typing…" in header and chat list, cleared after it stopped; my typing visible to the bot and removed ~4 s after the last key; app to background removes my session and stamps lastSeen, back to foreground re-creates it; Privacy screen toggles → bot reads of my status and lastSeen refused (permission-denied); bot hides lastSeen → header shows nothing. Not tested: groups with several typers, two devices of one user, iOS. Note: the debug build's slow cold start on the emulator (~10–14 s, same before this change) can raise "isn't responding" dialogs when automated taps arrive early |
| 2026-12-13 | P9 block/report | `flutter test` (report reasons match `firestore.rules`, note limits, block id, report sheet with also-block, blocked list unblock, sender reports a server rejection but not an offline error) | 56/56 pass; `flutter analyze` clean |
| 2026-12-13 | P9 block/report | Live on Android emulator vs dev with a bot user | Pass: long-press → Report → Spam + note → server accepted ("Thanks, your report was sent." shown only after the write is acknowledged); chat menu → Block → confirm → composer replaced by "You blocked Bot Alpha."; bot's send refused (permission-denied); Privacy › Blocked shows the bot → Unblock → bot's message delivered with push; bot blocks me → my send refused, rolled back, "This message could not be sent." Not tested: report with "also block" on device (covered by widget test), group-member reports, iOS |
| 2026-12-13 | P9 presence on block | RTDB rules (emulator) incl. block mirror: only blocker writes/reads it, presence and last seen denied both ways, others unaffected, unblock restores | 59/59 pass (Firestore + RTDB) |
| 2026-12-13 | P9 presence on block | `flutter test` (mirror diff, typing filter) | 58/58 pass; `flutter analyze` clean |
| 2026-12-13 | P9 presence on block | Live on Android emulator vs dev (rules deployed) | Pass: bot online → "online"; I block → header blank and bot's reads of my status/lastSeen denied; bot typing (entry present in RTDB) not shown; I unblock → "online" back within 5 s; bot blocks me → blank; bot unblocks → "online" back within 28 s without reopening. Found and fixed: a denied listener never resubscribed, so presence stayed hidden after unblock (also affected privacy changes) |
| 2026-12-13 | P6 voice messages | `flutter test`: waveform resampling (peaks, clamps, NaN/∞), clock, preview, attachment round-trip, upload queue (m4a ticket, duration/waveform/reply on message, oversize refused), recorder bar (no permission, record+send, under 1 s, discard), player (signed URL via repository, pause, speed, one at a time, released on leave, failed link + retry) | 70/70 pass; `flutter analyze` clean |
| 2026-12-13 | P6 voice messages | Live on Android emulator vs dev | Pass: mic permission refused → message, composer back; allowed → recorded 5 s and sent; bot downloaded it via `media-url` (valid AAC m4a, 44.1 kHz mono, 40-bar waveform stored); bot's note received with waveform and 0:06, plays (Android audio track started), progress advances, 1×→1.5×→2×, playing another note stops the first and keeps the speed, leaving the chat releases the player. Found and fixed: playback always failed (auto-disposed signed-URL provider read with no listener); waveform never stored (plugin amplitude stream silent, now polled); no feedback while the recorder finalises (spinner added). Slow cold start briefly showing "Set up your profile": fixed separately, next row |
| 2026-12-13 | Start-up routing fix | `flutter test` router redirect against slow auth + slow profile streams (fakes replay like Firestore): stays on splash until the profile answers, missing profile still reaches setup, sign-out/in without a profile is not stuck, a second account does not reuse the first one's profile, signed out → sign-in | 75/75 pass; new tests fail on the old provider (2 cases), pass on the fix |
| 2026-12-13 | Start-up routing fix | Live: two cold starts on the emulator, screen sampled throughout | Pass: splash → Chats both times, profile setup never shown |
| 2026-12-13 | Documents | `flutter test`: type allow-list (case, no extension, `.pdf.exe`), display-name shortening, sizes; queue uploads a document with its MIME and name and sends a `file` message, oversize refused before upload; bubble downloads once via signed URL then reuses the copy, "no app" and offline messages | 84/84 pass |
| 2026-12-13 | Documents | Live: app → bot PDF (bot download byte-identical), bot → app TXT, PDF opens in the system PDF viewer, TXT shows "Open with", offline tap shows the download error, `.exe` upload refused (415), no storage/media permissions in the installed app | Pass |
| 2026-12-13 | Location | Rules emulator: valid points, edges (±90/±180), out of range, string, missing lng, negative accuracy, extra key, location without type and type without location | 60/60 pass |
| 2026-12-13 | Location | `flutter test`: normalisation, validity, map round trip, labels and maps URL; confirm sheet (send, cancel, denied → try again, service off / denied forever → settings); bubble opens maps, "no app" message; sender refuses invalid points | 95/95 pass |
| 2026-12-13 | Location | Live: permission prompt offers foreground only; deny → message, try again → allow; with Google "Location Accuracy" declined the fused provider failed, fixed by using LocationManager; app → bot point stored exactly; bot lat 95 refused; bot → app point opens at the same coordinates in Google Maps; cancel sends nothing | Pass |
| 2026-12-14 | Blocks in groups | `flutter test`: `BlockPolicy.hides` (group only, not my own, not direct), chat-list preview hidden only for the blocked sender, reply quote placeholder, collapsed bubble Show callback; Deno policy tests | 99/99 pass; 4/4 Deno |
| 2026-12-14 | Blocks in groups | Live, group of me + 2 bots: Alpha's push sent (1) before I blocked Alpha, skipped after (0 sent, 1 skipped); Beta's push still sent; list preview shows "Message from someone you blocked"; Alpha's messages collapsed, Show reveals one with the sender name, collapsed again after leaving and re-entering | Pass |
| 2026-12-14 | Delete for everyone | Rules emulator: preview-only change in the same batch as the delete succeeds; preview without delete, other wording, other message id, someone else's last message, delete after 1 h all fail | 63/63 pass |
| 2026-12-14 | Delete for everyone | `flutter test`: who/when may delete (own, not deleted, < 1 h, pending allowed, not system); sender deletes then removes every file, a failing file removal is not fatal; a refused delete throws and removes nothing | 102/102 pass |
| 2026-12-14 | Delete for everyone | Live: PDF sent to a bot; bot delete of my file → 403; app long-press › Delete for everyone › Delete; bot sees preview "This message was deleted", message with no content fields, new link 410, signed URL from before → 400 (file removed); bubble shows the placeholder | Pass |
| 2026-12-14 | Edit message | Rules emulator: preview follows the edit in one batch; preview alone, another message id, empty preview fail; non-text and deleted messages cannot be edited | 65/65 pass |
| 2026-12-14 | Edit message | `flutter test`: who/when may edit (own, text, delivered, < 15 min, not deleted); trimmed text saved, empty/too long/unchanged not saved; a server refusal reports, an offline error does not; "edited" label | 106/106 pass |
| 2026-12-14 | Edit message | Live: long-press › Edit loads the text into the composer with a banner; "Meet at 5pm" → "Meet at 6pm" › check; bubble shows "edited"; bot sees new text, `editedAt` and preview "Meet at 6pm". Not checked live: Edit hidden on someone else's message (unit test only) | Pass |
