# Real-Time Chat — Technical Audit

_Audit date: 2026-12-13 · Phase 1 of the implementation roadmap_

## 1. Summary

The project at `E:\Projects\01-personal\chat` is **not an existing application**. It is an
unmodified `flutter create` template (the default counter app). There is no authentication,
backend, data layer, design system, routing, notification setup or test suite beyond the
template's counter smoke test.

Consequence: the master brief's "integrate into an existing app" constraints (reuse auth, reuse
profiles, preserve existing features, avoid rewrites) have nothing to bind to. The chat system
will be built as the application itself, with the template code replaced. No existing user
feature is lost by doing so.

## 2. Findings by audit area

| # | Area | Finding |
|---|------|---------|
| 1 | Project structure | Single file `lib/main.dart` (122 lines, counter demo). No folders. |
| 2 | Flutter / Dart | Flutter 3.47.9 stable (2026-10-29); Dart SDK constraint `^3.13.7`. |
| 3 | State management | None (`setState` in the demo). |
| 4 | Navigation | None (single `MaterialApp.home`). |
| 5 | Authentication | None. |
| 6 | Backend / APIs | None. |
| 7 | Database / storage | None. |
| 8 | User profiles | None. |
| 9 | Notifications | None. No FCM, no local notifications, no channels. |
| 10 | Android / iOS config | Template defaults. `applicationId` / `namespace` = `com.example.chat` (must change before any Firebase registration or store release). `minSdk = flutter.minSdkVersion`. Kotlin plugin 2.4.0. iOS has `SceneDelegate.swift` (scene-based lifecycle). Linux, macOS, Windows and Web folders also exist. |
| 11 | Dependencies | `flutter`, `cupertino_icons` only. Dev: `flutter_test`, `flutter_lints ^6.0.0`. |
| 12 | UI / design system | None (default Material theme, `deepPurple` seed). |
| 13 | Testing | `test/widget_test.dart` — counter smoke test only. No CI. |
| 14 | Security / permissions | None declared. No `INTERNET` permission in the main manifest (only debug/profile), which must be added for release. |
| — | Version control | **Not a git repository.** |

## 3. Tooling available on this machine

- Firebase CLI 15.35.0, signed in.
- Node.js 24 (suitable for Cloud Functions 2nd gen and the Firestore emulator).
- Supabase CLI: not installed.

## 4. Integration constraints and risks

1. **Application identifier.** `com.example.chat` cannot be used for Play Store and should not be
   registered in Firebase. A final reverse-domain ID is needed before Phase 3.
2. **Server-side push requires paid tier.** On Firebase, Cloud Functions (needed to send FCM from
   a trusted backend) require the Blaze pay-as-you-go plan, which needs a billing account. On
   Supabase, Edge Functions are on the free tier but FCM still needs a Firebase project for the
   credentials. Either way, FCM itself is free.
3. **iOS push** requires an Apple Developer account (paid) to create an APNs key. Without it,
   iOS push cannot be verified; Android can.
4. **Platforms.** The brief targets mobile. Desktop/web folders exist but will not be in scope for
   chat features (voice recording, FCM background handling differ there). They will be left
   building where cheap, not guaranteed.
5. **No git.** The repository should be initialised before work starts so every phase is
   reviewable.

## 5. Recommended implementation approach

- **Backend: Firebase** (Auth, Cloud Firestore, Cloud Storage, Cloud Functions 2nd gen, FCM,
  App Check, Crashlytics). Rationale in short — full evaluation goes in
  `REALTIME_CHAT_ARCHITECTURE.md`:
  - FCM is a hard requirement; Firebase keeps push, auth, data and functions in one project and
    one security model instead of splitting across two vendors.
  - Firestore's offline persistence covers cached conversations and queued writes out of the box,
    which Supabase's Flutter SDK does not provide.
  - The developer's existing portfolio and tooling already use Firebase.
  - Trade-off accepted: Firestore has weaker full-text search than Postgres; message search will be
    scoped (per-conversation, recent window, cached locally) rather than global full-text.
  - Presence uses **Realtime Database** `onDisconnect`, the only Firebase primitive that reliably
    marks a device offline after an unexpected disconnect; a Cloud Function mirrors it to
    Firestore.
- **Architecture:** feature-first, layered (presentation / application / domain / data), with
  repositories behind interfaces and `get_it` for wiring.
- **State management:** Riverpod (closes a portfolio gap identified earlier) — pending approval.
- **Routing:** `go_router` (required for notification deep links to `/chat/:conversationId`).
- **Local cache:** Firestore offline persistence plus Drift (SQLite) for the outbox, media upload
  queue and search index.
- **Auth:** Firebase Auth with email/password and Google sign-in; a unique `username` claimed
  through a transactional `usernames/{name}` document.

## 6. Owner decisions (approved 2026-12-13)

| Decision | Outcome |
|----------|---------|
| Backend | Firebase on the Blaze plan (billing account to be linked by the owner). |
| State management | Riverpod. |
| Application ID | `com.khaledshahien.chat` (Android `applicationId`/`namespace`, iOS bundle ID). |
| Authentication | New Firebase Auth system (none existed). |
| Version control | Local git, one commit per phase, work on `feat/realtime-chat-foundation`; nothing pushed. |
