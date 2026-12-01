import test from 'node:test';
import assert from 'node:assert/strict';
import {buildActorStarts, classifyActorPhysics, summarizeActorSamples}
  from './performance_lab_actor_scenarios.mjs';

test('ordinary actor fixtures preserve one policy and terrain with zero or eight non-overlapping real bodies', () => {
  const original = {version: 2, liquid_policy: [1, -2147483648, 2147483647]};
  const starts = buildActorStarts(original);
  assert.deepEqual(starts.map(row => row.expected_bodies), [0, 8, 8]);
  for (const row of starts) {
    const value = row.document;
    assert.deepEqual(value.extent, [512, 512]);
    assert.deepEqual(value.edits, starts[0].document.edits);
    assert.deepEqual(value.liquid_policy, original.liquid_policy);
    assert.notEqual(value.liquid_policy, original.liquid_policy);
    assert.equal(value.actors.length, row.expected_bodies);
    assert.equal(value.next_id, row.expected_bodies + 1);
    for (const [index, body] of value.actors.entries()) {
      assert.equal(body.id, index + 1);
      assert.equal(body.hash, 'reference-barrel-v1');
      assert.equal(body.model, 'reference_barrel');
      assert.equal(body.options.mass_multiplier, 1);
      assert.ok(body.spawn[0] - 4 >= 24 && body.spawn[0] + 4 <= 488);
      assert.ok(body.spawn[1] - 7 >= 16 && body.spawn[1] + 7 < 480);
      for (const peer of value.actors.slice(index + 1)) assert.ok(
        Math.abs(body.spawn[0] - peer.spawn[0]) >= 8 || Math.abs(body.spawn[1] - peer.spawn[1]) >= 14);
    }
  }
  assert.throws(() => buildActorStarts({version: 2, liquid_policy: []}), /valid copied liquid policy/);
  assert.throws(() => buildActorStarts({version: 2, liquid_policy: [2 ** 32]}), /valid copied liquid policy/);
});

const physical = extra => ({available: true, total_bodies: 8, observed_bodies: 8,
  sleeping_bodies: 4, awake_bodies: 4, bodies_with_reported_contacts: 4,
  awake_bodies_with_reported_contacts: 0, reported_contact_points: 8,
  unavailable_states: 0, truncated: false, ...extra});

test('sleep and active contacts require complete actual readbacks, including contacts on an awake body', () => {
  assert.equal(classifyActorPhysics(null).available, false);
  assert.equal(classifyActorPhysics({linear_velocity: [0, 0]}).available, false);
  assert.equal(classifyActorPhysics(physical({truncated: true})).available, false);
  assert.equal(classifyActorPhysics(physical({unavailable_states: 1})).available, false);
  assert.equal(classifyActorPhysics(physical({observed_bodies: 7})).available, false);
  assert.equal(classifyActorPhysics(physical()).classification, 'awake-bodies-without-reported-contacts');
  assert.equal(classifyActorPhysics(physical({awake_bodies_with_reported_contacts: 1})).classification,
    'awake-bodies-with-reported-contacts');
  assert.equal(classifyActorPhysics(physical({sleeping_bodies: 8, awake_bodies: 0})).classification,
    'all-observed-bodies-sleeping');
  assert.equal(classifyActorPhysics(physical({sleeping_bodies: 8, awake_bodies: 1})).available, false);
  assert.equal(classifyActorPhysics(physical({awake_bodies_with_reported_contacts: 9})).available, false);
});

test('actor activity summaries deduplicate copied observation sequences and disclose transitions', () => {
  const samples = [
    {observation_sequence: 1, observation_uptime_ms: 1000, actor_physics: physical({awake_bodies_with_reported_contacts: 1})},
    {observation_sequence: 1, observation_uptime_ms: 1000, actor_physics: physical({awake_bodies_with_reported_contacts: 1})},
    {observation_sequence: 2, observation_uptime_ms: 1500, actor_physics: physical({sleeping_bodies: 8, awake_bodies: 0})},
    {observation_sequence: 3, observation_uptime_ms: 2000, actor_physics: null},
  ];
  const result = summarizeActorSamples(samples);
  assert.equal(result.observations.length, 3);
  assert.deepEqual(result.classification_counts, {'awake-bodies-with-reported-contacts': 1,
    'all-observed-bodies-sleeping': 1, unavailable: 1});
  assert.match(result.scope, /transitions between observations are not measured/);
});
