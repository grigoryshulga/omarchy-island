const assert = require('node:assert/strict');
const { execFileSync, spawnSync } = require('node:child_process');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadPluginScript(name, deps = {}) {
  const src = readFileSync(path.join(__dirname, '../plugin', name + '.js'), 'utf8')
    .replace(/^\.(?:pragma|import).*$/gm, '');
  const context = vm.createContext({ ...deps });
  vm.runInContext(src, context);
  return context;
}

const Security = loadPluginScript('Security');
const External = loadPluginScript('ExternalActivities', { Security });
const Downloads = loadPluginScript('Downloads');
const Time = require('../plugin/modules/timers/Time.mjs');
const Now = require('../plugin/NowActivity.mjs');
const NowPresentation = loadPluginScript('NowPresentation', { Downloads, Time });

const CLI = path.join(__dirname, '../bin/omarchy-island');

function runCliDry(args) {
  const out = execFileSync(CLI, ['--dry-run', ...args], { encoding: 'utf8' });
  return JSON.parse(out.trim());
}

function runCliExpectFail(args) {
  const res = spawnSync(CLI, ['--dry-run', ...args], { encoding: 'utf8' });
  assert.notEqual(res.status, 0, `Expected non-zero exit for: ${args.join(' ')}`);
  return res;
}

// 1. ExternalActivities.js validation & upsert
{
  let items = [];
  const t0 = 1_000_000;

  const res = External.upsert(items, JSON.stringify({
    id: 'build:app-1',
    source: '  CI\nRunner\t',
    title: '  Compiling   project\u0007 ',
    subtitle: 'Step 2/5\nlinking',
    icon: '󰑮',
    progress: 0.42,
    state: 'running',
    actionLabel: 'View logs',
    url: 'https://Example.COM/builds/1',
    appId: 'com.example.App'
  }), t0);
  assert.equal(res.ok, true);
  assert.equal(res.id, 'build:app-1');
  assert.equal(res.alert, null);
  assert.equal(res.activities.length, 1);
  const row = res.activity;
  assert.equal(row.source, 'CI Runner');
  assert.equal(row.title, 'Compiling   project');
  assert.equal(row.subtitle, 'Step 2/5 linking');
  assert.equal(row.icon, '󰑮');
  assert.equal(row.progress, 0.42);
  assert.equal(row.state, 'running');
  assert.equal(row.ttlMs, 0);
  assert.equal(row.expiresAt, 0);
  assert.equal(row.url, 'https://example.com/builds/1');
  assert.equal(row.appId, 'com.example.App');

  // Length bounds
  const longRes = External.upsert([], JSON.stringify({
    id: 'long-1',
    source: 's'.repeat(100),
    title: 't'.repeat(200),
    subtitle: 'd'.repeat(300),
    icon: '1234567890',
    actionLabel: 'a'.repeat(80)
  }), t0);
  assert.equal(longRes.ok, true);
  assert.equal(longRes.activity.source.length, 64);
  assert.equal(longRes.activity.title.length, 160);
  assert.equal(longRes.activity.subtitle.length, 240);
  assert.equal(longRes.activity.icon.length, 8);
  assert.equal(longRes.activity.actionLabel.length, 40);

  // Invalid inputs
  for (const badId of ['', 'has space', 'bad/slash', 'x'.repeat(65), null, 123]) {
    const r = External.upsert([], JSON.stringify({ id: badId, title: 'Ok' }), t0);
    assert.equal(r.ok, false, `badId=${String(badId)}`);
  }
  for (const badTitle of ['', '   ', '\x00\x07', null, 42]) {
    const r = External.upsert([], JSON.stringify({ id: 'ok', title: badTitle }), t0);
    assert.equal(r.ok, false, `badTitle=${String(badTitle)}`);
  }
  assert.equal(External.upsert([], '{not json', t0).ok, false);
  assert.equal(External.upsert([], '[]', t0).ok, false);
  assert.equal(External.upsert([], 'null', t0).ok, false);

  for (const badUrl of [
    'javascript:alert(1)',
    'file:///etc/passwd',
    'https://user:pass@example.com/a',
    'ftp://example.com/a',
    'https://example.com/<script>'
  ]) {
    const r = External.upsert([], JSON.stringify({ id: 'u1', title: 'URL', url: badUrl }), t0);
    assert.equal(r.ok, false, `badUrl=${badUrl}`);
  }
  assert.equal(
    External.upsert([], JSON.stringify({ id: 'u-mail', title: 'Mail', url: 'mailto:ops@Example.COM' }), t0).activity.url,
    'mailto:ops@example.com'
  );

  for (const badApp of ['bad space', 'a/b', 'x'.repeat(129)]) {
    assert.equal(External.upsert([], JSON.stringify({ id: 'a1', title: 'App', appId: badApp }), t0).ok, false);
  }
  assert.equal(External.upsert([], JSON.stringify({ id: 's1', title: 'Bad state', state: 'paused' }), t0).ok, false);

  // Progress clamping & rejection
  assert.equal(External.upsert([], JSON.stringify({ id: 'p1', title: 'P', progress: -0.5 }), t0).activity.progress, 0);
  assert.equal(External.upsert([], JSON.stringify({ id: 'p2', title: 'P', progress: 1.8 }), t0).activity.progress, 1);
  assert.equal(External.upsert([], JSON.stringify({ id: 'p3', title: 'P', progress: null }), t0).activity.progress, null);
  assert.equal(External.upsert([], { id: 'p4', title: 'P', progress: NaN }, t0).ok, false);
  assert.equal(External.upsert([], { id: 'p5', title: 'P', progress: Infinity }, t0).ok, false);
  assert.equal(External.upsert([], JSON.stringify({ id: 'p6', title: 'P', progress: '0.5' }), t0).ok, false);

  // TTL defaults and clamping
  assert.equal(External.upsert([], JSON.stringify({ id: 'd1', title: 'Done', state: 'done' }), t0).activity.ttlMs, 30000);
  assert.equal(External.upsert([], JSON.stringify({ id: 'e1', title: 'Err', state: 'error' }), t0).activity.ttlMs, 60000);
  assert.equal(External.upsert([], JSON.stringify({ id: 't1', title: 'Clamp', ttlMs: -50 }), t0).activity.ttlMs, 0);
  assert.equal(External.upsert([], JSON.stringify({ id: 't2', title: 'Clamp', ttlMs: 9999999 }), t0).activity.ttlMs, 3600000);
}

