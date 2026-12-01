const test = require('node:test')
const assert = require('node:assert/strict')
const {visibleActions} = require('../plugin/SystemModel.js')

test('sleep availability keeps command shortcuts stable', () => {
  const basic = visibleActions({})
  assert.deepEqual(basic.map(action => action.id), ['lock', 'screensaver', 'logout', 'reboot', 'shutdown'])
  assert.deepEqual(basic.filter(action => action.confirm).map(action => action.id), ['logout', 'reboot', 'shutdown'])

  const full = visibleActions({suspend: true, hibernate: true})
  assert.equal(full.length, 7)
  for (const action of basic) {
    assert.equal(full.find(item => item.id === action.id).shortcut, action.shortcut)
  }

  assert.deepEqual(visibleActions({suspend: false, hibernate: true}).find(action => action.id === 'hibernate').argv,
    ['systemctl', 'hibernate'])
  assert.deepEqual(visibleActions({suspend: true, hibernate: false}).find(action => action.id === 'suspend').argv,
    ['systemctl', 'suspend'])
})
