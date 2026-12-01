import test from 'node:test';
import assert from 'node:assert/strict';
import {buildWave512Start} from './performance_lab_workloads.mjs';

test('Wave512 authored rectangles retain the common reservoir geometry and exact pre-tick Water inventory', () => {
  const source = {version: 2, liquid_policy: [7, 8, 9]};
  const fixture = buildWave512Start(source), cells = new Uint8Array(512 * 512);
  for (const [x, y, width, height, material] of fixture.edits) {
    assert.ok(x >= 0 && y >= 0 && x + width <= 512 && y + height <= 512);
    for (let yy = y; yy < y + height; yy++) cells.fill(material, yy * 512 + x, yy * 512 + x + width);
  }
  assert.equal(cells.filter(value => value === 3).length, 64266);
  assert.deepEqual(fixture.actors, []);
  assert.deepEqual(fixture.extent, [512, 512]);
  assert.deepEqual(fixture.liquid_policy, source.liquid_policy);
  for (let index = 0; index < 512; index++) {
    assert.equal(cells[index], 58); assert.equal(cells[511 * 512 + index], 58);
    assert.equal(cells[index * 512], 58); assert.equal(cells[index * 512 + 511], 58);
  }
});