// 2. Partial update, alert transitions, TTL expiry, and dismiss
{
  let items = [];
  const t0 = 10_000;

  let res = External.upsert(items, JSON.stringify({ id: 'job-1', title: 'Deploy', progress: 0.1 }), t0);
  items = res.activities;
  assert.equal(res.alert, null);

  // Progress tick while running -> no alert
  res = External.update(items, 'job-1', JSON.stringify({ progress: 0.5, subtitle: 'Uploading' }), t0 + 500);
  assert.equal(res.ok, true);
  assert.equal(res.alert, null);
  assert.equal(res.activity.title, 'Deploy');
  assert.equal(res.activity.progress, 0.5);
  assert.equal(res.activity.subtitle, 'Uploading');
  items = res.activities;

  // Transition running -> attention emits alert
  res = External.update(items, 'job-1', JSON.stringify({ state: 'attention', subtitle: 'Confirm migration' }), t0 + 1000);
  assert.equal(res.ok, true);
  assert.ok(res.alert && res.alert.id === 'job-1');
  items = res.activities;

  // Update while already in attention -> does NOT re-emit alert
  res = External.update(items, 'job-1', JSON.stringify({ subtitle: 'Still waiting' }), t0 + 1500);
  assert.equal(res.ok, true);
  assert.equal(res.alert, null);
  items = res.activities;

  // Transition attention -> error emits alert & gets default 60s TTL
  res = External.update(items, 'job-1', JSON.stringify({ state: 'error' }), t0 + 2000);
  assert.equal(res.ok, true);
  assert.ok(res.alert && res.alert.state === 'error');
  assert.equal(res.activity.ttlMs, 60000);
  assert.equal(res.activity.expiresAt, t0 + 2000 + 60000);
  items = res.activities;

  // Transition error -> done gets default 30s TTL and clears url when set to null
  res = External.upsert(items, JSON.stringify({ id: 'job-2', title: 'Lint', url: 'https://example.com' }), t0 + 2100);
  items = res.activities;
  res = External.update(items, 'job-2', JSON.stringify({ state: 'done', url: null }), t0 + 3000);
  assert.equal(res.ok, true);
  assert.equal(res.activity.url, '');
  assert.equal(res.activity.ttlMs, 30000);
  assert.equal(res.activity.expiresAt, t0 + 33000);
  items = res.activities;

  // Direct upsert in attention emits alert immediately
  res = External.upsert(items, JSON.stringify({ id: 'job-3', title: 'Approval', state: 'attention' }), t0 + 3100);
  assert.ok(res.alert && res.alert.id === 'job-3');
  items = res.activities;

  // Prune before expiry keeps job-2; prune at/after expiry removes job-2 and job-1
  assert.equal(External.prune(items, t0 + 32999).some(a => a.id === 'job-2'), true);
  const pruned = External.prune(items, t0 + 62000);
  assert.deepEqual(Array.from(pruned.map(a => a.id)), ['job-3']);

  // Update unknown / mismatched id
  assert.equal(External.update(pruned, 'missing', JSON.stringify({ title: 'X' }), t0).error, 'not_found');
  assert.equal(External.update(pruned, 'job-3', JSON.stringify({ id: 'other', title: 'X' }), t0).error, 'id_mismatch');

  // Dismiss
  const dismissed = External.dismiss(pruned, 'job-3', t0);
  assert.equal(dismissed.ok, true);
  assert.equal(dismissed.activities.length, 0);
  assert.equal(External.dismiss(dismissed.activities, 'job-3', t0).error, 'not_found');
}

