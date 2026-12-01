import {test} from 'node:test';
import assert from 'node:assert/strict';
import {parseViewLink, buildViewLink, presentationDocument, localAddress, offlineStatus} from './ux_offline_share.mjs';

test('presentation sharing reconstructs an exact small allowlist', () => {
  const url = new URL(buildViewLink('https://owner:secret@example.org/build-a/index.html?profile=private-name&file=private-map&token=secret&web_test=1&ux_view=wrong#private-world',
    {view: 'exhibition', scale: 'integer', touch: 'paint', world: 'private-map'}));
  assert.equal(url.href, 'https://example.org/build-a/index.html?web_ux=1&ux_link=1&ux_view=exhibition&ux_scale=integer');
  assert.deepEqual(parseViewLink(url.search), {ok: true, settings: {view: 'exhibition', scale: 'integer'}, error: null});
  assert.deepEqual(presentationDocument({view: 'focus', scale: 'fit', touch: 'pan', profile: 'private'}),
    {schema: 'cybersand-web-view-v1', view: 'focus', scale: 'fit'});
});

test('partial, repeated, future, or invalid view links apply nothing', () => {
  const valid = '?web_ux=1&ux_link=1&ux_view=focus&ux_scale=fit';
  for (const search of [valid + '&ux_scale=integer', valid + '&web_ux=1', valid.replace('ux_link=1', 'ux_link=2'),
    valid.replace('focus', 'private-data'), valid.replace('fit', '100000'), valid.replace('web_ux=1&', ''),
    valid.replace('ux_scale=fit', ''), '?ux_view=focus', '?' + 'a'.repeat(8193)]) {
    assert.equal(parseViewLink(search).ok, false, search.slice(0, 200));
    assert.equal(parseViewLink(search).settings, null);
  }
  assert.deepEqual(parseViewLink('?web_ux=1&render_quality=efficient'), {ok: true, settings: null, error: null});
  assert.equal(parseViewLink(valid + '&render_quality=efficient').ok, true);
});

test('sharing refuses unsupported origins and oversized addresses', () => {
  for (const href of ['file:///private/map.html', 'data:text/html,private', 'javascript:alert(1)'])
    assert.throws(() => buildViewLink(href, {view: 'focus', scale: 'fit'}), /preview server/);
  assert.throws(() => buildViewLink('https://example.org/' + 'a'.repeat(2048), {view: 'focus', scale: 'fit'}), /too long/);
  assert.throws(() => buildViewLink('https://example.org/', {view: 'unknown', scale: 'fit'}), /available presentation/);
});

test('cache controller observation wins over offline, local and isolation assumptions', () => {
  const base = {protocol: 'http:', hostname: 'localhost', secure: true, isolated: true, online: false, controller: 'none'};
  assert.equal(offlineStatus(base, 'threaded').status, 'local-preview');
  assert.equal(offlineStatus({...base, controller: 'present'}, 'threaded').status, 'controller-unverified');
  assert.equal(offlineStatus({...base, controller: 'unknown'}, 'compat').status, 'controller-unknown');
  assert.equal(offlineStatus({...base, launchBlocked: true, controller: 'present'}, 'compat').status, 'launch-refused');
  assert.equal(offlineStatus({...base, isolated: false}, 'threaded').status, 'threaded-unavailable');
  assert.equal(offlineStatus({...base, protocol: 'file:'}, 'compat').status, 'file-unavailable');
  assert.equal(offlineStatus({...base, hostname: 'example.org'}, 'compat').status, 'offline-unavailable');
  assert.equal(offlineStatus({...base, hostname: 'example.org', online: true}, 'compat').status, 'online-only');
});

test('local links have an honest same-computer scope', () => {
  for (const value of ['localhost', 'lab.localhost', '127.0.0.1', '[::1]']) assert.equal(localAddress(value), true);
  for (const value of ['example.org', 'localhost.example.org', '192.168.1.2']) assert.equal(localAddress(value), false);
});
