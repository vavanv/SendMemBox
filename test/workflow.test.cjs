'use strict';

// Exercise the Windows CLI and live MCP sessions with synthetic project data.
// Each run uses a separate data directory and can target source or the compiled exe.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { spawn, spawnSync } = require('node:child_process');
const { randomUUID } = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const { createInterface } = require('node:readline');
const { once } = require('node:events');
const { test } = require('node:test');

function createFixture(t) {
  const fixture = fs.mkdtempSync(path.resolve('.sendmembox-test-'));
  t.after(() => fs.rmSync(fixture, { recursive: true, force: true }));
  const home = path.join(fixture, 'data');
  const alpha = path.join(fixture, 'project one');
  const beta = path.join(fixture, 'project two');
  fs.mkdirSync(alpha);
  fs.mkdirSync(beta);
  const env = { ...process.env, SENDMEMBOX_HOME: home, CODEX_HOME: path.join(fixture, 'codex') };
  const exe = process.env.SENDMEMBOX_TEST_EXE || process.execPath;
  const prefix = process.env.SENDMEMBOX_TEST_EXE ? [] : [path.resolve('sendmembox.cjs')];
  // Invoke the public CLI in the requested project and supply confirmation via
  // stdin. Assert the expected exit code so blocked operations are also verified.
  const run = (cwd, args, input = '', ok = true, timeout = 16000) => {
    const child = spawnSync(exe, [...prefix, ...args], { cwd, env, input, encoding: 'utf8', timeout });
    const command = args.slice(0, args[0] === 'ui-data' ? 2 : 1).join(' ');
    assert.ifError(child.error);
    assert.equal(child.status, ok ? 0 : 1, command + ': ' + (child.stderr || 'unexpected exit status'));
    return child.stdout;
  };
  return { fixture, home, alpha, beta, env, exe, prefix, run };
}

