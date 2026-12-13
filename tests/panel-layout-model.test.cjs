const assert = require('node:assert/strict');
const model = require('../plugin/PanelLayoutModel.js');

const sample = {
  left: [{ id: 'omarchy.workspaces' }],
  centerBegin: [{ id: 'chaves.omaseed', showSpeed: false }],
  center: [{ id: 'custom.before' }, { id: 'gshulga.island', panelShape: 'pill' }, { id: 'custom.after' }],
  centerEnd: [{ id: 'omarchy.mv7plus' }],
  right: [{ id: 'omarchy.power' }],
  tray: [{ id: 'omarchy.bluetooth' }]
};

// 1. All 4 visible zones + tray are resolved separately, and center siblings attach around Island.
const zones = model.resolveZones(sample, 'gshulga.island', { hostBarWidgets: true, panelShape: 'pill' });
assert.deepEqual(zones.left.map(x => x.id), ['omarchy.workspaces']);
assert.deepEqual(zones.centerBegin.map(x => x.id), ['chaves.omaseed', 'custom.before']);
assert.deepEqual(zones.centerEnd.map(x => x.id), ['custom.after', 'omarchy.mv7plus']);
// Without omarchy.tray mounted, tray entries surface in right so nothing is silently lost.
assert.deepEqual(zones.right.map(x => x.id), ['omarchy.power', 'omarchy.bluetooth']);
assert.equal(zones.centerBegin[0].settings.showSpeed, false);

// 2. When omarchy.tray IS mounted, tray entries stay exclusively inside tray (no duplicate in right).
const withTray = { ...sample, right: [{ id: 'omarchy.power' }, { id: 'omarchy.tray' }] };
const zonesWithTray = model.resolveZones(withTray, 'gshulga.island', { hostBarWidgets: true, panelShape: 'pill' });
assert.deepEqual(zonesWithTray.right.map(x => x.id), ['omarchy.power', 'omarchy.tray']);
assert.deepEqual(zonesWithTray.tray.map(x => x.id), ['omarchy.bluetooth']);

// 3. When hostBarWidgets is false, only explicit quick toggles appear.
const togglesOnly = model.resolveZones(sample, 'gshulga.island', {
  hostBarWidgets: false,
  panelWorkspaces: true,
  panelCamera: true,
  panelTray: true,
  panelActiveWindow: true,
  panelShape: 'bar'
});
assert.deepEqual(togglesOnly.left.map(x => x.id), ['omarchy.workspaces', 'omarchy.active-window']);
assert.deepEqual(togglesOnly.centerBegin, []);
assert.deepEqual(togglesOnly.centerEnd, []);
assert.deepEqual(togglesOnly.right.map(x => x.id), ['omarchy.camera', 'omarchy.tray']);

// 4. Moving a widget across zones preserves its inline settings and never moves Island.
const moved = model.moveWidget(sample, 'chaves.omaseed', 'right', 0, 'gshulga.island');
assert.deepEqual(moved.centerBegin, []);
assert.equal(moved.right[0].id, 'chaves.omaseed');
assert.equal(moved.right[0].showSpeed, false);
assert.equal(moved.right[1].id, 'omarchy.power');

const islandUnchanged = model.moveWidget(sample, 'gshulga.island', 'left', 0, 'gshulga.island');
assert.equal(islandUnchanged.center.some(e => model.entryId(e) === 'gshulga.island'), true);
assert.equal(islandUnchanged.left.some(e => model.entryId(e) === 'gshulga.island'), false);

// 5. Reordering inside a zone and adding/removing widgets.
const reordered = model.reorderWidget(moved, 'chaves.omaseed', +1, 'gshulga.island');
assert.deepEqual(reordered.right.map(e => model.entryId(e)), ['omarchy.power', 'chaves.omaseed']);

const added = model.moveWidget(reordered, 'omarchy.camera', 'centerEnd', undefined, 'gshulga.island');
assert.deepEqual(added.centerEnd.map(e => model.entryId(e)), ['omarchy.mv7plus', 'omarchy.camera']);

const removed = model.removeWidget(added, 'omarchy.camera', 'gshulga.island');
assert.deepEqual(removed.centerEnd.map(e => model.entryId(e)), ['omarchy.mv7plus']);

// 6. Display name fallback.
assert.equal(model.displayName('chaves.omaseed', { name: 'OmaSeed' }), 'OmaSeed');
assert.equal(model.displayName('omarchy.active-window', null), 'Active Window');

// 7. Bar drag drop resolution across all 4 visible zones + insertion index.
const slots = {
  left: [{ id: 'omarchy.workspaces', start: 8, end: 88 }],
  centerBegin: [],
  centerEnd: [{ id: 'a', start: 1040, end: 1070 }, { id: 'b', start: 1076, end: 1106 }],
  right: [{ id: 'omarchy.power', start: 1850, end: 1900 }]
};
assert.deepEqual(model.resolveBarDrop(120, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'left', index: 1 });
assert.deepEqual(model.resolveBarDrop(20, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'left', index: 0 });
assert.deepEqual(model.resolveBarDrop(700, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'centerBegin', index: 0 });
assert.deepEqual(model.resolveBarDrop(1050, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'centerEnd', index: 0 });
assert.deepEqual(model.resolveBarDrop(1073, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'centerEnd', index: 1 });
assert.deepEqual(model.resolveBarDrop(1200, 1920, 890, 1030, slots, 'omarchy.power'), { zone: 'centerEnd', index: 2 });
assert.deepEqual(model.resolveBarDrop(1880, 1920, 890, 1030, slots, 'omarchy.workspaces'), { zone: 'right', index: 1 });

// 8. Editor drag drop resolution across zone cards + rows.
const editorRects = [
  { zone: 'left', top: 0, bottom: 90, rows: [{ id: 'w1', top: 30, bottom: 60 }, { id: 'w2', top: 64, bottom: 88 }] },
  { zone: 'centerBegin', top: 100, bottom: 160, rows: [] },
  { zone: 'right', top: 170, bottom: 250, rows: [{ id: 'w3', top: 200, bottom: 230 }] }
];
assert.deepEqual(model.resolveEditorDrop(35, editorRects, 'w3'), { zone: 'left', index: 0 });
assert.deepEqual(model.resolveEditorDrop(80, editorRects, 'w3'), { zone: 'left', index: 2 });
assert.deepEqual(model.resolveEditorDrop(130, editorRects, 'w1'), { zone: 'centerBegin', index: 0 });
assert.deepEqual(model.resolveEditorDrop(225, editorRects, 'w1'), { zone: 'right', index: 1 });

console.log('PASS: panel layout model zones, tray handling, move/reorder/remove.');
