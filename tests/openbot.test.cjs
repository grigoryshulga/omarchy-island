const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const {
  statusRole,
  statusGroup,
  compareRows,
  counts,
  summaryRows,
  transitions
} = require('../plugin/OpenBotModel.js');

assert.deepEqual(
  ['attention', 'failed', 'working', 'done', 'idle', 'unknown'].map(statusRole),
  ['warning', 'danger', 'info', 'success', 'secondaryText', 'secondaryText']
);
assert.equal(statusGroup({status: 'attention'}), 'attention');
assert.equal(statusGroup({status: 'unexpected'}), 'idle');

const rows = [
  {id: 'idle-1', title: 'Idle', status: 'idle', unread: 0, waiting: 0, updatedAt: 100},
  {id: 'done-1', title: 'Done', status: 'done', unread: 5, waiting: 0, updatedAt: 200},
  {id: 'work-1', title: 'Work', status: 'working', unread: 0, waiting: 0, updatedAt: 300},
  {id: 'fail-1', title: 'Fail', status: 'failed', unread: 0, waiting: 0, updatedAt: 150},
  {id: 'attn-1', title: 'Attn', status: 'attention', unread: 1, waiting: 2, updatedAt: 50}
];

assert.deepEqual(
  rows.slice().sort(compareRows).map(r => r.id),
  ['attn-1', 'fail-1', 'work-1', 'done-1', 'idle-1']
);

assert.deepEqual(counts(rows, true), {attention: 1, failed: 1, working: 1, done: 1, unread: 6, total: 5});
assert.deepEqual(counts(rows, false), {attention: 1, failed: 1, working: 1, done: 1, unread: 0, total: 5});

assert.deepEqual(summaryRows(rows, true, 3).map(r => r.id), ['attn-1', 'fail-1', 'work-1']);
assert.deepEqual(
  summaryRows([
    {id: 'unread-only', title: 'Unread', status: 'done', unread: 3, updatedAt: 100},
    {id: 'idle-only', title: 'Idle', status: 'idle', unread: 0, updatedAt: 200}
  ], false, 3).map(r => r.id),
  []
);
assert.deepEqual(
  summaryRows([
    {id: 'unread-only', title: 'Unread', status: 'done', unread: 3, updatedAt: 100},
    {id: 'idle-only', title: 'Idle', status: 'idle', unread: 0, updatedAt: 200}
  ], true, 3).map(r => r.id),
  ['unread-only']
);

// Initial snapshot and reconnects stay quiet.
let res = transitions(null, {status: 'connected', rows: [{id: 'a', status: 'working'}]});
assert.equal(res.alerts.length, 0);
res = transitions(res.baseline, {status: 'connected', rows: [{id: 'a', status: 'attention'}]});
assert.equal(res.alerts.length, 1);
assert.equal(res.alerts[0].status, 'attention');
assert.equal(transitions(res.baseline, {status: 'connected', rows: [{id: 'a', status: 'attention'}]}).alerts.length, 0);

// Disconnecting resets the baseline.
res = transitions(res.baseline, {status: 'unavailable', rows: []});
assert.equal(res.baseline, null);
res = transitions(res.baseline, {status: 'connected', rows: [{id: 'a', status: 'failed'}]});
assert.equal(res.alerts.length, 0);

// Working -> done/idle triggers completion alert; new failed triggers alert.
res = transitions({a: 'working'}, {status: 'connected', rows: [{id: 'a', status: 'done'}, {id: 'b', status: 'failed'}]});
assert.deepEqual(res.alerts.map(r => r.id), ['b', 'a']);

// Security.openbotUrl validates identifiers strictly.
const secSrc = fs.readFileSync(path.join(__dirname, '../plugin/Security.js'), 'utf8').replace(/^\.pragma library\s*/m, '');
const sandbox = {};
vm.runInNewContext(secSrc, sandbox);
assert.equal(sandbox.openbotUrl(''), 'openbot://');
assert.equal(sandbox.openbotUrl('agent-123_abc'), 'openbot://agents/agent-123_abc');
assert.equal(sandbox.openbotUrl('../escape'), '');
assert.equal(sandbox.openbotUrl('agent?x=1'), '');

console.log('PASS: OpenBot model sorting, counts, transitions, quiet reconnects and URL validation');