// The timeout includes native PowerShell ACL setup and dozens of CLI process launches.
test('Windows CLI and live MCP handoff, revocation, isolation and recovery', { timeout: 120000 }, async t => {
  const { fixture, home, alpha, beta, env, exe, prefix, run } = createFixture(t);
  run(alpha, ['enroll']);
  run(alpha, ['enroll']);
  const projectFile = path.join(home, fs.readdirSync(home).find(file => file.endsWith('.db')));
  run(beta, ['enroll']);
  const id = randomUUID();
  const next = path.join(fixture, 'note.json');
  const note = { decision: 'Use glacier snapshots', reason: 'Restore contract', reference: 'DOC-10', author: 'Codex' };
  fs.writeFileSync(next, JSON.stringify({ ...note, reason: 'apiKey: synthetic-credential' }));
  assert.equal(run(alpha, ['save', next, '--id', id], 'yes\n', false), '');
  fs.writeFileSync(next, JSON.stringify(note));
  run(alpha, ['save', next, '--id', id], 'yes\n');
  run(alpha, ['save', next, '--id', id], 'yes\n');
  assert.equal(JSON.parse(run(alpha, ['history', id.toUpperCase()])).length, 1);
  for (const client of ['codex', 'claude', 'cline']) {
    run(alpha, ['allow', client], 'yes\n');
  }

  const db = new DatabaseSync(projectFile, { readOnly: true });
  const grants = Object.fromEntries(db.prepare('SELECT client, binding FROM grants').all().map(row => [row.client, row.binding]));
  db.close();
  run(beta, ['serve', 'codex', grants.codex, '--home', home], '', false);
  run(beta, ['allow', 'cline'], 'yes\n');
  run(beta, ['serve', 'cline', grants.cline, '--home', home], '', false);
  run(alpha, ['launch', 'cline', '--', '--cwd', beta], '', false);

  // When a native Cline executable is available, check the exact configuration
  // it loads. Use its local inspection command to avoid sending data to a provider.
  if (env.SENDMEMBOX_CLINE_EXE) {
    const inspected = run(alpha, ['launch', 'cline', '--', 'config', 'mcp', '--json']);
    assert.match(inspected, /sendmembox/);
    const configPath = path.join(projectFile + '.cline', 'data', 'settings', 'cline_mcp_settings.json');
    const server = JSON.parse(fs.readFileSync(configPath, 'utf8')).mcpServers.sendmembox;
    assert.equal(server.cwd, alpha);
    assert.deepEqual(server.autoApprove, []);
    assert.deepEqual(server.args.slice(-5), ['serve', 'cline', grants.cline, '--home', home]);
  }
  // Simulate a client using the live stdio transport, then assert the tool catalog.
  // The grant is read directly from fixture storage and never printed.
  const open = async client => {
    const child = spawn(exe, [...prefix, 'serve', client, grants[client], '--home', home], { cwd: alpha, env });
    const lines = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
    // Send one request at a time. Each response occupies a single line.
    const request = async (method, params) => {
      child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: 1, method, params }) + '\n');
      return JSON.parse((await lines.next()).value);
    };
    // Unwrap successful or tool-error results. Use request directly for protocol errors.
    const rpc = async (method, params) => (await request(method, params)).result;
    try {
      assert.equal((await rpc('initialize', { protocolVersion: '2025-11-25' })).protocolVersion, '2025-11-25');
      child.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n');
      const { tools } = await rpc('tools/list');
      assert.deepEqual(tools.map(tool => tool.name),
        ['search_memory', 'lookup_memory', 'search_history', 'read_history', 'project_showcase']);
      assert.ok(tools.every(tool => tool.annotations.readOnlyHint === true));
      return { child, request, rpc };
    } catch (error) {
      child.kill();
      throw error;
    }
  };
  const claude = await open('claude');
  t.after(() => claude.child.kill());
  // Keep the two client flows identical by reusing the same note lookup request.
  const lookup = async ({ rpc }) => rpc('tools/call', {
    name: 'lookup_memory', arguments: { id: id.toUpperCase() }
  });
  // Unwrap MCP's text content before checking the decision fields.
  const content = result => JSON.parse(result.content[0].text).result;
  assert.equal(content(await lookup(claude)).author, 'Codex');
  const cline = await open('cline');
  t.after(() => cline.child.kill());
  assert.equal(content(await lookup(cline)).author, 'Codex');
  run(alpha, ['revoke', 'cline']);
  assert.equal((await lookup(cline)).isError, true);
  cline.child.stdin.end();
  assert.equal((await once(cline.child, 'exit'))[0], 0);
  run(alpha, ['revoke', 'claude']);
  assert.equal((await lookup(claude)).isError, true);
  assert.equal((await claude.request('tools/list')).error.code, -32603);
  claude.child.stdin.end();
  assert.equal((await once(claude.child, 'exit'))[0], 0);
  fs.writeFileSync(next, JSON.stringify({ ...note, decision: 'Use tundra snapshots', author: 'Claude Code' }));
  run(alpha, ['revise', id.toUpperCase(), '1', next], 'yes\n');
  const codex = await open('codex');
  t.after(() => codex.child.kill());
  assert.equal(content(await lookup(codex)).author, 'Claude Code');
  assert.equal((await codex.request('tools/call', { name: 'unknown_tool' })).error.code, -32602);
  assert.equal((await codex.request('tools/call', { name: 'project_showcase', arguments: null })).error.code, -32602);
  assert.equal((await codex.rpc('tools/call', { name: 'lookup_memory', arguments: { id: 'invalid' } })).isError, true);
  // Exercise both real JSONL shapes, a torn final record, a foreign project,
  // and secret masking before any transcript data reaches SQLite.
  const codexLog = path.join(fixture, 'codex.jsonl');
  const claudeLog = path.join(fixture, 'claude.jsonl');
  const codexTimestamp = '2026-01-02T14:03:05.000Z';
  const claudeTimestamp = '2026-01-02T14:06:00.000Z';
  const writeLog = (file, records) => fs.writeFileSync(file, records.map(row => JSON.stringify(row)).join('\n') + '\n{');
  writeLog(codexLog, [
    { type: 'session_meta', payload: { cwd: alpha } },
    { type: 'response_item', timestamp: codexTimestamp, payload: { type: 'message', role: 'user', content: [{ type: 'input_text', text: 'Discuss permafrost and the icefield project' }] } }
  ]);
  writeLog(claudeLog, [
    { type: 'assistant', cwd: alpha, timestamp: '2026-01-02T09:06:00-05:00', message: { role: 'assistant', content: [{ type: 'text', text: 'Choose permafrost' }] } },
    { type: 'user', cwd: alpha, timestamp: 'unknown', message: { role: 'user', content: 'password=synthetic-sensitive-value' } }
  ]);
  run(beta, ['import', 'codex', codexLog], 'yes\n', false);
  run(alpha, ['import', 'codex', codexLog], 'yes\n');
  run(alpha, ['import', 'claude', claudeLog], 'yes\n');
  run(alpha, ['import', 'claude', claudeLog], 'yes\n');
  const results = content(await codex.rpc('tools/call', { name: 'search_history', arguments: { query: 'permafrost' } }));
  assert.deepEqual(results.map(hit => hit.source).sort(), ['claude', 'codex']);
  const browseHistory = (cwd, filters = {}) =>
    JSON.parse(run(cwd, ['ui-data', 'browse-history'], JSON.stringify(filters)));
  const allTurns = browseHistory(alpha);
  assert.deepEqual(allTurns.items.map(turn => [turn.source, turn.role, turn.timestamp]),
    [['claude', 'assistant', claudeTimestamp], ['codex', 'user', codexTimestamp], ['claude', 'user', null]]);
  assert.equal(allTurns.next, null);
  assert.deepEqual(browseHistory(alpha, { source: 'claude', speaker: 'user' }).items.map(turn => turn.excerpt),
    ['[turn withheld by the content filter]']);
  assert.deepEqual(browseHistory(alpha, { source: 'codex', speaker: 'assistant' }), { items: [], next: null });
  assert.deepEqual(browseHistory(beta), { items: [], next: null });
  // Finishing a torn record and appending a new turn leaves the approved prefix visible.
  fs.appendFileSync(codexLog, '}\n' + JSON.stringify({
    type: 'response_item',
    payload: { type: 'message', role: 'assistant', content: 'New turn awaiting import' }
  }) + '\n');
  assert.deepEqual(browseHistory(alpha, { source: 'codex' }).items,
    allTurns.items.filter(turn => turn.source === 'codex'));
  assert.deepEqual(JSON.parse(run(alpha, ['search-history', 'awaiting'])), []);
  assert.deepEqual(content(await codex.rpc('tools/call', {
    name: 'search_memory', arguments: { query: 'permafrost' }
  })), []);
  assert.deepEqual(JSON.parse(run(alpha, ['ui-data', 'search'], JSON.stringify({ query: 'permafrost' }))), []);
  const filtered = JSON.parse(run(alpha, ['search-history', 'permafrost', '--source', 'codex', '--speaker', 'user']));
  assert.deepEqual(filtered.map(hit => hit.source), ['codex']);
  const session = results.find(hit => hit.source === 'claude').session;
  const window = content(await codex.rpc('tools/call', {
    name: 'read_history', arguments: { session: session.toUpperCase(), from: 0 }
  }));
  assert.equal(window[1].text, '[turn withheld by the content filter]');
  const compacted = JSON.parse(run(alpha, ['compact-history', session, '0', 'line,drop']));
  assert.equal(compacted.turns.length, 1);
  assert.ok(compacted.keptCharacters < compacted.originalCharacters);
  assert.equal(JSON.parse(run(alpha, ['status'])).importedSessions, 2);
  run(alpha, ['bookmark', session.toUpperCase(), '0', 'Important reply'], 'yes\n');
  assert.equal(JSON.parse(run(alpha, ['bookmarks']))[0].available, true);
  assert.equal(JSON.parse(run(alpha, ['handoff', id])).decisions[0].decision, 'Use tundra snapshots');
  run(alpha, ['organize', id.toUpperCase(), 'decision', 'focus']);
  assert.equal(JSON.parse(run(alpha, ['showcase'])).focus[0].id, id);
  assert.equal(content(await codex.rpc('tools/call', { name: 'project_showcase' })).focus[0].id, id);
  assert.deepEqual(JSON.parse(run(beta, ['search-history', 'permafrost'])), []);
  // Growth with changed imported content must still hide the old snapshot.
  const changedLog = fs.readFileSync(claudeLog, 'utf8').replace('Choose permafrost', 'Replace the earlier imported reply');
  fs.writeFileSync(claudeLog, changedLog);
  assert.deepEqual(browseHistory(alpha, { source: 'claude' }), { items: [], next: null });
  fs.unlinkSync(claudeLog);
  assert.deepEqual(content(await codex.rpc('tools/call', { name: 'read_history', arguments: { session, from: 0 } })), []);
  assert.equal(JSON.parse(run(alpha, ['bookmarks']))[0].available, false);
  run(alpha, ['unbookmark', session.toUpperCase(), '0']);
  run(alpha, ['forget-transcript', session.toUpperCase()], 'yes\n');
  // A deleted source can have more high-ranking matches than the result limit.
  // Its stale matches must not displace a lower-ranked result from a live source.
  const staleLog = path.join(fixture, 'stale.jsonl');
  writeLog(staleLog, Array.from({ length: 53 }, (_, index) => ({
    type: 'user', cwd: alpha, timestamp: index < 51 ? claudeTimestamp : undefined,
    message: { role: 'user', content: 'icefield icefield icefield' }
  })));
  run(alpha, ['import', 'claude', staleLog], 'yes\n');
  assert.equal(JSON.parse(run(alpha, ['search-history', 'icefield']))[0].source, 'claude');
  const firstPage = browseHistory(alpha, { source: 'claude' });
  assert.deepEqual(firstPage.items.map(turn => turn.ordinal), Array.from({ length: 50 }, (_, index) => 50 - index));
  assert.deepEqual(firstPage.next, { session: firstPage.items[0].session, ordinal: 1, timestamp: claudeTimestamp });
  const secondPage = browseHistory(alpha, { source: 'claude', after: firstPage.next });
  assert.deepEqual(secondPage.items.map(turn => turn.ordinal), [0, 52, 51]);
  assert.equal(secondPage.next, null);
  fs.unlinkSync(staleLog);
  assert.deepEqual(browseHistory(alpha).items.map(turn => turn.source), ['codex']);
  const live = JSON.parse(run(alpha, ['search-history', 'icefield']));
  assert.deepEqual(live.map(hit => hit.source), ['codex']);
  assert.equal(JSON.parse(run(alpha, ['search-history', 'icefield', '--session', live[0].session.toUpperCase()])).length, 1);
  assert.deepEqual(JSON.parse(run(alpha, ['search', 'glacier'])), []);
  assert.deepEqual(JSON.parse(run(beta, ['search', 'tundra'])), []);
  run(alpha, ['backup', 'before-delete']);
  run(alpha, ['delete', id.toUpperCase(), '2'], 'yes\n');
  assert.equal(content(await lookup(codex)), null);
  run(alpha, ['restore', 'before-delete'], 'no\n', false);
  assert.equal(content(await lookup(codex)), null);
  run(alpha, ['restore', 'before-delete'], 'yes\n');
  assert.equal(content(await lookup(codex)).decision, 'Use tundra snapshots');
  // Bulk seed the ranking fixture directly to avoid launching 9,999 processes.
  // Together with the restored note this creates the 10,000-note plan workload.
  const fixtureDb = new DatabaseSync(projectFile);
  try {
    const insertNote = fixtureDb.prepare('INSERT INTO notes VALUES (?, 1, 0)');
    const insertRevision = fixtureDb.prepare('INSERT INTO revisions VALUES (?, 1, ?, ?, ?, ?, ?)');
    const index = fixtureDb.prepare('INSERT INTO search_index VALUES (?, ?, ?, ?)');
    fixtureDb.exec('BEGIN IMMEDIATE');
    for (let i = 0; i < 9999; i++) {
      const fixtureId = randomUUID();
      const decision = i < 20 ? 'Adopt landmark' + i + ' adapter' : 'Keep default adapter ' + i;
      insertNote.run(fixtureId);
      insertRevision.run(fixtureId, decision, 'Compatibility fixture', '', 'Synthetic', '2026-01-01T00:00:00Z');
      index.run(fixtureId, decision, 'Compatibility fixture', '');
    }
    fixtureDb.exec('COMMIT');
  } finally {
    fixtureDb.close();
  }
  // Score twenty known results against the plan's first-three-hit target. Measure
  // round-trip time over an already initialized MCP session.
  let correct = 0;
  const durations = [];
  for (let i = 0; i < 20; i++) {
    const start = performance.now();
    const result = content(await codex.rpc('tools/call', {
      name: 'search_memory', arguments: { query: 'landmark' + i + ' adapter' }
    }));
    durations.push(performance.now() - start);
    if (result.slice(0, 3).some(record => record.decision === 'Adopt landmark' + i + ' adapter')) correct++;
  }
  // With 20 samples, nearest-rank p95 is the 19th sorted sample (zero-based 18).
  const p95 = durations.sort((a, b) => a - b)[18];
  t.diagnostic(`Synthetic retrieval scored ${correct}/20 with warm p95 ${p95.toFixed(1)} ms at 10,000 notes.`);
  assert.ok(correct >= 18);
  assert.ok(p95 < 250);
  codex.child.stdin.end();
  assert.equal((await once(codex.child, 'exit'))[0], 0);
  run(alpha, ['drop-backup', 'before-delete'], 'yes\n');

  // Drive the same JSON pipe used by the desktop window. Verify that Unicode,
  // revisions, project isolation, and credential validation match the CLI.
  const desktopId = randomUUID();
  const desktopNote = { decision: 'Set café export encoding', reason: 'Preserve user text', reference: '', author: 'Desktop' };
  const write = (cwd, rev, note, ok = true) =>
    run(cwd, ['ui-data', 'save'], JSON.stringify({ id: desktopId, rev, note }), ok);
  assert.equal(JSON.parse(write(alpha, 0, desktopNote)).rev, 1);
  assert.equal(JSON.parse(run(alpha, ['show', desktopId])).decision, desktopNote.decision);
  assert.equal(JSON.parse(run(beta, ['ui-data', 'note'], JSON.stringify({ id: desktopId }))), null);
  assert.equal(JSON.parse(write(alpha, 1, { ...desktopNote, reason: 'Keep the original Unicode characters' })).rev, 2);
  write(alpha, 1, { ...desktopNote, reason: 'Competing edit' }, false);
  write(alpha, 2, { ...desktopNote, reason: 'password=synthetic-test' }, false);
  assert.equal(JSON.parse(run(alpha, ['show', desktopId])).rev, 2);
  const decisionResults = JSON.parse(run(alpha, ['ui-data', 'search'], JSON.stringify({ query: 'café' })));
  assert.equal(decisionResults[0].id, desktopId);
  const historyQuery = JSON.stringify({ query: 'permafrost', source: 'codex', speaker: 'user' });
  const desktopHistory = JSON.parse(run(alpha, ['ui-data', 'search-history'], historyQuery));
  assert.equal(desktopHistory.length, 1);
  assert.equal(desktopHistory[0].timestamp, codexTimestamp);
  const turnRequest = JSON.stringify({ session: desktopHistory[0].session, from: desktopHistory[0].ordinal });
  assert.match(JSON.parse(run(alpha, ['ui-data', 'read-history'], turnRequest))[0].text, /permafrost/);
  assert.deepEqual(JSON.parse(run(beta, ['ui-data', 'search-history'], historyQuery)), []);
  assert.deepEqual(JSON.parse(run(beta, ['ui-data', 'read-history'], turnRequest)), []);

  // Discover projects from stored paths even when the desktop starts elsewhere.
  // Picker removal preserves existing notes and stays removed until explicitly added.
  const readProjects = () => JSON.parse(run(fixture, ['ui-data', 'projects'], '{}'));
  const originalProjects = readProjects().projects;
  assert.equal(readProjects().unlinked, 0);
  assert.deepEqual(originalProjects.map(project => [project.name, project.root]),
    [['project one', alpha], ['project two', beta]]);
  const savedAlpha = originalProjects[0];
  assert.deepEqual(JSON.parse(run(fixture, ['ui-data', 'remove-project'], JSON.stringify({ id: savedAlpha.id }))), { removed: true });
  assert.deepEqual(readProjects().projects.map(project => project.root), [beta]);
  assert.equal(readProjects().unlinked, 0);
  assert.equal(JSON.parse(run(alpha, ['ui-data', 'project'], '{}')).enrolled, false);
  assert.equal(JSON.parse(run(alpha, ['show', desktopId])).rev, 2);
  assert.equal(JSON.parse(run(alpha, ['ui-data', 'enroll'], '{}')).enrolled, true);
  assert.deepEqual(readProjects().projects, originalProjects);

  // A version-one enrollment without picker metadata can be linked by opening
  // its original path, which recovers the location without recreating the database.
  const legacyDb = new DatabaseSync(projectFile);
  try {
    legacyDb.exec('DROP TABLE project_catalog');
  } finally {
    legacyDb.close();
  }
  assert.deepEqual(readProjects().projects.map(project => project.root), [beta]);
  assert.equal(readProjects().unlinked, 1);
  const relinked = JSON.parse(run(alpha, ['ui-data', 'project'], '{}'));
  assert.equal(relinked.enrolled, true);
  assert.equal(relinked.name, 'project one');
  assert.ok(relinked.decisions > 0);
  assert.deepEqual(readProjects().projects, originalProjects);
  assert.equal(readProjects().unlinked, 0);

  // The window must honor a saved theme and its smoke check must leave that preference intact.
  run(alpha, ['import', 'codex', codexLog], 'yes\n');
  const desktopTheme = path.join(home, 'desktop-theme.txt');
  fs.writeFileSync(desktopTheme, 'Dark', { flag: 'wx' });
  const desktopCheck = run(alpha, ['ui', '--check'], '', true, 30000);
  assert.match(desktopCheck, /Color themes verified\. Initial theme: Dark\./);
  assert.match(desktopCheck, /Saved project chooser verified\./);
  assert.match(desktopCheck, /Compact desktop layout verified\./);
  assert.match(desktopCheck, /Decision refresh verified\./);
  assert.match(desktopCheck, /Conversation refresh verified\./);
  assert.match(desktopCheck, /Conversation browsing, filtering, and search verified\./);
  assert.match(desktopCheck, /window, project selection, and editor verified/);
  assert.equal(fs.readFileSync(desktopTheme, 'utf8'), 'Dark');
});

