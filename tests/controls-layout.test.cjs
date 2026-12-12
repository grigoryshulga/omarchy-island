const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const model = vm.createContext({});
vm.runInContext(fs.readFileSync(require.resolve('../plugin/controls/Layout.js'), 'utf8'), model);
const plain = x => JSON.parse(JSON.stringify(x));
const initial = plain(model.normalize({}));
const allFavorites = initial.main.concat(initial.quick);
for (const [size, columns, count] of [['minimal',3,3],['standard',5,5],['large',5,10]]) {
  const source = {...initial, favorites:allFavorites};
  assert.deepEqual(plain(model.favoriteTiles(source,size)), {columns,keys:allFavorites.slice(0,count)});
  assert.deepEqual(source.favorites, allFavorites, 'Changing presentation must preserve saved favorites');
  assert.deepEqual(plain(model.favoriteTiles({...initial,favorites:[]},size)), {columns,keys:[]});
}
assert.equal(initial.main.includes('settings'), false);
assert.deepEqual(plain(model.normalize({main:['network','network','../bad','plugin:good.control'], hidden:['settings','network']})), {
  main:['network','plugin:good.control','audio','bluetooth','tailscale','monitors'],
  quick:initial.quick, order:["network","plugin:good.control","audio","bluetooth","tailscale","monitors"].concat(initial.quick), sizes:{}, positions:{}, labels:{}, sections:{}, hidden:['network'], favorites:initial.favorites
});
assert.equal(model.move(initial, 'main', 'audio', 'network').main[2], 'audio');
assert.equal(model.move(initial, 'main', 'monitors', 'audio').main[0], 'monitors');
assert.deepEqual(plain(model.move(initial, 'quick', 'audio', 'dnd')), initial);
assert.deepEqual(plain(model.toggle(model.toggle(initial, 'audio'), 'audio')), initial);
assert.deepEqual(plain(model.toggle(initial, 'settings')), initial);
assert.equal(model.safeKey('plugin:bad/../../x'), false);
assert.equal(model.safeKey('plugin:a; touch bad'), false);
assert.equal(initial.main[0], 'audio');
console.log('Controls layout model passed');

assert.deepEqual(plain(model.favorite(model.favorite(initial, 'audio'), 'audio')).favorites, ['bluetooth','network','dnd','nightLight','audio']);

assert.equal(model.move(initial, "favorites", "audio", "network").favorites[2], "audio");
assert.deepEqual(plain(model.move(initial, "__proto__", "audio", "network")), initial);

const resized=plain(model.resize(initial,'audio',1,3));
assert.deepEqual(resized.sizes.audio,{width:1,height:3});
assert.deepEqual(plain(model.resize(resized,'audio',8,-2)).sizes.audio,{width:4,height:1});
assert.deepEqual(plain(model.resize(resized,'../bad',2,2)),resized);
assert.deepEqual(plain(model.normalize({sizes:{audio:{width:'4',height:Infinity}}})).sizes.audio,{width:2,height:1});
const spans=plain(model.resize(model.resize(initial,'audio',3,2),'bluetooth',1,1));
const placed=plain(model.tiles(spans));
const occupied=new Set();
for(const tile of placed) {
  assert.ok(tile.column+tile.width<=4);
  for(let y=0;y<tile.height;y++) for(let x=0;x<tile.width;x++) {
    const cell=(tile.row+y)*4+tile.column+x;
    assert.ok(!occupied.has(cell),'overlapping tiles');occupied.add(cell);
  }
}
assert.deepEqual(placed.map(p=>p.key),initial.order);
assert.equal(model.move(initial,'order','audio','remote').order.at(-1),'audio');
assert.ok(!model.tiles(model.toggle(initial,'audio')).some(p=>p.key==='audio'));

const labeled=model.label(initial,'audio',' Speakers ','🔊');
assert.equal(model.normalize(labeled).labels.audio.title,'Speakers');
assert.equal(model.normalize(labeled).labels.audio.icon,'🔊');
assert.deepEqual(plain(model.label(initial,'__proto__','bad','bad')),initial);
const grouped=model.addSection(spans,'network','Connections');
const sectionKey=grouped.order.find(model.sectionKey);
assert.equal(grouped.order.indexOf(sectionKey)+1,grouped.order.indexOf('network'));
const spaced=model.section(grouped,sectionKey,'Network',2);
const groupedTiles=plain(model.tiles(spaced));
const header=groupedTiles.find(p=>p.section);
assert.equal(header.row,4); // two-row audio, followed by two blank rows
assert.equal(groupedTiles.find(p=>p.key==='network').row,5);
assert.equal(model.normalize(spaced).sections[sectionKey].title,'Network');
assert.ok(!model.move(spaced,'order',sectionKey,'audio').main.includes(sectionKey));
assert.ok(!model.removeSection(spaced,sectionKey).order.includes(sectionKey));
assert.equal(model.section(spaced,sectionKey,'x',999).sections[sectionKey].gap,4);
assert.equal(model.label(initial,'audio','x'.repeat(100),'').labels.audio.title.length,80);

