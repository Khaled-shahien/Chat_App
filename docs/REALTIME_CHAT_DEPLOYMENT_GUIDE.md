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
- [x] Hosting (`hosting/public`, site `khaledshahien-chat-dev.web.app`): invite-link page
  `/join/<code>` and `/.well-known/assetlinks.json` for Android App Links (debug key SHA-256
  only; add the release key before shipping). `firebase deploy --only hosting --project dev`.
- [ ] Google sign-in (needs OAuth support email + SHA fingerprints).
- [ ] App Check providers registered (Play Integrity; App Attest needs Apple account).

## Supabase (free) — done 2026-12-13

- Project `chat-dev`, ref `rgsqetlqpqfcnjpjiqzm`, region eu-west-1, org FreeComp (Free plan).
- Private bucket `chat-media`; tables `notification_log`, `rate_limits` (RLS on, service role only).
- Edge Functions deployed: `https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1/media-url` and `/notify`.
  `media-url` actions: `upload`, `download`, `delete` and `forward` (redeployed 2026-12-16 for upload retry; 2026-12-14
  for forwarding; the app's Forward needs this version). Later also `group-photo`,
  `profile-photo` and their cleanups. `invite-preview` (2026-12-14) shows a group to someone
  holding its current invite code.
- Secrets: `FIREBASE_SERVICE_ACCOUNT` (Admin SDK key `8b5bc451…`), `FIREBASE_PROJECT_ID`.
  To rotate: create a new key in Google Cloud › IAM › Service accounts, update the secret, then
  delete the old key.
- Free projects pause after ~1 week without traffic: resume from the Supabase dashboard.

Redeploy:
```
$env:SUPABASE_ACCESS_TOKEN = Get-Content "$env:USERPROFILE\.config\chat-dev\supabase_token"
npx supabase functions deploy media-url notify invite-preview --remote=rgsqetlqpqfcnjpjiqzm --use-api
```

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
- [ ] App Check in enforce mode. The app does not activate App Check yet: add
      `firebase_app_check` and activate it before enforcing, or every request is refused.
- [x] `INTERNET` permission in main manifest.
- [ ] Release signing configured; keystore outside the repo.
- [ ] Crashlytics receiving events from a release build.
- [ ] Push verified on a physical Android device: foreground, background, terminated.
- [ ] Backup: Spark has no managed export; a manual `firestore export` script via the emulator-free
      REST API is documented before release.