test('desktop refresh previews and imports new and growing Codex logs for the open project', { timeout: 45000 }, t => {
  const { alpha, beta, env, run } = createFixture(t);
  const sessions = path.join(env.CODEX_HOME, 'sessions', '2026', '12', '14');
  fs.mkdirSync(sessions, { recursive: true });
  const log = path.join(sessions, 'rollout-current.jsonl');
  const otherLog = path.join(sessions, 'rollout-other-project.jsonl');
  const record = value => JSON.stringify(value) + '\n';
  const header = cwd => record({ type: 'session_meta', payload: { cwd } });
  const turn = (text, timestamp) => record({ type: 'response_item', timestamp,
    payload: { type: 'message', role: 'user', content: text } });
  const first = turn('First live message', '2026-12-14T21:00:00Z');
  const second = turn('Second live message', '2026-12-14T21:01:00Z');
  fs.writeFileSync(log, header(alpha) + first);
  fs.writeFileSync(otherLog, header(beta) + first);
  run(alpha, ['enroll']);
  const desktop = (action, input = {}, ok = true) =>
    JSON.parse(run(alpha, ['ui-data', action], JSON.stringify(input), ok) || 'null');
  const preview = desktop('preview-codex-imports');
  assert.deepEqual(preview.candidates.map(({ file, turns }) => [file, turns]), [[log, 1]]);
  assert.deepEqual(desktop('browse-history').items, []);

  fs.appendFileSync(log, second);
  assert.deepEqual(desktop('import-codex-previews', preview), { imported: 1 });
  const firstPage = desktop('browse-history');
  assert.deepEqual(firstPage.items.map(({ excerpt }) => excerpt), ['First live message']);

  const update = desktop('preview-codex-imports');
  assert.equal(update.candidates[0].turns, 2);
  fs.writeFileSync(log, header(alpha) + first + second.replace('Second', 'Edited'));
  assert.equal(desktop('import-codex-previews', update, false), null);
  assert.deepEqual(desktop('import-codex-previews', desktop('preview-codex-imports')), { imported: 1 });
  const updatedPage = desktop('browse-history');
  assert.deepEqual(updatedPage.items.map(({ excerpt }) => excerpt), ['Edited live message', 'First live message']);
  assert.ok(updatedPage.items.every(({ session }) => session === firstPage.items[0].session));
  assert.deepEqual(desktop('preview-codex-imports'), { candidates: [] });

  fs.appendFileSync(log, record({ type: 'event_msg', payload: { type: 'task_complete' } }));
  assert.deepEqual(desktop('preview-codex-imports'), { candidates: [] });
});