const migrated = plain(model.normalize({
  main:['settings','network'], order:['settings','network','audio'], favorites:['settings','network'],
  hidden:['settings','audio'], sizes:{settings:{width:4,height:2}}, labels:{settings:{title:'Preferences',icon:'x'}}
}));
for (const key of ['main','order','favorites','hidden']) assert.ok(!migrated[key].includes('settings'), 'Legacy Settings tile survived in '+key);
assert.deepEqual(migrated.favorites,['network']);
assert.deepEqual(migrated.hidden,['audio']);
assert.deepEqual(migrated.sizes,{});
assert.deepEqual(migrated.labels,{});
assert.ok(!model.tiles(migrated).some(tile=>tile.key==='settings'));
assert.deepEqual(plain(model.favorite(initial,'settings')),initial);

// Free-grid positioning: arbitrary empty cells, swaps, conflict relocation, sections and sanitization.
const sparse = plain(model.place(initial, 'audio', 2, 7));
assert.deepEqual(sparse.positions.audio, {column:2, row:7});
const sparseTiles = plain(model.tiles(sparse));
const audioPlaced = sparseTiles.find(t => t.key === 'audio');
assert.deepEqual({column:audioPlaced.column, row:audioPlaced.row}, {column:2, row:7});
// Row 0 cols 0..1 remain genuinely empty (not compacted!).
assert.ok(!sparseTiles.some(t => t.row === 0 && t.column < 2), 'Free grid must preserve empty cells');
// Clean swap when placing on an occupied tile of compatible size.
const swapped = plain(model.place(initial, 'audio', 2, 0));
assert.deepEqual(swapped.positions.audio, {column:2, row:0});
assert.deepEqual(swapped.positions.bluetooth, {column:0, row:0});
// Conflict push when placing a wider tile over multiple tiles.
const wide = plain(model.resize(sparse, 'audio', 4, 1));
const pushed = plain(model.place(wide, 'audio', 0, 1));
const pushedTiles = plain(model.tiles(pushed));
const pushedOccupied = new Set();
for (const t of pushedTiles) {
  assert.ok(t.column >= 0 && t.column + t.width <= 4);
  for (let y = 0; y < t.height; y++) for (let x = 0; x < t.width; x++) {
    const cell = (t.row + y) * 4 + t.column + x;
    assert.ok(!pushedOccupied.has(cell), 'Free-grid push produced overlapping tiles');
    pushedOccupied.add(cell);
  }
}
assert.deepEqual({column:pushedTiles.find(t=>t.key==='audio').column, row:pushedTiles.find(t=>t.key==='audio').row}, {column:0, row:1});
// Free-grid section insertion and vertical movement.
const freeGrouped = plain(model.addSection(sparse, 'bluetooth', 'Top'));
const freeSecKey = freeGrouped.order.find(model.sectionKey);
assert.equal(freeGrouped.positions[freeSecKey].row, 0);
assert.equal(freeGrouped.positions.bluetooth.row, 1);
const movedSec = plain(model.place(freeGrouped, freeSecKey, 2, 6));
assert.deepEqual(movedSec.positions[freeSecKey], {column:0, row:6});
// Sanitization of invalid/out-of-bounds positions.
const sanitized = plain(model.normalize({
  positions: {
    audio: {column: 99, row: -5},
    settings: {column: 0, row: 0},
    '../bad': {column: 1, row: 1},
    bluetooth: {column: NaN, row: 2}
  }
}));
assert.deepEqual(sanitized.positions, {audio: {column: 3, row: 0}});

// Opt-in built-in quick actions remain absent from default tiles and survive persistence.
const expectedActions = [
  'clipboard', 'emojis', 'screenshot', 'ocr', 'colorPicker',
  'themes', 'wallpapers', 'speedtest', 'diskSpeedtest', 'wifiQr', 'omarchyMenu'
];
assert.deepEqual(plain(model.actionDefaults), expectedActions);
for (const action of expectedActions) {
  assert.equal(initial.main.includes(action), false, action + ' must not clutter default main tiles');
  assert.equal(initial.quick.includes(action), false, action + ' must not clutter default quick tiles');
  assert.equal(initial.order.includes(action), false, action + ' must not clutter default order');
  assert.equal(initial.favorites.includes(action), false, action + ' must not clutter default favorites');
  assert.equal(model.safeKey(action), true, action + ' must be a safe key');
}
const withAction = plain(model.normalize({
  main: ['audio', 'clipboard', 'themes'],
  order: ['audio', 'clipboard', 'themes', 'bluetooth'],
  favorites: ['clipboard', 'themes']
}));
assert.ok(withAction.main.includes('clipboard') && withAction.main.includes('themes'));
assert.ok(withAction.order.includes('clipboard') && withAction.order.includes('themes'));
assert.deepEqual(withAction.favorites, ['clipboard', 'themes']);
const toggledAction = plain(model.toggle(withAction, 'clipboard'));
assert.ok(toggledAction.hidden.includes('clipboard'));
assert.ok(!model.tiles(toggledAction).some(t => t.key === 'clipboard'));