// 3. 20-item bound and eviction policy (oldest done first, then oldest running)
{
  let items = [];
  for (let i = 0; i < 15; i++) {
    items = External.upsert(items, JSON.stringify({ id: `run-${i}`, title: `Run ${i}`, state: 'running' }), 1000 + i).activities;
  }
  for (let i = 0; i < 5; i++) {
    items = External.upsert(items, JSON.stringify({ id: `done-${i}`, title: `Done ${i}`, state: 'done', ttlMs: 0 }), 2000 + i).activities;
  }
  assert.equal(items.length, 20);

  // Adding 21st evicts oldest done (done-0)
  items = External.upsert(items, JSON.stringify({ id: 'new-1', title: 'New 1', state: 'running' }), 3000).activities;
  assert.equal(items.length, 20);
  assert.equal(items.some(a => a.id === 'done-0'), false);
  assert.equal(items.some(a => a.id === 'run-0'), true);

  // Fill remaining 4 done slots by adding 4 more running items -> evicts done-1..done-4
  for (let i = 2; i <= 5; i++) {
    items = External.upsert(items, JSON.stringify({ id: `new-${i}`, title: `New ${i}`, state: 'running' }), 3000 + i).activities;
  }
  assert.equal(items.length, 20);
  assert.equal(items.some(a => a.id.startsWith('done-')), false);

  // Now all 20 are running; adding one more evicts oldest running (run-0)
  items = External.upsert(items, JSON.stringify({ id: 'new-6', title: 'New 6', state: 'running' }), 4000).activities;
  assert.equal(items.length, 20);
  assert.equal(items.some(a => a.id === 'run-0'), false);
  assert.equal(items.some(a => a.id === 'run-1'), true);
}

