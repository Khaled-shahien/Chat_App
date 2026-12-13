# Real-Time Chat — Security Review

_Phase 2 threat model and control plan. Controls are **designed, not yet implemented or tested**;
each row gets a test reference when Phase 9/12 verifies it._

## Trust boundaries

1. Flutter client — untrusted. Every write is validated by rules or functions.
2. Firestore / RTDB / Storage security rules — first enforcement layer.
3. Cloud Functions (Admin SDK) — trusted; sole writer of roles, counters, summaries, presence
   mirror, blocks mirror, notifications.

## Controls

| Threat | Control | Verified by |
|--------|---------|-------------|
| Reading others' conversations | Rules require member doc for conversation, messages, members, pins | tests/rules ✔ |
| Spoofing sender | `request.resource.data.senderId == request.auth.uid` | tests/rules ✔ |
| Editing others' messages | Update allowed only for sender; field allow-list; 15 min window | tests/rules ✔ |
| Escalating group role | `members/*` writes only by callable functions that check caller role | function tests (pending) |
| Posting in admin-only group | Rule reads `permissions.send` and caller role | rules tests (pending) |
| Messaging a blocker | Rule checks `blocks/{pairId}` for direct chats; function rejects group adds | tests/rules ✔ (direct); function pending |
| Media access by non-members | Storage rules read Firestore membership via `firestore.exists` | storage rules tests (pending) |
| Oversized / wrong-type uploads | Storage rules check `size` and `contentType` per path | storage rules tests (pending) |
| Enumerating emails/phones | Only `profiles` is searchable; email lives in owner-only `users/{uid}` | tests/rules ✔ |
| Spam / flooding | Rule-enforced minimum interval via `lastSentAt`; callable rate limits; reports | tests (pending) |
| Forged notifications | FCM sent only from functions; no server keys in the app | code review |
| Stolen FCM tokens | Device docs readable only by owner; tokens removed on sign-out | tests/rules ✔ (read); sign-out cleanup pending |
| Abuse of backend from scripts | App Check enforced in production | deployment checklist |
| Secret leakage | `google-services.json` / `GoogleService-Info.plist` are app identifiers, not secrets; no service-account keys in repo; `.gitignore` covers `*.json` keys under `functions/` | repo scan |
| Sensitive logging | Logger strips message text and tokens; Crashlytics custom keys never include content | code review |
| Lock-screen exposure | Per-user preview setting applied server-side when building the payload | function tests (pending) |

## Encryption statement

Data is encrypted in transit (TLS) and at rest (Google Cloud default encryption).
**The application does not provide end-to-end encryption and must not be described as doing so.**

## Open items

- Decide moderation workflow for `reports` (console review vs admin tool) — Phase 9.
- Penetration-style test with a second account against the emulator — Phase 12.
