import test from 'node:test';
import assert from 'node:assert/strict';
import {launchSummary, storageBadge} from './ux_lab.mjs';

test('launch status never infers a native runtime or persistence acknowledgement', () => {
  assert.equal(launchSummary({profile:'compat'}, null).kind, 'loading');
  assert.equal(launchSummary({profile:'threaded'}, {}).kind, 'starting');
  assert.equal(launchSummary({}, {capabilities:{native_available:false}}).kind, 'refused');
  assert.equal(launchSummary({}, {capabilities:{native_available:true}}).kind, 'ready');
  assert.equal(launchSummary({}, {capabilities:{native_available:true}}, {refusal:'Controlled cache'}).kind, 'refused');
});

test('storage availability, protection and checkpoint saves remain distinct', () => {
  assert.equal(storageBadge(null), 'Storage: checking');
  const caps = {secure_context:true,indexed_db:true,web_locks:true,storage:{available:true}};
  assert.equal(storageBadge({capabilities:caps}), 'Storage: keep backups');
  assert.equal(storageBadge({capabilities:{...caps,web_locks:false}}), 'Storage: downloads available');
  assert.equal(storageBadge({capabilities:{...caps,storage:{available:false}}}), 'Storage: unavailable');
  assert.equal(storageBadge({capabilities:{...caps,storage:{available:true,persisted:true}}}), 'Storage: protected');
});