// 4. NowActivity.mjs priority ordering & target/glyph
{
  const service = {
    t3: { connected: true, rows: [{ id: 't3-1', requestId: 'req-1' }] },
    openbot: { connected: true, rows: [{ id: 'ob-1', title: 'Agent', status: 'attention' }] },
    modules: {
      timers: {
        now: 5000,
        records: {
          timer: { status: 'running', elapsed: 0, since: 0, duration: 60000, step: 0 },
          pomodoro: { status: 'idle', elapsed: 0, since: 0, duration: 1500000, step: 0 },
          stopwatch: { status: 'idle', elapsed: 0, since: 0, duration: 0, step: 0 }
        }
      }
    },
    downloads: [{ key: 'dl-1', active: true, filename: 'iso.img', downloadPath: '/dl/iso.img', downloadedBytes: 1024, ts: 1 }],
    externalActivities: [
      { id: 'ext-done', title: 'Done job', state: 'done', icon: '󰄬', progress: 1 },
      { id: 'ext-run', title: 'Building', state: 'running', icon: '󰑮', progress: 0.4 },
      { id: 'ext-err', title: 'Failed test', state: 'error', icon: '󰅙', progress: null },
      { id: 'ext-attn', title: 'Approve', state: 'attention', icon: '', progress: null }
    ]
  };

  const list = Now.activities(service);
  assert.deepEqual(
    list.map(a => a.id),
    [
      JSON.stringify(['t3', 't3-1', 'req-1']),
      JSON.stringify(['openbot', 'ob-1']),
      'external:ext-err',
      'external:ext-attn',
      'timers:timer',
      'external:ext-run',
      'downloads:dl-1',
      'external:ext-done'
    ]
  );

  // Also test fallback reading from service.external.activities
  const serviceAlt = {
    external: { activities: [{ id: 'alt-1', title: 'Alt', state: 'running', icon: '󰐊', progress: null }] }
  };
  const altList = Now.activities(serviceAlt);
  assert.equal(altList.length, 1);
  assert.equal(altList[0].id, 'external:alt-1');
  assert.equal(altList[0].kind, 'external');
  assert.deepEqual(Now.target(altList[0]), { externalId: 'alt-1' });
  assert.equal(Now.glyph(altList[0]), '󰐊');
  assert.equal(Now.glyph({ kind: 'external', row: { id: 'x', icon: '' } }), '');
}

// 5. NowPresentation.js formatting for external activities
{
  const strings = {
    t(key, fallback) {
      if (key === 'external.state.attention') return 'Требует внимания';
      return fallback || key;
    }
  };
  const withProgress = NowPresentation.describe({
    kind: 'external',
    row: { id: 'b1', source: 'Cargo', title: 'Build release', subtitle: 'Compiling crate 4/10', state: 'running', progress: 0.654 }
  }, strings);
  assert.equal(withProgress.label, 'Build release 65%');
  assert.equal(withProgress.title, 'Cargo · Build release');
  assert.equal(withProgress.detail, 'Compiling crate 4/10');

  const noSubtitle = NowPresentation.describe({
    kind: 'external',
    row: { id: 'a1', source: '', title: 'Approve deploy', subtitle: '', state: 'attention', progress: null }
  }, strings);
  assert.equal(noSubtitle.label, 'Approve deploy');
  assert.equal(noSubtitle.title, 'Approve deploy');
  assert.equal(noSubtitle.detail, 'Требует внимания');

  const doneWithProg = NowPresentation.describe({
    kind: 'external',
    row: { id: 'd1', title: 'Sync', state: 'done', progress: 1 }
  }, strings, n => `#${n}`);
  assert.equal(doneWithProg.label, 'Sync #100%');
  assert.equal(doneWithProg.detail, 'Done · #100%');
}

