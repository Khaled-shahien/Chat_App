<div align="center">

# Chat

### Real-time messaging with Flutter, Firebase and Supabase

Chat is a one-to-one and group messaging app with live delivery and read
receipts, presence, typing indicators, media, voice notes and push
notifications, in Arabic and English. It runs entirely on free tiers (Firebase Spark and Supabase
Free), and the security rules enforce every write.

[![Quality Checks](https://github.com/Khaled-shahien/Chat_App/actions/workflows/flutter-quality.yml/badge.svg?branch=main)](https://github.com/Khaled-shahien/Chat_App/actions/workflows/flutter-quality.yml)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=flat-square&logo=dart&logoColor=white)
![Riverpod](https://img.shields.io/badge/State-Riverpod%203-00B4AB?style=flat-square)
![Firebase](https://img.shields.io/badge/Firebase-Spark-FFCA28?style=flat-square&logo=firebase&logoColor=black)
![Supabase](https://img.shields.io/badge/Supabase-Edge%20Functions-3FCF8E?style=flat-square&logo=supabase&logoColor=white)

</div>

Chat is a messaging client built around one constraint: no paid plan and no
payment method on any service (see
[ADR-001](docs/REALTIME_CHAT_ARCHITECTURE.md)). Firebase Spark has no Cloud
Functions and no Storage bucket for new projects, so the clients write to
Firestore directly, and the security rules check every write, including
multi-document batches. Media storage and the trusted push sender run on
Supabase Edge Functions, which verify the caller's Firebase ID token and
conversation membership before they do anything.

The project shows how a chat app can keep strict authorization, offline
behaviour and a clear feature-first structure without any server code of its
own beyond three small Edge Functions.

## Screenshots

Captured from the app running on an Android emulator (profile build) against
the local backend in [`tests/local`](tests/local/README.md). The people and
chats are its example data. No real conversations are shown.

| Chats | Direct chat | Group chat | Arabic |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-chats.png" width="200" alt="Chat list with unread counts, a pinned chat and a draft"> | <img src="docs/screenshots/02-direct-chat.png" width="200" alt="Direct chat with a quoted reply, a reaction, a photo and read ticks"> | <img src="docs/screenshots/03-group-chat.png" width="200" alt="Group chat with sender names, a shared location and the list for mentioning someone"> | <img src="docs/screenshots/04-arabic.png" width="200" alt="The same group chat in Arabic, laid out from right to left"> |

| Message actions | Group info | Dark theme | Settings |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/05-message-actions.png" width="200" alt="Long-press sheet with quick reactions, reply, copy, forward, star, pin and delete"> | <img src="docs/screenshots/06-group-info.png" width="200" alt="Group info with members, roles and an invite link"> | <img src="docs/screenshots/07-dark.png" width="200" alt="A direct chat in the dark theme"> | <img src="docs/screenshots/08-settings.png" width="200" alt="Settings for theme, language, notifications, privacy and signing out"> |

## Features

### Messaging

- Email and password sign-up with a unique username, profile name, bio and photo
- Direct chats (find people by username or name, or pick someone you already
  chat with) and groups
- Text, photos (up to 10 at once, resized on device), voice notes with a
  waveform, documents and one-off locations
- Replies with the quoted author, swipe to reply, and tap a quote to jump to the original
- Reactions, editing (15 minutes), delete for everyone (1 hour) and delete for me
- Forwarding, starred messages, up to 3 pinned messages per chat and search inside a chat
- Drafts: what you started to write is still there after leaving the chat or
  closing the app, and shows in the chat list
- A button back to the newest message, with the number of new ones
- Pin, archive, mute (8 hours, 1 week or always), mark unread and clear chat
- Paged history and an offline cache. Messages written offline are sent when
  the connection returns

### Groups

- Owner, admin and member roles, with per-group permissions for who may edit
  info and add members
- Add and remove members, promote, demote, hand over ownership and leave
- Mention people with `@`. A mention notifies them even when they muted the
  group
- Group photos, system lines for every membership change, and sender photos
  beside each run of messages
- Invite links with a preview, which can be reset or turned off, and are
  replaced when a member is removed

### Presence, receipts and notifications

- Online status and last seen through Realtime Database `onDisconnect`,
  hidden per user (everyone or nobody) and both ways after a block
- Typing indicators under a per-conversation secret key that only members can read
- Sent, delivered and read ticks with per-member message info. Delivery is
  also recorded from a background push when the app is closed
- Read receipts can be turned off for direct chats
- Push notifications through FCM, with Android channels, notification taps
  that open the chat (deep links) and no notifications from muted chats

- Choose what notifications show: name and message, name only, or neither

### Language, look and accessibility

- Arabic and English, following the phone or chosen in the app. The layout
  mirrors for Arabic, while every message keeps the direction of its own
  language
- Light and dark themes, following the phone or chosen in the app
- Tests check every main screen in both languages for touch target size,
  labels, text contrast and text at twice the size on a small phone

### Safety

- Block and unblock people, and keep a list of blocked people
- Report a person or a single message with a reason
- A deleted account shows as "Deleted account" everywhere

### Security model

- Every Firestore and Realtime Database write is checked by security rules
  (100 emulator tests). Multi-document invariants use batched writes checked
  with `getAfter` and `existsAfter`
- Media sits in a private Supabase bucket. Clients get only short-lived signed
  URLs, and only after the Edge Function has checked their Firebase ID token
  and conversation membership
- The Firebase service account used to send pushes exists only in Supabase
  secrets, never in the app or this repository
- User search returns public profile fields only, never email addresses
- The app does not upload contacts

Messages are protected in transit (TLS) and by access rules. They are **not**
end-to-end encrypted.

## Tech stack

| Area | Technologies |
| --- | --- |
| Application | Flutter, Dart, Material 3 |
| State management | Riverpod 3 |
| Navigation | `go_router` |
| Languages | Arabic and English with `gen-l10n` |
| Auth and data | Firebase Auth, Cloud Firestore (offline cache), Realtime Database (presence and typing) |
| Media and push sending | Supabase Storage and Edge Functions (Deno, TypeScript) |
| Notifications | Firebase Cloud Messaging (HTTP v1), `flutter_local_notifications` |
| Media | `image_picker`, `record`, `just_audio`, `file_picker`, `geolocator` |
| Reliability | Crashlytics, a retry policy for connection errors only |
| Testing | Flutter Test, `@firebase/rules-unit-testing` with the Firebase emulators, Deno test |

## Architecture

```mermaid
flowchart LR
    App["Flutter app<br/>Riverpod + go_router"] -->|"reads and batched writes"| FS["Cloud Firestore<br/>security rules"]
    App -->|"presence and typing"| RTDB["Realtime Database<br/>rules + onDisconnect"]
    App -->|"ID token"| Media["Edge Function<br/>media-url"]
    App -->|"ID token, after commit"| Notify["Edge Function<br/>notify"]
    Media -->|"signed URLs"| Storage["Supabase Storage<br/>private bucket"]
    Media -->|"membership check"| FS
    Notify -->|"re-reads message"| FS
    Notify -->|"FCM HTTP v1"| FCM["Firebase Cloud Messaging"]
    FCM --> App
```

Sending a photo, for example: resize on device, ask `media-url` for an upload
URL, upload the bytes, commit the message batch, then ask `notify` to push it.
A message is written only after its file is stored.

### Project structure

```text
lib/
├── app/            # Bootstrap, router, theme
├── core/           # Backend config, failures, retry policy, shared widgets
├── l10n/           # Arabic and English texts (ARB) and what depends on them
└── features/
    ├── auth/           # Sign-in, sign-up, username claim
    ├── chat/           # Message list, composer, bubbles, message actions
    ├── conversations/  # Chat list, direct chats, read receipts
    ├── groups/         # Group creation, info, members and roles
    ├── invites/        # Invite links
    ├── media/          # Photos, voice notes, documents, locations, uploads
    ├── notifications/  # FCM tokens, foreground display, deep links
    ├── presence/       # Online, last seen, typing
    ├── profile/        # Profile, privacy settings
    ├── safety/         # Block and report
    └── settings/       # Language, theme, what notifications show
supabase/
├── functions/      # media-url, notify, invite-preview (+ shared policies and tests)
└── migrations/     # Tables for notification log and rate limits
tests/rules/        # Firestore and RTDB rules tests, end-to-end scripts
tests/local/        # The whole backend on this computer, with example data
```

Each feature keeps its `domain/`, `data/` and `presentation/` layers apart.
Domain code is plain Dart and unit-tested without Firebase.

## Getting started

### Requirements

- Flutter **3.47.9 stable** (Dart `^3.13.7`; CI uses the same version)
- Android Studio and an Android emulator or device. iOS is not configured yet
- For the rules tests: Node.js 22, Java 21 and the Firebase CLI 15
  (version 16 needs Java 25)
- For the Edge Function tests: Deno 2

### Run the app

```sh
git clone https://github.com/Khaled-shahien/Chat_App.git
cd Chat_App
flutter pub get
flutter run
```

The app connects to the author's development Firebase project. The Firebase
client configuration in `lib/firebase_options_dev.dart` and
`android/app/google-services.json` only identifies that project. It is not a
secret: access is decided by the security rules.

### Run it on your computer only

[`tests/local`](tests/local/README.md) starts the Firebase emulators and the real
Edge Functions with example people and chats, so nothing touches the shared
project:

```sh
firebase emulators:start --only auth,firestore,database
cd tests/local && deno run -A server.ts --seed
flutter run --dart-define=LOCAL_BACKEND=10.0.2.2
```

### Use your own backend

[`docs/REALTIME_CHAT_DEPLOYMENT_GUIDE.md`](docs/REALTIME_CHAT_DEPLOYMENT_GUIDE.md)
describes the development environment. To use your own:

1. Create a Firebase project on the Spark plan. Enable email/password sign-in,
   Firestore and Realtime Database. Then run `flutterfire configure` and set
   the project in `.firebaserc`.
2. Run `firebase deploy --only auth,firestore,database` to deploy the rules
   and indexes.
3. Create a Supabase project on the Free plan. Apply `supabase/migrations`,
   create a private `chat-media` bucket and deploy the functions in
   `supabase/functions`.
4. In the Supabase dashboard, set the `FIREBASE_SERVICE_ACCOUNT` and
   `FIREBASE_PROJECT_ID` secrets.
5. Point `lib/core/backend_config.dart` at your functions URL.

Never commit a service-account key; `.gitignore` blocks
`*service-account*.json`.

## Testing

| Suite | Tests | Command |
| --- | --- | --- |
| App unit and widget tests | 268 | `flutter test` |
| Firestore and RTDB security rules (emulators) | 100 | `cd tests/rules && npm ci && npm test` |
| Edge Function policies | 11 | `cd supabase/functions && deno test -A _shared/policy.test.ts` |

All of these pass, last verified on 2026-12-26. Each feature was also checked
live on an Android emulator against the development project, with scripted
bot users on the other side (`tests/rules/bots.e2e.mjs`). Those checks are
recorded in
[`docs/REALTIME_CHAT_TESTING_REPORT.md`](docs/REALTIME_CHAT_TESTING_REPORT.md).

The [Quality Checks](https://github.com/Khaled-shahien/Chat_App/actions/workflows/flutter-quality.yml)
workflow runs formatting, `flutter analyze --fatal-infos`, the app tests, the
rules tests on the emulators, the Deno tests and an Android release build.

## Engineering challenges

- Enforcing multi-document invariants, such as a message and its chat
  preview or a membership change and its system line, with security rules
  alone, because there is no server
- Counting unread messages without stored counters: a `count()` aggregation
  runs only for chats with newer activity
- Keeping presence correct after crashes and hiding it both ways after a block
- Issuing media access only to members, through signed URLs from a function
  that verifies Firebase tokens
- Sending pushes without a server trigger, idempotently per message, while
  respecting mutes and preview privacy
- Showing Arabic and English in one conversation: the app mirrors, but each
  message, username and coordinate keeps its own direction
- Turning off read receipts without leaking read times, while unread counts
  still work

## Project status

Design and progress are documented in [`docs/`](docs/):
[architecture](docs/REALTIME_CHAT_ARCHITECTURE.md),
[database schema](docs/REALTIME_CHAT_DATABASE_SCHEMA.md),
[security review](docs/REALTIME_CHAT_SECURITY_REVIEW.md),
[technical audit](docs/REALTIME_CHAT_TECHNICAL_AUDIT.md),
[roadmap](docs/REALTIME_CHAT_IMPLEMENTATION_ROADMAP.md),
[testing report](docs/REALTIME_CHAT_TESTING_REPORT.md) and
[deployment guide](docs/REALTIME_CHAT_DEPLOYMENT_GUIDE.md).

Next steps:

- iOS setup (APNs), Google sign-in and a separate production project with App
  Check enforced
- A "my contacts" privacy option, rate limits and image thumbnails
- Cleanup of orphaned media files

No store release, APK or hosted demo is claimed at this time.

## License

Released under the [MIT License](LICENSE).

## Maintainer

Built and maintained by [Khaled Shahien](https://github.com/Khaled-shahien).
For Flutter roles, project collaboration, or code-review enquiries:

- [GitHub](https://github.com/Khaled-shahien)
- [LinkedIn](https://www.linkedin.com/in/khaled-shahien/)
