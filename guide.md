# SendMemBox user guide

SendMemBox is a Windows x64 command-line app for sharing project decisions and selected conversation history between Codex CLI, Claude Code CLI, and optionally Cline CLI. It stores a separate SQLite database for each enrolled project under `%LOCALAPPDATA%\SendMemBox`. The standalone executable includes its runtime. Install the client CLIs separately.

For the optional DeepSeek integration, jump to [Use Cline CLI with DeepSeek](#use-cline-cli-with-deepseek).
To browse memory in a window, see [Open the desktop window](#open-the-desktop-window).

## Install from a shared Yarn package

Use Windows with Node.js 24.15 or later in the 24.x series and Yarn 4. The Yarn package installs the JavaScript CLI. Codex CLI, Claude Code CLI, and Cline CLI are installed separately.

Copy `sendmembox-0.1.0.tgz` into a dedicated tools folder. Run these commands there to create a standalone Yarn project, install the archive, and check the CLI version.

```powershell
yarn.cmd init
if (-not (Test-Path -LiteralPath 'yarn.lock')) { New-Item -ItemType File -Name 'yarn.lock' | Out-Null }
yarn.cmd config set nodeLinker node-modules
yarn.cmd add 'sendmembox@file:./sendmembox-0.1.0.tgz'
yarn.cmd run sendmembox --version
$memCli = (Resolve-Path -LiteralPath '.\node_modules\sendmembox\sendmembox.cjs').Path
```

Then change to the exact root of the project whose memory you want to use. Run the installed CLI from that directory so SendMemBox selects the correct enrollment.

```powershell
Set-Location -LiteralPath 'C:\Projects\My Project'
node $memCli enroll
node $memCli allow codex
node $memCli launch codex
```

For Claude Code, run `node $memCli allow claude` and `node $memCli launch claude`. For the examples below, replace `& $mem` with `node $memCli` when using the Yarn package.

To package a copy for someone else, run `yarn.cmd pack --out dist/sendmembox-0.1.0.tgz` from the SendMemBox source checkout and share that archive.

## Run it from your project root

Open PowerShell and set the path to the executable. Change the project path to your own.

```powershell
$mem = 'C:\Develop\SendMemBox\dist\SendMemBox-0.1.0-win-x64.exe'
Set-Location 'C:\Projects\Billing App'

& $mem --version
& $mem enroll
& $mem allow codex
& $mem allow claude
& $mem status
```

Type `yes` when asked to grant a client access. Repeat enrollment for each project you want to use. Run project commands from the exact enrolled root. A subfolder, separate worktree, or moved directory has a different binding. Set `$mem` again when you open another PowerShell window.

Run `& $mem launch codex` or `& $mem launch claude` to start a client with SendMemBox enabled for that run. Keep that terminal open for the client. Use another PowerShell window in the same project root to save notes or revoke access while the client is open. The client starts a second SendMemBox process over standard input and output to handle read-only requests.

## Open the desktop window

Run `& $mem ui` in PowerShell. If you installed the Yarn package, run `node $memCli ui`. The window opens the current saved project if you launch from its root.

- **Add new** opens a folder picker. Select the exact project root to enroll it and save its name and path. For an older enrollment missing from the list, use **Add new** and select its original folder to reconnect its existing memory.
- **Choose project** opens the saved list from any working directory. Double-click a project or select it and choose **Open project**. The header shows the open project's name and path. The status bar confirms the project opened and shows its decision count.
- **Remove from list** removes the selected entry after confirmation. The project folder, memory, and client grants are kept. Use **Add new** to restore the entry later.

If the picker reports older project memories, select the exact original folder with **Add new** to link the saved decisions to the picker. A different folder has its own decision list.

Select the moon or sun icon beside **Choose project** to switch to Dark or Light mode. SendMemBox remembers your choice across projects and restarts. The Windows title bar and system dialogs follow your Windows settings.

- **Decisions.** Browse recent notes, search by keyword, or choose **New decision**. Fill in the decision, reason, and author, then choose **Save decision** and confirm. Select a result to edit it. The editor checks that the revision is still current before saving. **Refresh** reloads the list and keeps unsaved edits. Reference and Author are side by side and fit without scrolling at the normal window sizes.
- **Conversations.** Opening a project shows its imported turns newest first, with undated turns at the end. The local date and time appears to the right of the client and speaker when the transcript includes it. Use **Load more** to browse the rest. The client and speaker dropdowns immediately filter the list. Enter keywords and choose **Search** or press Enter to search within those filters. Clear the keywords and search again to return to browsing. After importing turns, use **Refresh** to reload the current search and filters from the first page. Select a turn to read it and the next few turns.

In **Conversations**, **Refresh** looks for new or updated Codex logs for the open project and previews up to ten files. Confirm to import the previewed turns, or select **No** to reload the existing history. Messages appended after the preview can be imported on the next refresh.

The window uses the same SQLite data as the CLI. A decision saved in the window is available to clients with a grant for that project. Use the CLI to select individual transcripts, import Claude Code logs, grant or revoke client access, and manage backups.

## Save a decision and hand it to the other client

After working in Codex, create a UTF-8 JSON file containing the exact material you want to share.

```powershell
@'
{
  "decision": "Keep billing exports local",
  "reason": "Finance approves transfers manually.",
  "reference": "docs/billing.md",
  "author": "Your name (Codex)"
}
'@ | Set-Content -LiteralPath '.\note.json' -Encoding utf8

& $mem save '.\note.json'
& $mem search 'billing exports'
```

Review the preview and type `yes` to save. Copy the `id` from the result and note its `rev` number. The fields `decision`, `reason`, and `author` are required. `reference` is optional and can be a file path or issue ID. SendMemBox stores the author label you provide. If a field is flagged as a likely credential, edit the file and retry.

Launch Claude Code with `& $mem launch claude` and ask it to use SendMemBox to search for “billing exports.” To hand off in the other direction, save a decision from your Claude Code work and launch Codex with `& $mem launch codex`.

To correct a decision, edit `note.json` and revise using the latest revision number. For an initial save that you may need to retry, use `save <note.json> --id <uuid>`. Generate the UUID once with `[guid]::NewGuid().ToString()` and reuse it for retries of that same save.

```powershell
$noteId = '00000000-0000-0000-0000-000000000000' # Replace with the returned ID.
& $mem show $noteId
& $mem revise $noteId 1 '.\note.json' # Replace 1 with the current rev.
& $mem history $noteId
& $mem organize $noteId decision focus
& $mem showcase
& $mem handoff $noteId
```

`showcase` displays full focus notes, brief background excerpts, and titles for later items. Archived notes remain available by ID. `handoff` outputs JSON for up to 12 selected current notes that you can review and paste into a new session.

## Use Cline CLI with DeepSeek

Install [Cline CLI](https://github.com/cline/cline/tree/main/apps/cli#install) for Windows. SendMemBox looks for `cline.exe` on `PATH` and in the npm installation directories on `PATH`. If it cannot locate the executable, set `$env:SENDMEMBOX_CLINE_EXE` to the absolute path of the native `cline.exe`.

Run these commands from the enrolled project root. In the authorization prompt, choose DeepSeek and configure your model. Enter your API key in Cline's prompt.

```powershell
& $mem allow cline
& $mem launch cline -- auth
& $mem launch cline
```

Cline CLI uses a private profile for this project, so configure DeepSeek once per enrolled project that uses Cline. Ask Cline to use the `search_memory` tool to find a decision saved in Codex or Claude Code. To share a new decision in the other direction, save it in SendMemBox using the same `save` workflow.

This integration opens Cline in the Windows terminal. In VS Code, use the integrated terminal to run these commands. The Cline sidebar uses a separate connection setup. SendMemBox's Cline profile uses the local session backend and starts with MCP tool auto-approval disabled. Returned excerpts can reach DeepSeek when you use its cloud API.

Run `& $mem revoke cline` from the same project root to block future reads. For additional projects, repeat enrollment and grant access independently. Cline can search conversations imported from Codex and Claude Code. Importing Cline's own conversations remains outside this integration.

## Import and find past conversations

Choose a local Codex or Claude Code JSONL transcript from the enrolled project. Use the source client’s name and the path to the selected file. Run the command and confirm the import when prompted.

```powershell
& $mem import codex 'C:\Path To Logs\codex-session.jsonl'
& $mem import claude 'C:\Path To Logs\claude-session.jsonl'
& $mem search-history 'billing exports'
& $mem search-history 'billing exports' --source claude --speaker assistant
```

The file must contain recognized workspace metadata that matches the project. Import saves recognized human and assistant text. Tool calls, tool output, hidden reasoning, and attachments are excluded. A turn that matches the credential filter is withheld. The metadata preview shows the selected file and turn count. Review the source before importing it.

Each search hit has a `session` ID and an `ordinal`. The ordinal starts at zero and refers to a turn in the imported snapshot. Use both values to read or bookmark that location.

```powershell
$sessionId = '00000000-0000-0000-0000-000000000000' # Replace with the session ID.
$offset = 0 # Replace with the ordinal from the search result.
& $mem read-history $sessionId $offset
& $mem bookmark $sessionId $offset 'Billing export decision'
& $mem bookmarks
& $mem unbookmark $sessionId $offset
```

Dialogue reads return up to four turns from the requested offset. For compaction, specify one comma-separated choice per returned turn. Use `full` to keep a turn, `line` to keep its first nonempty line, or `drop` to omit it. For a window of exactly three turns, run `& $mem compact-history $sessionId $offset 'full,line,drop'`. Review the draft before pasting it into another session.

As a session log grows, its verified imported turns stay visible. Reimport the file to add new turns. If the source disappears, is replaced, is truncated, or the imported turns change, SendMemBox hides the stale snapshot. Run `& $mem forget-transcript $sessionId` and confirm to remove the local snapshot and its bookmarks. The original client file and any existing backup are separate copies.

## Manage access, deletion, and backups

- Run `& $mem revoke claude` or `& $mem revoke codex` to block future reads, including from a client that is already open. Allowing the client again gives it a new grant. Relaunch the client to use that grant.
- To remove a note, first run `& $mem show $noteId` and check its `rev`. If the current revision is `2`, run `& $mem delete $noteId 2` and confirm. This removes its live text, revisions, and search entries. Your input JSON file and any backups are separate copies.
- Run `& $mem backup before-cleanup` to save a local snapshot. Run `& $mem restore before-cleanup` to preview and recover missing or deleted decisions. Restore keeps current decisions and current client grants. It is a decision recovery operation, so use the original logs to reimport transcripts.
- Run `& $mem drop-backup before-cleanup` and confirm to remove that snapshot. Backup names may contain up to 40 letters, digits, underscores, or hyphens and must start with a letter or digit.

SendMemBox stores data locally. A retrieved excerpt can enter the requesting client’s model context and reach its provider. Revocation and deletion govern future reads from SendMemBox. Review what you save and import, since credential filtering is heuristic.

## Command reference

Prefix each command with `& $mem` in PowerShell. Replace values in angle brackets with real values and omit the brackets. Square brackets mark optional arguments.

| Command | What it does |
| --- | --- |
| `--help` | Show usage. Running with no command also prints help. |
| `--version` | Print the executable version. |
| `ui` | Open the Windows desktop memory window. |
| `enroll` | Set up storage for the current project root. |
| `status` | Show current decision counts, imported session and turn counts, and enabled clients. |
| `allow <client>` | Grant `codex`, `claude`, or `cline` read access. |
| `revoke <client>` | Revoke a client’s read access. |
| `launch codex\|claude [-- <client arguments>]` | Start Codex CLI or Claude Code CLI for this project. |
| `launch cline [-- auth]` | Start Cline CLI with project-scoped memory. Add `-- auth` to configure its provider. |
| `save <note.json> [--id <uuid>]` | Preview and save a new decision. Supply a UUID to support safe retries. |
| `search "<keywords>"` | Find current notes by keywords. |
| `show <id>` | Print the current revision of a note. |
| `revise <id> <expected-revision> <note.json>` | Preview and save a replacement when the expected revision matches. |
| `history <id>` | Show revisions of a current note. |
| `organize <id> <category> <tier>` | Set category to `goal`, `decision`, `bug`, or `rejected` and tier to `focus`, `background`, `later`, or `archive`. |
| `showcase` | Display project memory organized by tier. |
| `handoff <id> [<id> ...]` | Output selected current notes as a handoff brief. |
| `delete <id> <expected-revision>` | Confirm deletion of a note and its live revisions. |
| `import <client> <transcript.jsonl>` | Confirm import of a selected transcript snapshot. |
| `search-history "<keywords>" [--source <client>] [--speaker <role>] [--session <id>]` | Search imported turns and optionally filter by client, `user` or `assistant`, or session. |
| `read-history <session-id> <starting-offset>` | Show up to four turns starting at the given zero-based offset. |
| `bookmark <session-id> <turn-offset> "<label>"` | Confirm saving a label for an exact turn. |
| `bookmarks` | List bookmarks and indicate whether each turn is still available. |
| `unbookmark <session-id> <turn-offset>` | Remove a bookmark from that turn. |
| `compact-history <session-id> <turn-offset> <choices>` | Produce a draft using comma-separated `full`, `line`, or `drop` choices. |
| `forget-transcript <session-id>` | Confirm removal of an imported snapshot and its search entries. |
| `backup <name>` | Create a local snapshot. |
| `restore <name>` | Preview and recover missing or deleted decisions from a snapshot. |
| `drop-backup <name>` | Confirm deletion of a snapshot. |

## Verify a build

From the SendMemBox source directory on Windows, run `npm test`. This runs the unit tests for note validation, search terms, and UUIDs, plus a workflow test against the real CLI, SQLite database, MCP server, and desktop window.

To run the same suite against the standalone executable, build it and set the test executable path in PowerShell.

```powershell
npm run build
$env:SENDMEMBOX_TEST_EXE = (Resolve-Path '.\dist\SendMemBox-0.1.0-win-x64.exe').Path
npm test
Remove-Item Env:SENDMEMBOX_TEST_EXE
```

The workflow test uses temporary projects and synthetic notes. It checks desktop saves and revision conflicts, project isolation, decision and conversation search, and loading a note into the window. Actual provider requests and interactive confirmation dialogs can be checked separately with a synthetic project.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Project is not enrolled | Run `Get-Location` and return to the original enrolled root. For a different project, enroll from its own root. |
| Client executable could not be found | Run `Get-Command codex.exe` or `Get-Command claude.exe`. If PowerShell cannot find it, check the client installation and `PATH`. |
| The client has no SendMemBox tools | Run `& $mem status` from the project root, check the grant, and start a new session with `launch`. |
| Revision conflict | Run `show <id>`, compare the current text and `rev`, then retry with the current revision if appropriate. |
| Transcript metadata does not match | Select a transcript from the enrolled project. A session from a separate worktree needs its own matching enrollment. |
| A history hit disappeared | Check whether the source file changed or was removed. Reimport the current source if you still want it indexed. |
