const assert = require('node:assert/strict');
const settings = require('../plugin/SettingsModel.mjs');
const osd = require('../plugin/Osd.js');

assert.deepEqual(settings.pages({}), [1, 2, 3]);
assert.deepEqual(settings.pages({overviewEnabled:false, calendarEnabled:false, weatherEnabled:false}), [1]);
assert.deepEqual(settings.pages({}, false), [1, 2]);
assert.equal(settings.nextPage([0, 2], 0, -1), 2);
assert.equal(settings.nextPage([0, 2], 2, 1), 0);
assert.equal(settings.nextPage([0], 0, 1), 0);
assert.equal(settings.openingPage({openingPage:'last'}, 2), 2);
assert.equal(settings.openingPage({openingPage:'last', calendarEnabled:false}, 2), 1);
assert.equal(settings.openingPage({overviewEnabled:false}, 1), 1);
assert.equal(settings.get({hoverDelay:-1}, 'hoverDelay'), 140);
assert.equal(settings.get({hoverDelay:1000}, 'hoverDelay'), 1000);
for (const invalid of [-1, 1001, 1.5, NaN, Infinity, '140']) assert.equal(settings.valid('hoverDelay', invalid), false);
for (const invalid of ['false', 0, null, undefined]) assert.equal(settings.valid('animationsEnabled', invalid), false);
assert.equal(settings.get({}, 'cursorEffectsEnabled'), true);
assert.equal(settings.get({cursorEffectsEnabled:false}, 'cursorEffectsEnabled'), false);
assert.equal(settings.get({cursorEffectsEnabled:'false'}, 'cursorEffectsEnabled'), true);
assert.equal(settings.valid('controlsEnabled', false), false);
assert.equal(settings.valid('__proto__', true), false);
assert.equal(settings.valid('notificationStyle', 'invalid'), false);
assert.equal(settings.valid('notificationStyle', 'bar'), true);
assert.equal(settings.valid('notificationStyle', 'card'), true);
assert.equal(settings.get({}, 'panelShape'), 'pill');
assert.equal(settings.get({}, 'panelBackground'), 'theme');
for (const key of ['panelShape', 'panelBackground']) {
  assert.equal(settings.valid(key, 'unknown'), false);
  for (const option of settings.choices[key]) {
    assert.equal(settings.get({[key]:option}, key), option);
    for (const lang of ['en', 'ru']) assert.ok(require(`../plugin/i18n/${lang}.json`)[`settings.appearance.${option}`]);
  }
}
assert.equal(settings.valid('musicVisualizationStyle', 'future'), false);
assert.deepEqual(settings.choices.musicVisualizationStyle,
  ['default', 'ripple', 'flow', 'embers', 'constellations', 'echo', 'bayer', 'printTones', 'asciiInk', 'engraving']);
for (const style of settings.choices.musicVisualizationStyle) {
  assert.equal(settings.get({musicVisualizationStyle: style}, 'musicVisualizationStyle'), style);
  for (const lang of ['en', 'ru']) assert.ok(require(`../plugin/i18n/${lang}.json`)[`settings.option.${style}`]);
}
assert.equal(settings.get({musicVisualizationStyle: 'future'}, 'musicVisualizationStyle'), 'default');
assert.deepEqual(settings.choices.musicVisualizationBackground, ['artwork', 'aurora', 'tide', 'plasma']);
for (const background of settings.choices.musicVisualizationBackground) {
  assert.equal(settings.get({musicVisualizationBackground: background}, 'musicVisualizationBackground'), background);
  for (const lang of ['en', 'ru']) assert.ok(require(`../plugin/i18n/${lang}.json`)[`settings.option.${background}`]);
}
assert.equal(settings.get({musicVisualizationBackground: 'unknown'}, 'musicVisualizationBackground'), 'artwork');
assert.equal(settings.osdAllowed({osdVolume:false}, 'volume'), false);
assert.equal(settings.osdAllowed({osdVolume:false}, 'download'), true);
assert.equal(settings.osdAllowed({osdModes:false}, osd.parse(JSON.stringify({icon:'󰂛', message:'DND'})).kind), false);
// Contextual editors own pins, player filter and Overview layout.
assert.deepEqual(settings.sections.map(section => section.id), ['general', 'panel', 'alerts', 'modules', 'agents', 'system']);
const rows = settings.sections.flatMap(section => section.groups.flatMap(group => group.rows));
assert.equal(new Set(rows.map(row => row.key)).size, rows.length);
assert.deepEqual(rows.filter(row => !row.fixed).map(row => row.key).sort(),
  Object.keys(settings.defaults).filter(key => !key.startsWith('indicator') && !['agentLimitsPins', 'overviewEnabled', 'overviewLayout', 'clockLayout', 'musicApps'].includes(key)).sort());
assert.deepEqual(rows.filter(row => row.dependsOn).map(row => [row.key, row.dependsOn]),
  [['hoverDelay', 'hoverPreview'], ['radialBraille', 'cursorEffectsEnabled'], ['calendarWeekStart', 'calendarEnabled'], ['weatherTemperatureUnit', 'weatherEnabled'], ['weatherUnit', 'weatherEnabled'], ['weatherRefreshMinutes', 'weatherEnabled'], ['t3Responses', 't3Enabled'], ['herdrRemote', 'herdrEnabled'], ['openbotShowUnread', 'openbotEnabled']]);
assert.equal(settings.valid('notificationDuration', 5000), true);
assert.equal(settings.valid('notificationDuration', 500), false);
assert.equal(settings.valid('weatherRefreshMinutes', 0), true);
assert.equal(settings.valid('weatherRefreshMinutes', 121), false);
assert.equal(settings.valid('musicApps', ['spotify']), true);
assert.equal(settings.valid('musicApps', ['']), false);
for (const lang of ['en', 'ru']) {
  const strings = require(`../plugin/i18n/${lang}.json`);
  for (const section of settings.sections) {
    assert.ok(strings[`settings.tab.${section.id}`]);
    for (const group of section.groups) {
      assert.ok(strings[`settings.group.${group.id}`]);
      if (group.description) assert.ok(strings[`settings.description.${group.id}`]);
      for (const row of group.rows) assert.ok(strings[`settings.${row.key}`]);
    }
  }
}
console.log('PASS: Island settings validation, disabled pages, opening fallback and OSD filtering.');
