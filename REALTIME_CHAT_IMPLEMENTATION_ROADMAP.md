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

| ID | Task | Pri | Deps | Status | Notes |
|----|------|-----|------|--------|-------|
| P3.1 | Rename app ID to `com.khaledshahien.chat` (Android + iOS) | P0 | P1.2 | [ ] | |
| P3.2 | Create Firebase dev project + Blaze | P0 | — | [!] | Needs owner: billing account link |
| P3.3 | `flutterfire configure`, flavors dev/prod | P0 | P3.1, P3.2 | [ ] | |
| P3.4 | Project skeleton: folders, Riverpod, go_router, theme, lints, CI | P0 | P3.1 | [ ] | Can proceed before P3.2 |
| P3.5 | Emulator suite config + `firebase.json` | P0 | — | [ ] | Works without cloud project (demo project id) |
| P3.6 | Firestore/RTDB/Storage rules v1 + rules tests | P0 | P3.5 | [ ] | |
| P3.7 | Functions scaffold (TS), `onMessageCreated` stub, tests | P0 | P3.5 | [ ] | |
| P3.8 | Auth: email + Google, username claim, profile | P0 | P3.3–P3.4 | [ ] | |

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
| B1 | Firebase project on Blaze | Create/approve project and link billing |
| B2 | iOS push | Apple Developer account + APNs key (can be deferred; Android first) |

## Sequencing note

Phase 3 tasks P3.1, P3.4–P3.7 do not need the cloud project: development runs against the local
emulator suite, so work continues while B1 is open.
