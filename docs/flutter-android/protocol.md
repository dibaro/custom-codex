# Flutter Android and web protocol

The Android client uses HTTPS and WSS on the configured host. Authenticated requests and the WebSocket upgrade carry `Authorization: Bearer <token>`.

## Proposed browser session

Serve Flutter web and the bridge at one configured HTTPS origin. The current bridge rejects browser-origin login requests and authenticates Android WebSockets with a bearer header. A browser WebSocket cannot set that header, so milestone 1 includes a bridge change.

- Add a browser login route that runs the same account checks, identity binding and rate limits as Android login. Return the account and expiry, and set a host-only session cookie with `Secure`, `HttpOnly`, `SameSite=Strict` and `Path=/`. Keep the token out of JSON, URLs and browser storage.
- Authenticate same-origin HTTP and WSS with that cookie. Require the exact configured Origin for cookie-authenticated mutations, browser login, and WebSocket upgrades. Support ordinary same-origin read requests that omit Origin. Preserve native bearer authentication and apply the same expiry, revocation and tenant checks to both transports.
- On browser logout, revoke the session and expire its cookie. Verify a revoked socket loses access, a foreign origin is rejected, and an Android bearer client can still connect.
- Use the browser file picker and download UI for files. Keep account-bound drafts and queues in IndexedDB. Serve web assets separately from authenticated API responses so static caching cannot retain private replies.

## Existing Android and shared wire contracts

| Operation | Wire contract and client behavior |
|---|---|
| Android sign-in | POST `/v1/login` (registration uses `/v1/signup`) with JSON `{username,password}` and header `X-Codex-Account-Identity: 2`. Require a 43-character `token` and a future millisecond `expiresAt`. GET `/v1/host` before storing the session. Bind endpoint and returned username to `user.id` when present. Clear old account data on ID change or first binding of a recreated account (`accountIdentityVersion=2`). Store the token encrypted. POST `/v1/logout` to revoke it. |
| Connect | Open `/v1/rpc`. Requests carry `{id,method,params}`. Match numeric IDs to `result` or `error`. Call `initialize`, send the id-less `initialized` notification, then call `bridge/subscribe` with `{epoch,sequence,loadCommandOutput}`. When suppressing output, negotiate `bridge/commandOutput` before subscribing. |
| Replay | Start with empty epoch and sequence zero. Subscription returns `pendingRequests`, `epoch`, `sequence` and `replayGap`. The broker sends retained events **after** the reply. Preserve the delivered cursor during replay and deduplicate `{type:"event",epoch,sequence,message}` by epoch and sequence. A gap or epoch change requires rebasing on `GET /v1/snapshot` and refreshing selected history. |
| Projects and chats | GET `/v1/projects` for projects and assignments. Page `/v1/history` by `archived`, `searchTerm` and `cursor` using `nextCursor`. Merge live `thread/list` summaries by ID. To create a project chat, call `thread/start` with project cwd and `historyMode:"legacy"`, then `thread/metadata/update` with thread and project IDs. Open with `thread/read(includeTurns:false)`. Paginated history uses `thread/turns/list`. Legacy history uses `thread/read(includeTurns:true)`. |
| Model picker | Call `model/list` and use the returned IDs, display names and supported reasoning efforts. Pass the selected ID on Send. |
| Send and stop | Read live status, resume unloaded threads, and queue ordinary sends during active turns. Call `turn/start` with `threadId,input,mobileMode,accessMode` and optional `model,effort`. Stop with `turn/interrupt {threadId,turnId}`. |
| Questions | For blocking `item/tool/requestUserInput`, send `bridge/respond {requestId,result:{answers:{questionId:{answers:[answer]}}}}`. For async agent questions, verify current history and send question/answer text via `turn/steer` with matching `expectedTurnId`, or `turn/start` when idle. |
| Files | POST raw bytes to `/v1/attachments` with MIME type and percent-encoded `X-File-Name`. Include returned input in the turn. POST `{threadId,itemId,turnId,source}` to `/v1/chat-file` for private reply artifacts. Fetch public HTTPS images without credentials or redirects. |
| Recovery | Use 20-second open and 30-second RPC deadlines. Reconnect after 1, 2, 4, 8, 16, then 30 seconds. Reset backoff after subscription. HTTP 401 on authenticated calls or WebSocket close 1008 requires sign-in. Reconcile ambiguous sends against history before user-directed retry. |

See the [Android client](../../app/src/main/java/dev/nulltogeek/codexremote/) (`RpcClient.kt`, `RemoteViewModel.kt`, `TurnControls.kt`, `ThreadHistory.kt`, `InteractiveQuestions.kt`), the [HTTP routes](../../bridge/host.mjs) and the [RPC broker](../../bridge/broker.mjs).
