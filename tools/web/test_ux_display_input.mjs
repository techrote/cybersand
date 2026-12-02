#!/usr/bin/env node
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {canvasLayout, isBrowserShortcut, intersectRectangles,
  clientToBackingPoint, backingToClientPoint} from './ux_display_input.mjs';

test('integer scaling is uniform in device pixels and centers on device boundaries', () => {
  const layout = canvasLayout(1920, 1080, 2561, 1391, 1.5, 'integer', 48);
  assert.equal(layout.device_scale, 1);
  assert.equal(layout.width, 1280);
  assert.equal(layout.height, 720);
  assert.equal(layout.left * 1.5 % 1, 0);
  assert.equal(layout.top * 1.5 % 1, 0);
  assert.equal(layout.fallback, false);
});

test('integer mode fits a whole multiple at high DPI and explicitly falls back below 1x', () => {
  const full = canvasLayout(1920, 1080, 1920, 1080, 2, 'integer');
  assert.equal(full.device_scale, 2);
  assert.equal(full.width, 1920);
  const small = canvasLayout(1920, 1080, 320, 592, 1, 'integer', 48);
  assert.equal(small.fallback, true);
  assert.equal(small.width, 320);
  assert.equal(small.height, 180);
  assert.equal(small.integer, false);
});

test('fit preserves aspect ratio across desktop, portrait and fractional browser zoom', () => {
  for (const [width, height] of [[1920, 1032], [1024, 720], [320, 592], [3440, 1392]]) {
    for (const dpr of [0.8, 1, 1.25, 2, 3]) {
      const layout = canvasLayout(1920, 1080, width, height, dpr, 'fit', 48);
      assert.ok(Math.abs(layout.width / layout.height - 16 / 9) < 1e-10);
      assert.ok(layout.width <= width + 1e-9 && layout.height <= height + 1e-9);
      assert.ok(layout.left >= -1e-9 && layout.top >= 48 - 1 / dpr);
    }
  }
});

test('readable preserves CSS control size across small windows and display ratios', () => {
  for (const dpr of [0.8, 1, 1.25, 2, 3]) {
    const layout = canvasLayout(1280, 800, 960, 652, dpr, 'readable', 48);
    assert.equal(layout.width, 1280);
    assert.equal(layout.height, 800);
    assert.equal(layout.css_scale, 1);
    assert.equal(layout.device_scale, dpr);
    assert.equal(layout.left, 0);
    assert.equal(layout.scrollable, true);
    assert.equal(layout.fallback, false);
  }
  const room = canvasLayout(1280, 800, 1600, 952, 1, 'readable', 48, 24);
  assert.deepEqual([room.left, room.top, room.width, room.height], [184, 124, 1280, 800]);
  assert.equal(room.scrollable, false);
});

test('docked origins align the whole canvas, not only its local offset', () => {
  const layout = canvasLayout(1280, 800, 1500, 1000, 1.25, 'integer', 48, 17.5);
  assert.equal(layout.left * 1.25 % 1, 0);
  assert.equal(layout.top * 1.25 % 1, 0);
  assert.ok(layout.left >= 17.5 && layout.left + layout.width <= 1517.5);
});

test('a clipped canvas admits only the visible viewport intersection', () => {
  const visible = intersectRectangles({left: -120, top: -32, width: 1280, height: 800},
    {left: 0, top: 48, width: 945, height: 637});
  assert.deepEqual(visible, {left: 0, top: 48, right: 945, bottom: 685, width: 945, height: 637});
  assert.equal(intersectRectangles({left: 0, top: 0, width: 10, height: 10},
    {left: 10, top: 0, width: 5, height: 5}), null);
  assert.equal(intersectRectangles({left: 0, top: 0, width: NaN, height: 10}, visible), null);
});

test('backing touch anchors survive a changed fit, origin and viewport scroll', () => {
  const point = clientToBackingPoint({x: 880, y: 456},
    {left: 0, top: 48, width: 1600, height: 1000}, 1280, 800);
  assert.deepEqual(point, {x: 704, y: 326.4});
  const moved = backingToClientPoint(point,
    {left: -120, top: -32, width: 1280, height: 800}, 1280, 800);
  assert.deepEqual(moved, {x: 584, y: 294.4});
  assert.deepEqual(clientToBackingPoint(moved,
    {left: -120, top: -32, width: 1280, height: 800}, 1280, 800), point);
  assert.equal(clientToBackingPoint({x: 1600, y: 48},
    {left: 0, top: 48, width: 1600, height: 1000}, 1280, 800), null);
  assert.equal(backingToClientPoint({x: NaN, y: 0},
    {left: 0, top: 0, width: 1280, height: 800}, 1280, 800), null);
});

test('invalid layout requests refuse instead of allocating or producing NaN', () => {
  for (const bad of [0, -1, NaN, Infinity, '1920']) {
    assert.equal(canvasLayout(bad, 1080, 1920, 1080), null);
  }
  assert.equal(canvasLayout(1920, 1080, 1920, 1080, 1, 'crop'), null);
});

test('browser shortcut pass-through does not take authoring save/copy/undo', () => {
  for (const key of ['r', 'l', 'w', 't', 'n', 'f', '=', '-', '0', '7', 'Tab']) {
    assert.equal(isBrowserShortcut({key, ctrlKey: true}), true, key);
  }
  for (const key of ['s', 'c', 'v', 'z', 'y']) {
    assert.equal(isBrowserShortcut({key, ctrlKey: true}), false, key);
    assert.equal(isBrowserShortcut({key, metaKey: true}), false, key);
  }
  assert.equal(isBrowserShortcut({key: 'r'}), false);
  assert.equal(isBrowserShortcut({key: 'ArrowLeft', altKey: true}), true);
  assert.equal(isBrowserShortcut({key: 'F11'}), true);
  assert.equal(isBrowserShortcut({key: 'F6'}), true);
  assert.equal(isBrowserShortcut({key: 'F6', shiftKey: true}), true);
  assert.equal(isBrowserShortcut({key: 'Tab'}), false, 'native application Tab remains available');
});
