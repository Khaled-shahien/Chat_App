# Real-Time Chat — Deployment Guide

_Living document. Zero-cost stack (ADR-001). Steps the owner must do are marked **[Owner]**._

## Environments

| Env | Services | Purpose |
|-----|----------|---------|
| local | Firebase emulators (Auth, Firestore, RTDB); Supabase local (optional) | development and automated tests |
| dev | Firebase `khaledshahien-chat-dev` (Spark) + Supabase Free project | device testing, push testing |
| prod | Not created. Will mirror dev on free tiers when needed | release |

## Current state of `khaledshahien-chat-dev` (Spark, no billing)

- [x] Project created; Android and iOS apps registered (`com.khaledshahien.chat`).
- [x] APIs enabled: Firestore, RTDB, Identity Toolkit, FCM, App Check, Firebase Rules.
- [x] Firestore (europe-west1) and Realtime Database (europe-west1) created.
- [x] Email/password sign-in enabled (`firebase deploy --only auth`).
- [x] Firestore rules + indexes and RTDB rules deployed.
- [ ] Google sign-in (needs OAuth support email + SHA fingerprints).
- [ ] App Check providers registered (Play Integrity; App Attest needs Apple account).

## Supabase (free)

1. **[Owner]** Sign up at https://supabase.com (GitHub sign-in works, no card).
2. **[Owner]** Account › Access Tokens › generate a token; give it to the agent, or run
   `npx supabase login` yourself.
3. Agent: create project (region closest to Egypt), private bucket `chat-media`, deploy Edge
   Functions `media-url` and `notify`, set secrets `FIREBASE_PROJECT_ID`,
   `FIREBASE_SERVICE_ACCOUNT` (JSON).
4. Free projects pause after ~1 week without traffic: resume from the Supabase dashboard.

## Service account for FCM (B3)

A Firebase service account key is required to call FCM HTTP v1 and Firestore REST from Supabase.
It is created once, stored **only** as a Supabase secret, never committed and never shipped in the
app. Creating it needs the owner's approval.

## iOS push

**[Owner]** Requires a paid Apple Developer account for an APNs key, which conflicts with the
zero-cost constraint. iOS push is therefore out of scope; Android push is the target.

## Commands

```
firebase deploy --only auth,firestore,database
cd tests/rules && npm test          # needs JDK 21 on PATH (see roadmap environment notes)
```

## Release checklist (Phase 13)

- [ ] Rules and indexes deployed and tested against emulator.
- [ ] App Check in enforce mode.
- [x] `INTERNET` permission in main manifest.
- [ ] Release signing configured; keystore outside the repo.
- [ ] Crashlytics receiving events from a release build.
- [ ] Push verified on a physical Android device: foreground, background, terminated.
- [ ] Backup: Spark has no managed export; a manual `firestore export` script via the emulator-free
      REST API is documented before release.
