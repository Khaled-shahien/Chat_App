# Real-Time Chat — Database Schema

> **Free-tier revision (ADR-001).** Changes from the sections below:
> - Removed: `presence/*` (Firestore mirror), `userConversations/*`, `rateLimits/*`,
>   `users/{uid}/blocked/*`, `users/{uid}.email`, `users/{uid}.lastSentAt`, member `unreadCount`,
>   Cloud Storage paths.
> - `blocks/{blocker}_{blocked}`: `blocker`, `blocked`, `createdAt` — written by the blocker.
> - `conversations/{cid}`: adds `typingKey` (random, ≥22 chars) and, for groups,
>   `lastMembershipChange {action: add|remove, uid, by, at}`. `permissions` keys: `send`,
>   `addMembers`, `editInfo` (`all`|`admins`).
> - `conversations/{cid}/members/{uid}`: adds `uid` (for the collection-group query) and `addedBy`.
> - Messages: delete for everyone removes `text`, `attachments`, `location`, `mentions` in the same write.
> - RTDB: `/privacy/{uid} {online, lastSeen}`, `/status/{uid}/sessions/{sid}`, `/lastSeen/{uid}`,
  `/blocks/{blocker}/{blocked}: true` (client mirror of Firestore blocks, hides presence both ways),
>   `/typing/{typingKey}/{uid}` (see `database.rules.json`).
> - Media: Supabase Storage private bucket `chat-media`, object path `{cid}/{messageId}/{file}`;
>   metadata in the Firestore message `attachments[].storagePath`.
> - Indexes: `conversations (memberIds CONTAINS, lastActivityAt DESC)`; collection-group
>   single-field index on `members.uid`.

_Phase 2 · Firestore unless marked RTDB or Drift._ Timestamps are server timestamps unless noted.

## Firestore

### `users/{uid}` — private to owner
| Field | Type | Notes |
|-------|------|-------|
| email | string | never exposed to others |
| createdAt | timestamp | |
| settings | map | `readReceipts: bool`, `onlineVisibility`, `lastSeenVisibility` (`everyone`/`contacts`/`nobody`), `notificationPreview` (`full`/`senderOnly`/`generic`), `sounds: bool`, `haptics: bool` |
| lastSentAt | timestamp | rate-limit anchor, rule-checked |

### `users/{uid}/devices/{deviceId}` — owner + functions
`fcmToken`, `platform`, `appVersion`, `locale` (language of the notification text), `updatedAt`.
`activeConversationId` is no longer used; the app writes null to clear what older versions left.

### `users/{uid}/blocked/{blockedUid}` — owner only
`createdAt`. Functions mirror into `blocks/{pairId}` so rules can check either direction.

### `blocks/{uidA_uidB}` — function-written, readable by the two users
Sorted pair id. `blockedBy: [uid]`.

