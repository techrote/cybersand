import {test} from 'node:test';
import assert from 'node:assert/strict';
import {parseViewLink, buildViewLink, presentationDocument, parsePresentationDocument,
  MAX_VIEW_DOCUMENT_BYTES, localAddress, offlineStatus} from './ux_offline_share.mjs';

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

test('view documents round-trip every supported presentation without private or touch state', () => {
  for (const view of ['standard', 'focus', 'exhibition']) {
    for (const scale of ['fit', 'integer', 'readable']) {
      const document = presentationDocument({view, scale, touch: 'paint', profile: 'private-name', world: 'private-world'});
      assert.deepEqual(Object.keys(document), ['schema', 'view', 'scale']);
      assert.deepEqual(parsePresentationDocument(JSON.stringify(document)),
        {ok: true, settings: {view, scale}, reason: null, error: null});
      assert.deepEqual(parseViewLink(new URL(buildViewLink('https://example.org/v1/?private=secret', {view, scale})).search).settings,
        {view, scale});
    }
  }
});

test('view documents refuse duplicate decoded keys rather than taking the last value', () => {
  for (const text of [
    '{"schema":"cybersand-web-view-v1","view":"standard","view":"focus","scale":"fit"}',
    '{"schema":"cybersand-web-view-v1","view":"standard","v\\u0069ew":"focus","scale":"fit"}',
    '{"schema":"cybersand-web-view-v1","view":"focus","scale":"fit","\\u0073cale":"readable"}',
    '{"schema":"cybersand-web-view-v2","\\u0073chema":"cybersand-web-view-v1","view":"focus","scale":"fit"}',
  ]) {
    const result = parsePresentationDocument(text);
    assert.equal(result.ok, false);
    assert.equal(result.reason, 'duplicate-field');
    assert.equal(result.settings, null);
  }
});

test('view documents require one exact schema and refuse extra, nested and unsupported fields', () => {
  const valid = {schema: 'cybersand-web-view-v1', view: 'focus', scale: 'integer'};
  for (const value of [null, [], 0, true, 'view', {view: 'focus', scale: 'fit'},
    {...valid, schema: 'cybersand-web-view-v2'}, {...valid, profile: 'fixture-private-profile'},
    {...valid, touch: 'paint'}, {...valid, view: ['focus']}, {...valid, scale: 2},
    {...valid, scale: 'future-scale'}, {...valid, view: 'future-view'},
    {...valid, settings: {view: 'focus'}}, {...valid, ['__proto__']: {polluted: true}},
  ]) {
    const result = parsePresentationDocument(JSON.stringify(value));
    assert.equal(result.ok, false);
    assert.equal(result.settings, null);
    assert.doesNotMatch(result.error, /fixture-private-profile/);
  }
  assert.equal({}.polluted, undefined);
  assert.equal(parsePresentationDocument('{"schema":"cybersand-web-view-v1","view":{},"view":"focus","scale":"fit"}').ok, false);
});

test('view documents accept ordinary formatting, a UTF-8 BOM and unique escaped keys', () => {
  const text = '\ufeff{\n "scale": "readable",\n "v\\u0069ew": "focus",\n "schema": "cybersand-web-view-v1"\n}\n';
  assert.deepEqual(parsePresentationDocument(text).settings, {view: 'focus', scale: 'readable'});
  for (const invalid of ['{"schema":', '{"schema":"cybersand-web-view-v1",}',
    '{"schema":"cybersand-web-view-v1","view":"focus","scale":"fit"} {}',
    '{"schema":"cybersand-web-view-v1","view":"focus","scale":"fit"}//comment']) {
    assert.equal(parsePresentationDocument(invalid).reason, 'invalid-json');
  }
});

test('view document limit is measured in UTF-8 bytes and applies before parsing', () => {
  const text = JSON.stringify(presentationDocument({view: 'standard', scale: 'fit'}));
  const exact = text + ' '.repeat(MAX_VIEW_DOCUMENT_BYTES - text.length);
  assert.equal(parsePresentationDocument(exact).ok, true);
  assert.equal(parsePresentationDocument(exact + ' ').reason, 'too-large');
  assert.equal(parsePresentationDocument('\ufeff' + exact).reason, 'too-large');
  assert.equal(parsePresentationDocument('€'.repeat(1400)).reason, 'too-large');
  for (const value of ['', null, undefined, 123]) assert.equal(parsePresentationDocument(value).ok, false);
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
