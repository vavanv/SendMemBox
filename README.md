# SendMemBox

SendMemBox is a Windows x64 command-line app that shares project decisions between Codex CLI, Claude Code CLI, and optionally Cline CLI with DeepSeek. It stores notes in local SQLite databases and provides read-only MCP search and lookup. This is a development build.

## Run locally

Use Node.js 24.15 or later in the 24.x series to run the source. From this repository, run `npm ci`, `npm test`, and `npm run build` to build and verify the standalone executable in `dist\`. The executable includes Node.js and SQLite.

Run `SendMemBox ui` to open the Windows desktop window for project selection, note editing, and conversation search. It uses the same memory as the CLI and shares it with enrolled clients through the existing MCP tools. [Desktop guide](guide.md#open-the-desktop-window)

From the exact project root, run these commands with the absolute path to the executable or put it on PATH as `SendMemBox.exe`.

```powershell
SendMemBox enroll
SendMemBox allow codex
SendMemBox allow claude
SendMemBox launch codex
```

Write the note you want to share as a UTF-8 JSON file.

```json
{
  "decision": "Keep billing exports local",
  "reason": "Finance approves transfers manually.",
  "reference": "docs/billing.md",
  "author": "Your name (Codex)"
}
```

Run `SendMemBox save .\note.json`, check the preview, and type `yes`. Launch the other client with `SendMemBox launch claude`. Ask it to run the SendMemBox search tool for “billing exports.” To hand off in the opposite direction, save a note with the source reflected in the author label and use `SendMemBox launch codex`.

The launch command passes MCP settings to the client for that run. Keep the session in the enrolled root. Use `revoke codex` or `revoke claude` to stop future reads, including from an already-running process. The client can retain text it already received and pass retrieved excerpts to its model provider. SendMemBox itself has no telemetry or network client.

For optional Cline CLI setup, including DeepSeek authorization and project isolation, see the [user guide](guide.md#use-cline-cli-with-deepseek).

## Maintain notes and backups

- Use `search "billing exports"` or `show <id>` to read current decisions.
- Use `revise <id> <current-revision> <note.json>` to replace a decision and `history <id>` to view previous revisions. For recoverable retries of an initial save, supply your own UUID with `save <note.json> --id <uuid>` and reuse that ID.
- Use `organize <id> <category> <tier>` to classify a note and control how it appears in `showcase`. Focus shows full details, background shows short excerpts, later shows titles, and archive keeps the item available by ID.
- Use `delete <id> <current-revision>` to remove the live note, its revisions, and its search entries. Delete the input file separately if needed. Secret detection is heuristic. Review every note before confirming.
- Use `backup <name>` for a local snapshot and `restore <name>` to preview and recover missing or deleted decisions. Restore keeps existing decisions and current client grants. Use `drop-backup <name>` to delete a snapshot. Older snapshots can still contain deleted content.
- Data lives under `%LOCALAPPDATA%\SendMemBox` by default. The app restricts access to the current Windows user. Other processes running as that user share the same filesystem privileges. Administrators, external backups, and client transcripts are outside the app's retention controls.

## Find and bookmark past conversations

From your enrolled root, run `SendMemBox import codex <transcript.jsonl>` or `SendMemBox import claude <transcript.jsonl>` with a local client JSONL file and confirm the preview. Import requires matching workspace metadata and saves human and assistant text from the selected snapshot. A likely credential causes the entire turn to be withheld. Verified turns stay visible as a log grows. Reimport to add new turns.

Use `search-history "<keywords>"` to find results from either imported client. Use `--source`, `--speaker`, or `--session` to narrow the results, and `read-history <session-id> <turn-offset>` to see a short dialogue window. The two clients can also request this history through read-only MCP tools. Imported text is labeled as untrusted historical data.

Use `bookmark <session-id> <turn-offset> "<label>"`, `bookmarks`, and `unbookmark <session-id> <turn-offset>` to track messages. Changed turns become unavailable through the old bookmark. Use `handoff <decision-id> ...` to assemble a brief from current decisions. Use `forget-transcript <session-id>` to remove the indexed snapshot. Backups taken before forgetting can still contain imported conversation text.

Use `compact-history <session-id> <turn-offset> <choices>` with one comma-separated `full`, `line`, or `drop` per turn shown by `read-history`. It emits a draft you can review and paste into a new session, with measured character counts. Use `status` for local note and transcript counts and current client grants.

## Release verification

Run the same test against a built executable by setting `SENDMEMBOX_TEST_EXE` to its absolute path before running `npm test`. The test uses synthetic notes and verifies client bindings, revocation, isolation, revisions, deletion, and restore. Validate provider-backed handoffs separately in the supported client versions.

Set `SENDMEMBOX_CLINE_EXE` to a native Cline CLI executable before running the suite to verify that Cline loads the generated project configuration. This check uses the local configuration inspection command and requires no provider credentials.

For a signed build, set `SENDMEMBOX_SIGNTOOL` to the absolute path to Windows SignTool and `SENDMEMBOX_SIGNER_THUMBPRINT` to the Authenticode certificate's thumbprint. The build signs and verifies the executable before copying it to the output path. Distribution also requires clean-machine compatibility and recovery checks. Keep the previous executable and a database snapshot when replacing a build. The current build uses schema version 1 and rejects unfamiliar schemas.