### `profiles/{uid}` — public
`displayName`, `username`, `usernameLower`, `searchName` (lowercased), `photoUrl` (unused), `photoPath` (optional: `profiles/{uid}/{uuid}.{jpg,png,webp}` in the private `chat-media` bucket, uploaded via `media-url` `profile-photo`; the rules accept only the owner's own folder), `bio` (optional, ≤140; removed when emptied),
`updatedAt`. The rules require `searchName == displayName.lower()` (2026-12-14) so search
matches the shown name. Only the owner may delete a profile; a missing profile reads as
"Deleted account". Index: `usernameLower` asc, `searchName` asc.

### `presence/{uid}` — function-written mirror of RTDB
`online: bool`, `lastSeenAt`. Readable according to the subject's visibility settings
(rules read `users/{uid}.settings` via a function-maintained `presence/{uid}.visibility`).

### `usernames/{usernameLower}` — claim document
`uid`. Created in a transaction with the profile; enforces uniqueness.

### `conversations/{cid}`
| Field | Type | Notes |
|-------|------|-------|
| type | `direct` \| `group` | |
| directKey | string? | `uidA_uidB` sorted; doc id for direct chats is `d_<directKey>` → no duplicates |
| name, photoUrl, description | string? | groups only |
| photoPath | string? | groups only: `{cid}/photo/{uuid}.{jpg,png,webp}` in the private `chat-media` bucket, uploaded via `media-url` (`group-photo`); set by whoever may edit group info, with a `photo` / `photo_removed` event line. `photoUrl` is unused |
| inviteCode | string? | groups only: the current invite link code (22 letters/digits), with a matching `invites/{code}` doc; set, reset or removed by whoever may add members (added 2026-12-14, user-approved) |
| ownerId | string? | groups only |
| memberIds | string[] | for `array-contains` queries; max 256 for groups |
| permissions | map | `send`, `addMembers`, `editInfo`, `manageAdmins` each `all`/`admins` |
| lastMessage | map | `id`, `senderId`, `type`, `preview` (≤120 chars), `createdAt` |
| lastActivityAt | timestamp | sort key |
| pinnedMessageIds | string[]? | Pinned messages, newest first, ≤3, no duplicates (added 2026-12-14, user-approved). Groups: whoever may edit info; direct chats: either member unless blocked. A new id goes first and must be a message of this chat that is not deleted |
| createdAt, createdBy | | |

Index: `memberIds` array-contains + `lastActivityAt` desc.

### `invites/{code}` — group invite links
`cid`, `createdBy`, `createdAt`. Any signed-in user may `get` one by its code; listing is
denied. Created and deleted in the same batch as the group's `inviteCode`. A join writes
`lastMembershipChange` `{action: 'join', uid, by, at, code}` (uid == by == the joiner), the
member doc (`role: member`, `addedBy` = joiner) and a `join` event line.

### `conversations/{cid}/members/{uid}`
`role` (`owner`/`admin`/`member`), `joinedAt`, `unreadCount` (function-maintained),
`lastReadAt`, `lastReadMessageId`, `lastDeliveredAt`, `mutedUntil?`, `pinned: bool`,
`archived: bool`, `hiddenBefore?` (clear-history / delete-for-me watermark),
`markedUnread: bool`. Per-user list state lives here so one user's actions don't touch others.

### `userConversations/{uid}/items/{cid}` — function-maintained per-user index
Denormalised copy of the conversation summary + that user's member state, so the conversation
list is a single query per user: `orderBy(pinned desc, lastActivityAt desc).limit(50)`.

### `conversations/{cid}/messages/{messageId}` (`messageId` = client UUIDv7)
| Field | Type | Notes |
|-------|------|-------|
| senderId | string | `== auth.uid` |
| type | `text`/`image`/`voice`/`file`/`location`/`system` | |
| text | string? | ≤ 4000 chars |
| attachments | list<map>? | `storagePath`, `mime`, `size`, `width?`, `height?`, `durationMs?`, `waveform?` (≤64 ints), `thumbPath?`, `name?` |
| location | map? | `lat`, `lng`, optional `accuracy` (m); present exactly when `type == 'location'` |
| replyTo | map? | `messageId`, `senderId`, `preview`, `type` (snapshot, survives deletion) |
| searchTokens | string[]? | Word index for search (≤200): normalized words of the text/caption (and a document's name) and their beginnings (2–20 chars); Arabic marks removed and letter variants folded. Written by the sender with the text and on edit, removed on delete for everyone; a sender may add it once to an older message. Index: `searchTokens` array-contains + `createdAt` desc |
| forwarded | bool? | Only `true` is accepted; set on copies made by Forward (files copied by `media-url` into this chat's own folder) |
| mentions | string[]? | uids |
| reactions | map<string,string>? | `{uid: emoji}`, one per member; each member may set or remove only their own key (≤16 UTF-16 units), not on deleted messages, and only if they may post (blocks, group send permission) |
| editedAt | timestamp? | |
| deletedForEveryone | bool | text/attachments cleared by function |
| createdAt | timestamp | server |
| clientCreatedAt | timestamp | device clock, display hint only |
| event | map | Group event lines only (`type: system`): `{action, target}` for add / remove / promote / demote / owner, `{action: 'rename', name}`, `{action: 'photo'}`, `{action: 'photo_removed'}`. Written with the change it records; such a line has only `senderId`, `type`, `event`, `createdAt` |

Indexes: `createdAt` desc (single field, automatic).

### ~~`conversations/{cid}/messages/{mid}/reactions/{uid}`~~ (not used)
Superseded 2026-12-14 by the `reactions` map on the message: the subcollection needed a
listener per message and a Cloud Function for counts, which the free plan does not have. Its
rules stay until removed in a cleanup.

### ~~`conversations/{cid}/pins/{mid}`~~ (not used)
Superseded 2026-12-14 by `pinnedMessageIds` on the conversation.

### `users/{uid}/starred/{cid_mid}` — `conversationId`, `messageId`, `starredAt`
Private to the user. Created only for a chat they are in, with the doc id equal to
`{conversationId}_{messageId}` and `starredAt` = server time; no other fields, no updates;
deleted to unstar. The message is read live from its chat (no copied text).

### `reports/{reportId}` — create-only for reporter, readable by nobody client-side
`reporterId`, `targetUid`, `conversationId?`, `messageId?`, `reason`, `note?`, `createdAt`,
`status`.

### `rateLimits/{uid}` — functions only.

## Realtime Database

```
/status/{uid}/sessions/{sessionId}: { connectedAt, platform }   onDisconnect → remove
/typing/{conversationId}/{uid}: serverTimestamp                  onDisconnect → remove
```
Rules: a user writes only their own node; typing readable by conversation members (checked via a
function-maintained `/members/{cid}/{uid}: true` mirror).

## Cloud Storage

```
avatars/{uid}/{file}                     public read to signed-in users, owner write, ≤ 5 MB images
groups/{cid}/{file}                      members read, admins write, ≤ 5 MB images
chats/{cid}/{messageId}/{file}           members read, sender write, size by type:
                                           image ≤ 15 MB, voice ≤ 10 MB, file ≤ 50 MB
```

## Drift (on-device)

- `outbox(clientMessageId PK, conversationId, payloadJson, status, attempts, lastError, enqueuedAt)`
- `upload_tasks(id PK, clientMessageId, localPath, storagePath, bytesSent, total, status)`
- `messages_fts` (FTS5: `conversationId`, `messageId`, `text`, `createdAt`)

## Retention and deletion

- Read receipts off (direct chats): `users/{uid}/reads/{cid}` {readAt}, owner-only, server time; the
  setting itself is `users/{uid}.settings.readReceipts`.
- Delete for me: `users/{uid}/hiddenMessages/{cid}_{mid}` {conversationId, messageId, hiddenAt}.
  Clear chat: `users/{uid}/cleared/{cid}` {clearedAt}. Both owner-only, server time. (The member
  `hiddenBefore` field is unused: it would be visible to the other members.)
- Delete for everyone: sender sets `deletedForEveryone`; function deletes Storage objects and
  clears content; placeholder remains for ordering and replies.
- Leaving a group removes the member doc; history before leaving remains on the server for others.
- Account deletion: function removes profile, username claim, devices, and anonymises
  `senderId` on messages to `deleted-user`.
- Reports kept 180 days.

## Pagination and cost notes

- Chat list: one query on `userConversations/{uid}/items`, limit 50.
- Message page: 30 docs; only the newest page is live.
- Main cost drivers: message reads per open conversation, group fan-out writes (unread counters
  and `userConversations` items = O(members) per message), Storage egress for media, function
  invocations per message. Large groups are capped at 256 members for this reason.
