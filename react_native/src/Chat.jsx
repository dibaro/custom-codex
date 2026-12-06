import { LoadingMark } from "./BrandMark";
import React, { useEffect, useRef, useState } from "react";
import { FlatList, Platform, useWindowDimensions, View } from "react-native";
import { Button, Field, Label, Row, Sheet, useColors } from "./ui";
import { listenForImagePaste } from "./connection";
import useChatScroll from "./useChatScroll";
import NewChat from "./NewChat";
import { AttachmentPicker, AttachmentStrip, ConversationOptions, ToolButton } from "./ComposerTools";
import { Message, Request } from "./messages";

function MessageSeparator() {
  return <View style={{ height: 10 }} />;
}

export default function Chat({ s, act, showPreview, request, report }) {
  const c = useColors(),
    [draft, D] = useState(s.draft),
    [menu, M] = useState(""),
    [picking, P] = useState(false);
  const input = useRef(null);
  const [edit, setEdit] = useState(null);
  const editBusy = useRef(false);
  async function resend() {
    if (editBusy.current || !s.canSend) return;
    editBusy.current = true;
    setEdit({ ...edit, busy: true, error: "" });
    try {
      await request("editMessage", scoped({ item: edit.id, text: edit.text, removed: edit.removed }));
      setEdit(null);
    } catch (error) {
      setEdit({ ...edit, busy: false, error: error.message });
    } finally {
      editBusy.current = false;
    }
  }
  const lastVersion = useRef(s.composerVersion);
  const { displayedEntries, scrollProps, showLatest, jumpToLatest } = useChatScroll(s.entries);
  useEffect(() => {
    if (lastVersion.current !== s.composerVersion) {
      lastVersion.current = s.composerVersion;
      D(s.draft);
    }
  }, [s.composerVersion, s.draft]);
  function write(text) {
    D(text);
    act("draft", { text });
  }
  const scoped = (params) => ({ _thread: s.selected?.id || "", ...params });
  const chatAct = (op, p = {}) => act(op, scoped(p));
  const { width, fontScale } = useWindowDimensions();
  const compact = width < 600 || fontScale > 1.4;
  const modelOptions = s.models.map(m => [m.id || m.model, m.displayName || m.model || m.id]);
  const modelLabel = s.model && (modelOptions.find(([id]) => id === s.model)?.[1] || s.model);
  const effortLabel = s.effort && s.effort[0].toUpperCase() + s.effort.slice(1) + " reasoning";
  const selection = [modelLabel, effortLabel].filter(Boolean).join(" · ");
  const newChat =
    !s.selected &&
    !s.entries.length &&
    !s.reading &&
    !s.sending &&
    !s.active &&
    !s.older &&
    !s.pending.length &&
    !s.queue.length &&
    !s.uncertain &&
    !s.chatError;
  const attaching = useRef(false);
  async function attach(source, files) {
    M("");
    if (attaching.current || s.uploading || s.sending) {
      report("Wait for the current attachment or message to finish.");
      return;
    }
    attaching.current = true;
    P(true);
    try {
      const params = scoped({ projectId: s.projectId });
      if (files) await request("pickedFiles", { ...params, files });
      else await request("pick", { ...params, source });
    } catch (e) {
      report(e.message);
    } finally {
      attaching.current = false;
      P(false);
    }
  }
  const onPaste = useRef(null);
  onPaste.current = (files) => attach("clipboard", files);
  useEffect(
    () => listenForImagePaste(input.current, (files) => onPaste.current(files)),
    [newChat, s.selected?.archived],
  );
  const submitting = useRef(false);
  const canSubmit = (text) =>
    !attaching.current && !picking && !s.uploading && !s.sending &&
    (s.canSend || s.canQueue) && (!!text.trim() || s.attachments.length > 0);

  async function submit(text) {
    if (submitting.current || !canSubmit(text)) return;
    submitting.current = true;
    try {
      await chatAct("send", { text });
    } finally {
      submitting.current = false;
    }
  }

  function webKeyPress(event) {
    const key = event.nativeEvent;
    if (key.key !== "Enter" || key.isComposing || key.keyCode === 229 ||
        key.altKey || key.metaKey || key.shiftKey) return;
    event.preventDefault();
    if (key.repeat) return;
    const field = event.target;
    if (key.ctrlKey) {
      field.setRangeText("\n", field.selectionStart, field.selectionEnd, "end");
      write(field.value);
    } else {
      submit(field.value);
    }
  }

  const [composerHeight, setComposerHeight] = useState(0);
  const inset = s.selected?.archived ? 0 : composerHeight;
  const inline = !newChat && width >= 1100 && !compact;
  const composer = (
    <View testID="composer-card" style={{
      alignSelf: "center", width: "100%", maxWidth: 760, backgroundColor: c.surface,
      borderRadius: compact ? 17 : 27, paddingHorizontal: compact ? 10 : 14, paddingVertical: newChat ? 9 : 5, gap: 5,
      ...(Platform.OS === "web" ? { boxShadow: "0 2px 12px rgba(0,0,0,0.10)" } : { elevation: 3 }),
    }}>
      {s.attachments.length > 0 && <AttachmentStrip files={s.attachments} preview={showPreview}
        remove={index => chatAct("removeAttachment", { index })} />}
      <View style={{ flexDirection: inline ? "row" : "column", alignItems: inline ? "center" : "stretch", gap: 5 }}>
        <View style={{ flexDirection: newChat ? "column" : "row", alignItems: newChat ? "stretch" : "center", ...(inline && { flex: 1, minWidth: 0 }) }}>
          <Field
            multiline
            ref={input}
            nativeID="chat-composer"
            enterKeyHint="send"
            {...(Platform.OS === "web"
              ? { onKeyPress: webKeyPress, ...(!newChat && { rows: 1 }) }
              : {
                  submitBehavior: "submit",
                  onSubmitEditing: (event) => submit(event.nativeEvent.text),
                })}
            label="Message Codex"
            placeholder={
              newChat
                ? s.mode === "chat"
                  ? "Ask anything…"
                  : "Describe a task or ask a question…"
                : "Message Codex"
            }
            value={draft}
            editable={!s.sending}
            onChangeText={write}
            style={{
              maxHeight: 125,
              backgroundColor: "transparent",
              borderWidth: 0,
              ...(Platform.OS === "web" && { outlineStyle: "none" }),
              minHeight: newChat ? 66 : 44, paddingHorizontal: 8,
              ...(!newChat && { flex: 1, minWidth: 0 }),
              ...(!newChat && Platform.OS === "web" && { fieldSizing: "content" }),
            }}
          />
          {s.active && (
            <Row style={{ justifyContent: "flex-end", gap: 0 }}>
              <Button quiet style={{ minHeight: 44, paddingHorizontal: 8 }} loading={s.stopping} disabled={s.stopping || !s.connected} onPress={() => chatAct("stop")}>Stop</Button>
              {s.canSteer && <Button quiet style={{ minHeight: 44, paddingHorizontal: 8 }} disabled={picking || s.uploading || (!draft.trim() && !s.attachments.length)}
                onPress={() => chatAct("send", { text: draft, steer: true })}>Steer</Button>}
            </Row>
          )}
        </View>
        <View style={{ flexDirection: "row", alignItems: "center", gap: 7, ...(inline && { maxWidth: "49%" }) }}>
          <ToolButton icon="plus" title={newChat && !compact ? "Attach" : undefined} label="Attach a file"
            busy={picking || s.uploading} disabled={picking || s.sending || s.uploading} onPress={() => M("attach")} />
          <View style={{ ...(inline ? { flexShrink: 1 } : { flex: 1 }), minWidth: 0, alignItems: "flex-start" }}>
            <ToolButton icon="options" title={selection || "Options"} label="Options" flexible onPress={() => M("options")} />
          </View>
          <ToolButton icon="up" title={s.canQueue ? "Queue" : undefined} primary busy={s.sending}
            label={s.canQueue ? "Queue" : "Send"} disabled={!canSubmit(draft)} onPress={() => submit(draft)} />
        </View>
      </View>
    </View>
  );
  return (
    <View style={{ flex: 1 }}>
      {newChat ? (
        <NewChat
          mode={s.mode}
          onChoose={(prompt) => {
            write(prompt);
            if (Platform.OS === "web") input.current?.focus({ preventScroll: true });
            else input.current?.focus();
          }}
        >
          {composer}
        </NewChat>
      ) : (
          <View style={{ flex: 1 }}>
            <FlatList
              {...scrollProps}
              // History is paged by the session. Keep its loaded rows measured:
              // a tall reply is a poor height estimate for adjacent command rows.
              initialNumToRender={Math.max(1, displayedEntries.length)}
              data={displayedEntries}
              keyExtractor={(e) => e.id}
              removeClippedSubviews={false}
              keyboardShouldPersistTaps="always"
              ItemSeparatorComponent={MessageSeparator}
              contentContainerStyle={{ width: "100%", maxWidth: 800, alignSelf: "center",
                paddingHorizontal: compact ? 18 : 30, paddingTop: 18, paddingBottom: 14 + inset, flexGrow: 1 }}
              ListHeaderComponent={
                <>
                  {s.older && (
                    <Button
                      disabled={s.reading}
                      onPress={() => chatAct("older")}
                    >
                      Load earlier messages
                    </Button>
                  )}
                  {s.reading && !s.entries.length && (
                    <LoadingMark label="Loading conversation" />
                  )}
                </>
              }
              renderItem={({ item }) => (
                <Message
                  entry={item}
                  threadId={s.selected?.id}
                  act={chatAct}
                  preview={showPreview}
                  edit={s.selected && !s.selected.archived ? e => setEdit({
                    id: e.id, text: e.text, files: e.editAttachments || [], removed: [],
                  }) : null}
                  canAnswer={
                    s.connected &&
                    !s.uncertain &&
                    !s.sending &&
                    !s.reading &&
                    !s.pending.length &&
                    !s.selected?.archived
                  }
                />
              )}
              ListFooterComponent={
                <View style={{ gap: 7 }}>
                  {s.connected && s.active && !s.sending && !s.reading && !s.stopping &&
                    !s.uncertain && !s.chatError && !s.pending.length &&
                    !s.entries.some(e => e.type === "agentMessage" && e.streaming) && (
                      <LoadingMark label="Waiting for Codex" style={{ alignSelf: "flex-start", marginVertical: 8 }} />
                    )}
                  {s.pending.map((r) => (
                    <Request
                      key={r.requestId}
                      request={r}
                      act={chatAct}
                      connected={s.connected}
                    />
                  ))}
                  {s.queue.map((q) => (
                    <View key={q.id}>
                      {q.inFlight && <LoadingMark size={20} label="Sending queued message" />}
                      <Label>
                        {q.state} · {q.text}
                      </Label>
                      {!!q.detail && <Label variant="muted">{q.detail}</Label>}
                      <Row>
                        {q.state !== "waiting" && (
                          <Button
                            disabled={q.inFlight}
                            onPress={() =>
                              chatAct("queue", { id: q.id, retry: true })
                            }
                          >
                            Retry
                          </Button>
                        )}
                        <Button
                          disabled={q.inFlight}
                          onPress={() => chatAct("queue", { id: q.id })}
                        >
                          Remove
                        </Button>
                      </Row>
                    </View>
                  ))}
                  {!!s.chatError && <Label variant="error">{s.chatError}</Label>}
                  {s.uncertain && (
                    <Button onPress={() => chatAct("ack")}>
                      I checked the chat history
                    </Button>
                  )}
                </View>
              }
            />
            <View pointerEvents="box-none" style={{ position: "absolute", left: 0, right: 0, bottom: 0 }}>
              {showLatest && (inset > 0 || s.selected?.archived) && (
                <Button onPress={jumpToLatest} style={{ alignSelf: "flex-end", marginEnd: 12, marginBottom: 8 }}>
                  Latest message ↓
                </Button>
              )}
              {!s.selected?.archived && (
                <View pointerEvents="box-none" onLayout={e => setComposerHeight(e.nativeEvent.layout.height)}
                  style={{ paddingHorizontal: compact ? 8 : 20, paddingBottom: compact ? 8 : 12 }}>
                  {composer}
                </View>
              )}
            </View>
          </View>
      )}
      {edit && (
        <Sheet title="Edit message" close={() => { if (!editBusy.current) setEdit(null); }}>
          <Label variant="muted">Your revision starts a separate chat with the history before this message.</Label>
          <Field label="Edited message" multiline value={edit.text} editable={!edit.busy}
            onChangeText={text => setEdit({ ...edit, text })}
            style={{ minHeight: 88, maxHeight: 220 }} />
          {edit.files.filter(f => !edit.removed.includes(f.index)).map(f => (
            <Row key={f.index}>
              <Label>{f.name}</Label>
              <Button quiet disabled={edit.busy} label={"Remove " + f.name}
                onPress={() => setEdit({ ...edit, removed: [...edit.removed, f.index] })}>Remove</Button>
            </Row>
          ))}
          {!!edit.error && <Label variant="error">{edit.error}</Label>}
          {s.active && <Button disabled={s.stopping || !s.connected} onPress={() => chatAct("stop")}>Stop work</Button>}
          <Row>
            <Button disabled={edit.busy} onPress={() => setEdit(null)}>Cancel</Button>
            <Button primary loading={edit.busy} disabled={edit.busy || !s.canSend ||
              (!edit.text.trim() && edit.removed.length === edit.files.length)} onPress={resend}>
              Save &amp; resend
            </Button>
          </Row>
        </Sheet>
      )}
      {menu === "options" && <ConversationOptions s={s} models={modelOptions} apply={chatAct} close={() => M("")} />}
      {menu === "attach" && <AttachmentPicker close={() => M("")} choose={attach}
        maxBytes={s.capabilities.maxUploadBytes ?? 20 * 1024 * 1024} />}
    </View>
  );
}
