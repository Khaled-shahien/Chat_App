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
| P3.8 | Auth: email sign-up/in, username claim, profile | P0 | P3.3b, P3.4 | [ ] | — | |
| P3.9 | Supabase Free project + private `chat-media` bucket | P0 | — | [!] | — | Blocked: owner creates a free Supabase account and a personal access token |
| P3.10 | Edge Functions `media-url` and `notify` (Firebase ID token verify, Firestore REST, FCM v1) + tests | P0 | P3.9, P3.11 | [ ] | — | Code can be written now; deploy needs P3.9 |
| P3.11 | Firebase service account key stored only as a Supabase secret | P0 | P3.9 | [!] | — | Needs owner approval to create the key |

Environment notes:
- Firebase emulator requires JDK 21+. A portable Temurin 21 lives in `%USERPROFILE%\.jdks\jdk-21.0.13.1+2`; set `JAVA_HOME` to it before `npm test` in `tests/rules`.
- `android/gradle.properties` sets `kotlin.incremental=false` (cross-drive cache bug); `compileSdk = 37`, `minSdk = 23`, core library desugaring on.

## Phase 4 — Core messaging
P4.1 direct conversation create (deterministic id) · P4.2 send/receive text with outbox ·
P4.3 conversation list via `userConversations` · P4.4 message pagination · P4.5 unread counters
(function) · P4.6 archive / pin / mute / mark unread / delete-for-me — all `[ ]`.

## Phase 5 — Advanced messaging
Groups (create, roles, permissions via callables, leave, transfer) · edit · delete for everyone ·
replies · reactions · forwarding · pins · starred · search — all `[ ]`.

## Phase 6 — Media
Unified attachment pipeline · images (compress, multi, viewer) · voice (record, waveform, player,
speed) · documents/PDF · location · upload retry — all `[ ]`.

## Phase 7 — Presence & delivery
RTDB sessions + mirror function · privacy-filtered presence · typing · delivered/read watermarks ·
message info view — all `[ ]`.

## Phase 8 — Push
Token registry · function fan-out with preview privacy · channels · foreground display · deep
links all app states · per-chat prefs — all `[ ]`. Physical-device verification required.

## Phase 9 — Privacy & safety
Block/unblock · reports · privacy settings UI · rate limits — all `[ ]`.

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
| B1 | Supabase Free account | Owner signs up at supabase.com (free, no card) and creates a personal access token |
| B3 | Service account key for push | Owner approves creating one key for `khaledshahien-chat-dev`, stored only in Supabase secrets |
| B2 | iOS push | Apple Developer account + APNs key (can be deferred; Android first) |

## Sequencing note

ADR-001 (2026-12-13): Blaze cancelled; Cloud Functions tasks replaced by rule-validated client writes
and Supabase Edge Functions. Auth and messaging UI (P3.8, Phase 4) do not depend on Supabase and
continue while B1/B3 are open.
