import test from 'node:test';
import assert from 'node:assert/strict';
import {launchSummary, storageBadge, profileStorageBadge, STARTUP_NOTICE_DELAY_MS} from './ux_lab.mjs';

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

test('a delayed launch stays pending and cannot override observed readiness or refusal', () => {
  assert.equal(STARTUP_NOTICE_DELAY_MS, 30000);
  const delayed = launchSummary({}, null, {}, true);
  assert.equal(delayed.kind, 'loading');
  assert.equal(delayed.heading, 'Waiting for CyberSand');
  assert.match(delayed.detail, /About.*No profile save/);
  assert.equal(launchSummary({}, {}, {}, true).kind, 'starting');
  assert.equal(launchSummary({}, {capabilities:{native_available:true}}, {}, true).kind, 'ready');
  assert.equal(launchSummary({}, {capabilities:{native_available:false}}, {}, true).kind, 'refused');
  assert.equal(launchSummary({}, null, {refusal:'Controlled cache'}, true).detail, 'Controlled cache');
});

test('launch guidance follows observed application context without inferring a profile save', () => {
  const ready = {capabilities:{native_available:true}};
  assert.equal(launchSummary({}, {...ready,scene:'res://feature_launcher.tscn'}).heading, 'Choose a feature');
  const workbench = launchSummary({}, {...ready,scene:'res://main.tscn',workbench:{ready:true}});
  assert.equal(workbench.heading, 'Workbench is ready');
  assert.match(workbench.detail, /current tool.*portable authored start/);
  const profile = launchSummary({}, {...ready,persistent_areas:{ready:false,message:'Open in another tab.'},workbench:{ready:true}});
  assert.equal(profile.heading, 'Persistent areas');
  assert.match(profile.detail, /Check Files.*Save & Menu/);
  assert.equal(launchSummary({}, {scene:'res://feature_launcher.tscn',workbench:{ready:true}}).kind, 'starting');
  assert.equal(launchSummary({}, {...ready,scene:'res://unknown.tscn'}).heading, 'CyberSand is ready');
});

test('topbar uses the existing recovery code and never infers a save from protected storage', () => {
  const state = {capabilities:{secure_context:true,indexed_db:true,web_locks:true,
    storage:{available:true,persisted:true}},persistent_areas:{ready:true,durable_generation:7}};
  for (const [code, label] of Object.entries({unsaved:'Profile: unsaved changes',
    acknowledged:'Profile: save acknowledged',busy:'Profile: operation running',
    locked:'Profile: open in another tab',incompatible:'Profile: incompatible',
    uncertain:'Profile: save unconfirmed',recovery:'Profile: review recovery'}))
    assert.equal(profileStorageBadge(state, code), label);
  for (const code of [undefined,null,'session','unavailable','isolated','not-ready','unknown','__proto__'])
    assert.equal(profileStorageBadge(state, code), 'Storage: protected');
  assert.equal(profileStorageBadge(null, 'session'), 'Storage: checking');
  assert.equal(profileStorageBadge({capabilities:{...state.capabilities,storage:{available:false}}}, 'unavailable'), 'Storage: unavailable');
});
