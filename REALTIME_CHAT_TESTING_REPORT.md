# Real-Time Chat — Testing Report

_No chat code exists yet, so no chat tests have been run. This file records results as phases
complete; nothing is reported as passing until it has actually run._

## Planned test layers

| Layer | Tooling | Runs where |
|-------|---------|-----------|
| Unit | `flutter_test`, fakes for repositories | CI + local |
| Widget / golden | `flutter_test` | CI + local |
| Security rules | `@firebase/rules-unit-testing` against emulators | CI + local |
| Cloud Functions | `firebase-functions-test` + emulators | CI + local |
| Integration | `integration_test` against emulators, two signed-in users | local device/emulator |
| Push | Manual on a physical device (FCM cannot be fully emulated) | manual, documented |

## Results log

| Date | Phase | Suite | Result |
|------|-------|-------|--------|
| — | — | — | none yet |