test('Windows decision lifecycle keeps the CLI and desktop views in sync', { timeout: 60000 }, t => {
  const { fixture, alpha, run } = createFixture(t);
  run(alpha, ['enroll']);
  const id = randomUUID();
  const file = path.join(fixture, 'decision.json');
  const original = { decision: 'Use the original format', reason: 'Recorded in review', reference: '', author: 'Codex' };
  const revised = {
    ...original,
    decision: 'Adopt Unicode encoding\n' + 'é'.repeat(310),
    reason: 'Preserve the original characters'
  };
  const desktop = (action, input = {}, ok = true) =>
    JSON.parse(run(alpha, ['ui-data', action], JSON.stringify(input), ok));

  fs.writeFileSync(file, JSON.stringify(original));
  run(alpha, ['save', file, '--id', id], 'no\n', false);
  assert.deepEqual(desktop('recent'), []);
  assert.equal(desktop('note', { id }), null);

  run(alpha, ['save', file, '--id', id], 'yes\n');
  assert.deepEqual(desktop('recent').map(row => [row.id, row.decision, row.author, row.rev]),
    [[id, original.decision, original.author, 1]]);
  const update = { id, rev: 1, note: revised };
  const saved = desktop('save', update);
  assert.equal(saved.rev, 2);
  assert.deepEqual(desktop('save', update), saved);
  const history = JSON.parse(run(alpha, ['history', id]));
  assert.deepEqual(history.map(row => [row.rev, row.decision]), [[2, revised.decision], [1, original.decision]]);

  const hits = desktop('search', { query: 'encoding' });
  assert.deepEqual(hits.map(hit => [hit.id, hit.decision, hit.rev]), [[id, revised.decision.slice(0, 300), 2]]);
  assert.deepEqual(desktop('note', { id }), saved);
  assert.equal(desktop('recent')[0].decision, revised.decision);
  assert.deepEqual(desktop('search', { query: 'format' }), []);

  run(alpha, ['delete', id, '1'], 'yes\n', false);
  run(alpha, ['delete', id, '2'], 'no\n', false);
  assert.deepEqual(desktop('note', { id }), saved);
  run(alpha, ['delete', id, '2'], 'yes\n');
  run(alpha, ['save', file, '--id', id], 'yes\n', false);
  assert.equal(desktop('note', { id }), null);
  assert.deepEqual(desktop('recent'), []);
  assert.deepEqual(desktop('search', { query: 'encoding' }), []);
});
