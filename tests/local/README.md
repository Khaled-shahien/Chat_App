# Local backend

Runs the app without the shared development project: the Firebase emulators
(Auth, Firestore and Realtime Database, with the rules of this repository) and
the three real Edge Functions, with a folder in place of the media bucket.
Pushes are printed instead of sent, and nothing leaves the computer.

Needs the Firebase CLI 15 (Java 21) and Deno 2.

```sh
# 1. In the repository root
firebase emulators:start --only auth,firestore,database

# 2. In tests/local; --seed fills in example people and chats, --many adds 70 groups
deno run -A server.ts --seed

# 3. The app on an Android emulator (debug or profile; release ignores the setting)
flutter run --dart-define=LOCAL_BACKEND=10.0.2.2
```

Sign in as `mona@example.test` (or `sara`, `omar`, `layla`, `youssef`) with the
password in `seed.ts`. These accounts exist only in the emulator.

On another device, set both `LOCAL_BACKEND` and the server's `LOCAL_HOST`
environment variable to this computer's address in the network.
