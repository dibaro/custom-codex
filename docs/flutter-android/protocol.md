# Flutter Android and web protocol

The Android client uses HTTPS and WSS on the configured host. Authenticated requests and the WebSocket upgrade carry `Authorization: Bearer <token>`.

## Browser session

Set `CODEX_BROWSER_ORIGIN` to the canonical public HTTPS origin, including its non-default port if applicable. Omit the trailing slash. Leaving it unset disables browser sign-in. Serve the web build at this origin and forward its `/v1/` HTTP and WebSocket traffic to the bridge. The client uses relative API paths and connects to `wss://<same host>/v1/rpc`.

- POST `/v1/browser/login` or `/v1/browser/signup` with JSON `{username,password}` and `X-Codex-Account-Identity: 2`. Both use the native account checks and rate limits. The reply contains `{username,user,expiresAt}`, with expiry in Unix milliseconds. The bridge sets a host-only `__Host-codex-session` cookie with `Secure`, `HttpOnly`, `SameSite=Strict`, `Path=/` and an expiry. Use the browser cookie jar for all authenticated requests.
- Verify the signed-in account with `GET /v1/host`, including after refresh. Browser login, cookie-authenticated mutations and WSS upgrades require the exact configured Origin. Same-origin reads can omit Origin. Missing or invalid sessions yield HTTP 401. Revoked or expired sockets close with code 1008.
- POST `/v1/browser/logout` to revoke the session, close its sockets and expire its cookie. Signing in to a new account from the same browser also revokes the cookie session it replaces.
- API replies carry `Cache-Control: no-store`. Keep web asset caching scoped to public assets. Use the browser file picker and download UI for files, and IndexedDB for account-bound drafts and queues when implementing those milestones.

## Existing Android and shared wire contracts

| Operation | Wire contract and client behavior |
|---|---|
| Android sign-in | POST `/v1/login` (registration uses `/v1/signup`) with JSON `{username,password}` and header `X-Codex-Account-Identity: 2`. Require a 43-character `token` and a future millisecond `expiresAt`. GET `/v1/host` before storing the session. Bind endpoint and returned username to `user.id` when present. Clear old account data on ID change or first binding of a recreated account (`accountIdentityVersion=2`). Store the token encrypted. POST `/v1/logout` to revoke it. |
| Connect | Open `/v1/rpc`. Requests carry `{id,method,params}`. Match numeric IDs to `result` or `error`. Call `initialize`, send the id-less `initialized` notification, then call `bridge/subscribe` with `{epoch,sequence,loadCommandOutput}`. When suppressing output, negotiate `bridge/commandOutput` before subscribing. |
| Replay | Start with empty epoch and sequence zero. Subscription returns `pendingRequests`, `epoch`, `sequence` and `replayGap`. The broker sends retained events **after** the reply. Preserve the delivered cursor during replay and deduplicate `{type:"event",epoch,sequence,message}` by epoch and sequence. A gap or epoch change requires rebasing on `GET /v1/snapshot` and refreshing selected history. |
| Projects and chats | GET `/v1/projects` for projects and assignments. Page `/v1/history` by `archived`, `searchTerm` and `cursor` using `nextCursor`. Merge live `thread/list` summaries by ID. Create project chats with `thread/start` using `projectId`, the project working directory and `historyMode:"legacy"`. Move saved chats with `thread/metadata/update`. The browser stores pin preferences per account on the device. Open with `thread/read(includeTurns:false)`. Paginated history uses `thread/turns/list`. Legacy history uses `thread/read(includeTurns:true)`. |
| Model picker | Call `model/list` and use the returned IDs, display names and supported reasoning efforts. Pass the selected ID on Send. |
| Send and stop | Read live status, resume unloaded threads, and queue ordinary sends during active turns. Call `turn/start` with `threadId,input,mobileMode,accessMode` and optional `model,effort`. Stop with `turn/interrupt {threadId,turnId}`. |
| Questions | For blocking `item/tool/requestUserInput`, send `bridge/respond {requestId,result:{answers:{questionId:{answers:[answer]}}}}`. For async agent questions, verify current history and send question/answer text via `turn/steer` with matching `expectedTurnId`, or `turn/start` when idle. |
| Files | POST raw bytes to `/v1/attachments` with MIME type and percent-encoded `X-File-Name`. Include returned input in the turn. POST `{threadId,itemId,turnId,source}` to `/v1/chat-file` for private reply artifacts. Fetch public HTTPS images without credentials or redirects. |
| Recovery | Use 20-second open and 30-second RPC deadlines. Reconnect after 1, 2, 4, 8, 16, then 30 seconds. Reset backoff after subscription. HTTP 401 on authenticated calls or WebSocket close 1008 requires sign-in. Reconcile ambiguous sends against history before user-directed retry. |

See the [Android client](../../app/src/main/java/dev/nulltogeek/codexremote/) (`RpcClient.kt`, `RemoteViewModel.kt`, `TurnControls.kt`, `ThreadHistory.kt`, `InteractiveQuestions.kt`), the [HTTP routes](../../bridge/host.mjs) and the [RPC broker](../../bridge/broker.mjs).
