# Real-Time Chat — Deployment Guide

_Living document. External steps the owner must complete are marked **[Owner]**._

## Environments

| Env | Firebase project | Purpose |
|-----|------------------|---------|
| local | Emulator suite (Auth, Firestore, RTDB, Storage, Functions) | development and automated tests |
| dev | `khaledshahien-chat-dev` (proposed) | device testing, push testing |
| prod | `khaledshahien-chat` (proposed) | release |

Flutter flavors `dev` / `prod` select the matching `firebase_options_*.dart`.

## External setup

1. **[Owner]** Create the Firebase projects (console.firebase.google.com) or approve the agent
   creating them with the Firebase CLI.
2. **[Owner]** Upgrade each project to **Blaze** and link a billing account. Recommended: set a
   budget alert in Google Cloud Billing.
3. Register apps with ID `com.khaledshahien.chat` via `flutterfire configure`
   (generates `lib/firebase_options_*.dart`, `google-services.json`, `GoogleService-Info.plist`).
4. Enable Auth providers: Email/Password, Google. **[Owner]** add the debug and release SHA-1/SHA-256
   fingerprints for Google sign-in (`cd android; ./gradlew signingReport`).
5. Create Firestore (Native mode) and Realtime Database in the same region
   (proposed `europe-west1`, closest supported to Egypt).
6. **[Owner, iOS only]** Apple Developer account → create an APNs Auth Key (.p8) → upload in
   Firebase Console › Project settings › Cloud Messaging. Without it iOS push cannot work.
7. App Check: Play Integrity (Android), App Attest / DeviceCheck (iOS); debug provider for local.
8. Deploy: `firebase deploy --only firestore,database,storage,functions`.

## Release checklist (to be completed in Phase 13)

- [ ] Rules and indexes deployed and tested against emulator.
- [ ] App Check in enforce mode.
- [ ] `INTERNET` permission present in main manifest.
- [ ] Release signing configured; keystore stored outside the repo.
- [ ] Crashlytics receiving events from a release build.
- [ ] Push verified on a physical Android device in foreground, background, terminated.
- [ ] Firestore scheduled export (backup) configured.