// 6. bin/omarchy-island --dry-run CLI verification
{
  const upsertArgv = runCliDry([
    'activity', 'upsert', 'build-1',
    '--title', 'Build',
    '--subtitle', 'Step 2',
    '--source', 'CI',
    '--icon', '󰑮',
    '--progress', '0.5',
    '--state', 'running',
    '--ttl', '0',
    '--action-label', 'Open',
    '--url', 'https://example.com/1',
    '--app', 'kitty'
  ]);
  assert.equal(upsertArgv[0], 'omarchy-shell');
  assert.equal(upsertArgv[1], 'island');
  assert.equal(upsertArgv[2], 'activityUpsert');
  assert.deepEqual(JSON.parse(upsertArgv[3]), {
    id: 'build-1',
    title: 'Build',
    subtitle: 'Step 2',
    source: 'CI',
    icon: '󰑮',
    state: 'running',
    ttlMs: 0,
    actionLabel: 'Open',
    url: 'https://example.com/1',
    appId: 'kitty',
    progress: 0.5
  });

  const updateArgv = runCliDry(['activity', 'update', 'build-1', '--progress', '1', '--state', 'done']);
  assert.equal(updateArgv[2], 'activityUpdate');
  assert.equal(updateArgv[3], 'build-1');
  assert.deepEqual(JSON.parse(updateArgv[4]), { state: 'done', progress: 1.0 });

  assert.deepEqual(runCliDry(['activity', 'dismiss', 'build-1']), ['omarchy-shell', 'island', 'activityDismiss', 'build-1']);
  assert.deepEqual(runCliDry(['activity', 'clear']), ['omarchy-shell', 'island', 'activityClear']);
  assert.deepEqual(runCliDry(['activity', 'list']), ['omarchy-shell', 'island', 'activityList']);

  assert.deepEqual(runCliDry(['timer', 'start', '5m', '--label', 'Tea']), ['omarchy-shell', 'island', 'timerStart', '300', 'Tea']);
  assert.deepEqual(runCliDry(['timer', 'start', '1h30m']), ['omarchy-shell', 'island', 'timerStart', '5400', '']);
  assert.deepEqual(runCliDry(['timer', 'start', '00:05:00']), ['omarchy-shell', 'island', 'timerStart', '300', '']);
  assert.deepEqual(runCliDry(['timer', 'start', '45']), ['omarchy-shell', 'island', 'timerStart', '45', '']);
  assert.deepEqual(runCliDry(['timer', 'pause']), ['omarchy-shell', 'island', 'timerPause']);
  assert.deepEqual(runCliDry(['timer', 'reset']), ['omarchy-shell', 'island', 'timerReset']);
  assert.deepEqual(runCliDry(['pomodoro', 'start']), ['omarchy-shell', 'island', 'pomodoroStart']);
  assert.deepEqual(runCliDry(['pomodoro', 'skip']), ['omarchy-shell', 'island', 'pomodoroSkip']);
  assert.deepEqual(runCliDry(['stopwatch', 'toggle']), ['omarchy-shell', 'island', 'stopwatchToggle']);

  assert.deepEqual(runCliDry(['open', 'controls:audio']), ['omarchy-shell', 'island', 'controlsSection', 'audio']);
  assert.deepEqual(runCliDry(['open', 'agent-limits']), ['omarchy-shell', 'island', 'agentLimits']);
  assert.deepEqual(runCliDry(['open', 'now']), ['omarchy-shell', 'island', 'now']);
  assert.deepEqual(runCliDry(['open']), ['omarchy-shell', 'island', 'open']);
  assert.deepEqual(runCliDry(['toggle']), ['omarchy-shell', 'island', 'toggle']);
  assert.deepEqual(runCliDry(['close']), ['omarchy-shell', 'island', 'close']);

  assert.deepEqual(runCliDry(['dnd', 'toggle']), ['omarchy-shell', 'notifications', 'toggleDnd']);
  assert.deepEqual(runCliDry(['dnd', 'on']), ['omarchy-shell', 'notifications', 'setDnd', 'on']);
  assert.deepEqual(runCliDry(['dnd', 'off']), ['omarchy-shell', 'notifications', 'setDnd', 'off']);
  assert.deepEqual(runCliDry(['dnd']), ['omarchy-shell', 'notifications', 'isDnd']);

  assert.deepEqual(runCliDry(['status']), ['omarchy-shell', 'island', 'status']);
  assert.deepEqual(runCliDry(['status', '--full']), ['omarchy-shell', 'island', 'state']);

  assert.deepEqual(runCliDry(['panel', 'off']), ['omarchy', 'bar', 'use', 'omarchy.bar']);
  assert.deepEqual(runCliDry(['panel', 'on']), [path.join(__dirname, '../bin/enable-panel')]);
  assert.deepEqual(runCliDry(['indicators', 'on']), [path.join(__dirname, '../bin/enable-indicators')]);
  assert.deepEqual(runCliDry(['indicators', 'off']), [path.join(__dirname, '../bin/enable-indicators'), '--disable']);
  assert.deepEqual(runCliDry(['setup', '--check']), [path.join(__dirname, '../bin/setup'), '--check']);

  // Invalid CLI inputs fail cleanly
  runCliExpectFail(['activity', 'upsert', 'b1', '--title', 'X', '--progress', '50']);
  runCliExpectFail(['timer', 'start', '0']);
  runCliExpectFail(['timer', 'start', 'bad']);
  runCliExpectFail(['open', 'controls:bad/sec']);
}

console.log('PASS: external activities validation, NowActivity priority, NowPresentation formatting, and omarchy-island CLI.');
