const assert = require('node:assert/strict');
const g = require('../plugin/PanelGeometry.js');
assert.equal(g.parseOpacity('{"float":0.65}', 1), 0.65);
assert.equal(g.parseOpacity('{"float":0}', 1), 0);
for (const raw of ['bad', '{}', '{"float":1.1}', '{"float":-0.1}', '{"float":"0.3"}']) {
  assert.equal(g.parseOpacity(raw, 0.8), 0.8);
}
for (const edge of ['top','bottom','left','right']) {
  const vertical = g.vertical(edge);
  assert.deepEqual(g.available(edge,1000,800,30,10),vertical ? {width:950,height:780} : {width:980,height:750});
  for (const anchor of [0,25,500,975,1000]) {
    const p = g.origin(edge,1000,800,30,10,400,250,anchor,anchor);
    assert(p.x>=10 && p.x+400<=990);
    assert(p.y>=10 && p.y+250<=790);
    if (edge==='top') assert.equal(p.y,40);
    if (edge==='bottom') assert.equal(p.y+250,760);
    if (edge==='left') assert.equal(p.x,40);
    if (edge==='right') assert.equal(p.x+400,960);
    if (!vertical) assert.equal(p.x+200,Math.max(210,Math.min(anchor,790)));
    else assert.equal(p.y+125,Math.max(135,Math.min(anchor,665)));
  }
  // Fitting on small/portrait screens must reserve the panel's own axis only.
  const size=g.available(edge,320,480,48,8);
  const p=g.origin(edge,320,480,48,8,size.width,size.height,0,0);
  assert(p.x>=8 && p.x+size.width<=312);
  assert(p.y>=8 && p.y+size.height<=472);
}

// Dynamic Island (126x37 pt, 11 pt top inset, stadium radius) and MacBook Notch proportions.
const pill = g.islandMetrics('pill', 26, false, 16, 10, 6);
assert.equal(pill.thickness, 34);
assert.equal(pill.edgeInset, 10);
assert.equal(pill.radius, 17);
assert.equal(pill.shoulderRadius, 0);
assert(pill.minCoreLength + 2 * pill.endPadding >= Math.round(pill.thickness * 3.3));
assert(pill.minCoreLength + 2 * pill.endPadding <= Math.round(pill.thickness * 3.6));

const notch = g.islandMetrics('notch', 26, false, 16, 10, 6);
assert.equal(notch.thickness, 34);
assert.equal(notch.edgeInset, 0);
assert.equal(notch.radius, 15);
assert.equal(notch.shoulderRadius, 10);
assert(notch.minCoreLength + 2 * notch.endPadding >= Math.round(notch.thickness * 4.4));

const sharpPill = g.islandMetrics('pill', 26, false, 0, 10, 6);
assert.equal(sharpPill.radius, 0);
assert.equal(sharpPill.wingRadius, 0);
assert.equal(sharpPill.endPadding, 10);

const sharpNotch = g.islandMetrics('notch', 26, false, 0, 10, 6);
assert.equal(sharpNotch.radius, 0);
assert.equal(sharpNotch.shoulderRadius, 0);
assert.equal(sharpNotch.wingRadius, 0);

const bar = g.islandMetrics('bar', 26, false, 16, 10, 6);
assert.equal(bar.thickness, 26);
assert.equal(bar.edgeInset, 0);
assert.equal(bar.radius, 0);
assert.equal(bar.minCoreLength, 0);

const vPill = g.islandMetrics('pill', 30, true, 16, 10, 6);
assert.equal(vPill.thickness, 34);
assert.equal(vPill.radius, 17);
assert(vPill.minVerticalLength >= 100);

console.log('PASS: popup placement at all panel edges and clock positions, including small screens.');
