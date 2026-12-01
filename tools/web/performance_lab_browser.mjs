/**
 * Opt-in browser scheduling instrumentation for WEB-PERFORMANCE-LAB-001.
 * This module observes callbacks and existing copied application telemetry. It
 * never changes an engine setting, creates a World, or wraps Worker execution.
 */

export const SCHEDULING_SCHEMA = 'cybersand-web-scheduling-window-v1';

// Self-contained so Playwright can serialize it into each fresh document.
export function browserSchedulingProbeBootstrap(options = {}) {
  const root = globalThis;
  if (root.__cybersandPerfScheduling) return;
  const integer = (value, fallback, low, high) => Number.isInteger(value)
    ? Math.min(high, Math.max(low, value)) : fallback;
  const capacity = integer(options.capacity, 8192, 16, 65536);
  const timerPeriodMs = integer(options.timerPeriodMs, 16, 1, 1000);
  const poolPeriodMs = integer(options.poolPeriodMs, 500, 50, 10000);
  const poolCapacity = integer(options.poolCapacity, 256, 4, 4096);
  const inputCapacity = integer(options.inputCapacity, 32, 1, 256);
  const now = () => performance.now();
  const finite = value => typeof value === 'number' && Number.isFinite(value) ? value : null;
  const numericDelta = (start, end) => start !== null && end !== null && end >= start ? end - start : null;
  let current = null, rafId = null, timerId = null, observer = null, disposed = false;
  let armedInput = null;
  const supportsLongTasks = typeof PerformanceObserver !== 'undefined'
    && PerformanceObserver.supportedEntryTypes?.includes('longtask') === true;

  function ring(limit) {
    const values = new Float64Array(limit), elapsed = new Float64Array(limit);
    let total = 0, sum = 0, maximum = null;
    return {
      add(value, at) {
        if (!Number.isFinite(value) || value < 0) return;
        values[total % limit] = value;
        elapsed[total % limit] = at;
        total++;
        sum += value;
        maximum = maximum === null ? value : Math.max(maximum, value);
      },
      receipt() {
        const count = Math.min(total, limit), first = total > limit ? total % limit : 0;
        const raw = [], times = [];
        for (let index = 0; index < count; index++) {
          raw.push(values[(first + index) % limit]);
          times.push(elapsed[(first + index) % limit]);
        }
        const sorted = raw.slice().sort((a, b) => a - b);
        const percentile = p => count ? sorted[Math.max(0, Math.ceil(count * p) - 1)] : null;
        return {
          total_count: total, retained_count: count, capacity: limit, truncated: total > limit,
          mean_all: total ? sum / total : null, max_all: maximum,
          p50: percentile(.50), p95: percentile(.95), p99: percentile(.99),
          max: count ? sorted[count - 1] : null,
          percentile_scope: total > limit ? 'last retained samples only' : 'all samples in this window',
          samples_ms: raw, sample_elapsed_ms: times,
        };
      },
    };
  }

  function appCounters() {
    const state = root.cybersand;
    if (!state) return {available: false};
    return {
      available: true,
      observation_sequence: finite(state.observation_clock?.sequence),
      observation_uptime_ms: finite(state.uptime_ms),
      scene: state.scene ?? null,
      world_generation: state.native?.generation ?? null,
      native_ticks: finite(state.native?.tick),
      owner_turns: finite(state.owner_status?.synchronous_turns),
      process_callbacks: finite(state.process_frames),
      physics_callbacks: finite(state.physics_frames),
      engine_frames_drawn: finite(state.frames_drawn),
      actor_physics_steps: finite(state.actors?.physical_tick),
      actor_owner_identity: actorIdentity(state.actors),
      native_worker_capacity: finite(state.native?.worker_capacity),
      native_task_claimants_last_sample: taskClaimants(state.native),
      native_task_claimant_sample_tick: finite(state.native?.worker_participation?.completed_tick),
      physics_ticks_per_second: finite(state.physics_ticks_per_second),
      max_physics_steps_per_frame: finite(state.max_physics_steps_per_frame),
      engine_reported_fps: finite(state.fps),
      paused: typeof state.main_paused === 'boolean' ? state.main_paused : null,
      upload_serial: finite(state.last_uploaded_render_snapshot_serial ?? state.host_costs?.upload_serial),
      upload_revision: finite(state.last_uploaded_revision ?? state.host_costs?.upload_revision),
      native_failed: state.native?.failed ?? null,
    };
  }

  function actorIdentity(actors) {
    const session = actors?.actor_session_id, epoch = actors?.actor_epoch;
    // A JSON-rounded Godot ObjectID is not a usable lifetime identity.
    const lossless = value => typeof value === 'string' && /^(0|[1-9][0-9]*)$/.test(value)
      ? value : typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 ? String(value) : null;
    const sessionId = lossless(session), epochId = lossless(epoch);
    return sessionId !== null && epochId !== null ? {session_id: sessionId, epoch: epochId} : null;
  }

  function taskClaimants(native) {
    const sample = native?.worker_participation;
    if (typeof sample === 'number') return finite(sample);
    return sample && sample.world_generation === native.generation ? finite(sample.workers_observed) : null;
  }

  function poolSnapshot() {
    let pool;
    try {
      // The Godot shell may declare `engine` as a global lexical binding, which
      // does not appear as a window property. Reading it here is read-only.
      pool = (typeof engine === 'undefined' ? root.engine : engine)?.rtenv?.PThread;
    } catch { /* Engine bootstrap can precede the lexical binding. */ }
    if (!pool) return {available: false};
    return {
      available: true,
      running_entries: Array.isArray(pool.runningWorkers) ? pool.runningWorkers.length : null,
      unused_entries: Array.isArray(pool.unusedWorkers) ? pool.unusedWorkers.length : null,
      pthread_entries: pool.pthreads ? Object.keys(pool.pthreads).length : null,
    };
  }

  function latestPhases() {
    const state = root.cybersand;
    if (!state) return {available: false};
    const costs = state.host_costs ?? {}, native = state.native ?? {};
    const observer = state.observation_phase_costs ?? {};
    return {
      available: true, observation_sequence: finite(state.observation_clock?.sequence),
      observation_uptime_ms: finite(state.uptime_ms), world_generation: native.generation ?? null,
      native_tick: finite(native.tick), active_blocks: finite(native.active_blocks),
      scanned_cells: finite(native.scanned_cells), worker_capacity: finite(native.worker_capacity),
      worker_task_claimants_last_sample: taskClaimants(native),
      worker_task_claimant_sample_tick: finite(native.worker_participation?.completed_tick),
      native_tick_ms: finite(native.tick_ms), worker_step_ms: finite(native.worker_step_ms),
      owner_turn_ms: finite(state.owner_status?.synchronous_turn_last_ms),
      process_elapsed_ms: finite(costs.process_last_ms),
      material_consumption_ms: finite(costs.material_consumption_last_ms),
      render_exchange_ms: finite(native.render_exchange_ms), snapshot_copy_ms: finite(native.snapshot_copy_ms),
      upload_ms: finite(costs.upload_last_ms), upload_serial: finite(costs.upload_serial),
      rapier_step_ms: finite(costs.rapier_step_last_ms), rapier_flush_ms: finite(costs.rapier_flush_last_ms),
      collider_build_ms: finite(costs.collider_build_last_ms),
      previous_observer_cost_ms: finite(state.observation_clock?.previous_sample_cost_ms),
      previous_observer_inspection_ms: finite(observer.inspection_ms),
      previous_observer_control_collection_ms: finite(observer.control_collection_ms),
      previous_observer_serialization_ms: finite(observer.serialization_ms),
      previous_observer_bridge_publication_ms: finite(observer.bridge_publication_ms),
      actor_physics: state.actors?.physics_observation ? {
        available: state.actors.physics_observation.available === true,
        total_bodies: finite(state.actors.physics_observation.total_bodies),
        observed_bodies: finite(state.actors.physics_observation.observed_bodies),
        sleeping_bodies: finite(state.actors.physics_observation.sleeping_bodies),
        awake_bodies: finite(state.actors.physics_observation.awake_bodies),
        bodies_with_reported_contacts: finite(state.actors.physics_observation.bodies_with_reported_contacts),
        awake_bodies_with_reported_contacts: finite(state.actors.physics_observation.awake_bodies_with_reported_contacts),
        reported_contact_points: finite(state.actors.physics_observation.reported_contact_points),
        unavailable_states: finite(state.actors.physics_observation.unavailable_states),
        truncated: state.actors.physics_observation.truncated === true,
      } : null,
    };
  }

  function boundedPush(list, item, limit, dropKey) {
    if (list.length === limit) {
      list.shift();
      current[dropKey]++;
    }
    list.push(item);
  }

  function account(kind, began) {
    if (!current) return;
    const duration = Math.max(0, now() - began);
    current.instrumentation_cost_ms[kind] += duration;
    current.instrumentation_callbacks[kind]++;
  }

  function collectLongTasks(entries, endedAt = Infinity) {
    if (!current) return;
    const began = now();
    for (const entry of entries) {
      const start = entry.startTime, end = start + entry.duration;
      // A task spanning a boundary is kept with its exact overlap. It cannot
      // silently include startup or a previous comparison condition.
      if (end <= current.started_ms || start >= endedAt) continue;
      const overlap = Math.max(0, Math.min(end, endedAt) - Math.max(start, current.started_ms));
      current.longtask_overlap_ms.add(overlap, Math.max(0, start - current.started_ms));
      current.longtask_full_duration_ms.add(entry.duration, Math.max(0, start - current.started_ms));
      current.longtask_clipped += Number(start < current.started_ms || end > endedAt);
    }
    account('longtask', began);
  }

  function inputWitness(row, counters) {
    if (!counters.available || row.before.world_generation === null
        || counters.world_generation !== row.before.world_generation
        || counters.scene !== row.before.scene) return 'invalidated';
    if (row.witness === 'upload-revision') {
      return counters.upload_revision !== null && row.before.upload_revision !== null
        && counters.upload_revision > row.before.upload_revision;
    }
    if (row.witness === 'pause-state') {
      return counters.paused !== null && row.before.paused !== null && counters.paused !== row.before.paused;
    }
    return false;
  }

  function onRaf(timestamp) {
    if (!current?.active) return;
    const began = now();
    current.raf_callbacks++;
    if (current.previous_raf_ms !== null && timestamp >= current.previous_raf_ms) {
      current.raf_interval_ms.add(timestamp - current.previous_raf_ms, began - current.started_ms);
    }
    current.previous_raf_ms = timestamp;
    const counters = appCounters();
    for (const row of current.input_events) {
      if (row.status !== 'pending') continue;
      if (row.first_raf_after_event_ms === null) row.first_raf_after_event_ms = began - row.dispatch_ms;
      const witness = inputWitness(row, counters);
      if (witness === 'invalidated') {
        row.status = 'invalidated-by-scene-or-world-replacement';
      } else if (row.witness_observed_ms === null && witness === true) {
        row.witness_observed_ms = began - row.dispatch_ms;
        row.witness_observation_sequence = counters.observation_sequence;
        row.raf_callbacks_since_witness = 0;
      } else if (row.witness_observed_ms !== null) {
        row.raf_callbacks_since_witness++;
        if (row.raf_callbacks_since_witness === 2) {
          row.event_to_witness_plus_two_raf_ms = began - row.dispatch_ms;
          row.status = 'observed';
        }
      }
      if (row.status === 'pending' && began - row.dispatch_ms >= row.timeout_ms) row.status = 'timed-out';
    }
    account('raf', began);
    rafId = requestAnimationFrame(onRaf);
  }

  function onTimer(expected) {
    if (!current?.active) return;
    const began = now();
    current.timer_callbacks++;
    current.timer_lateness_ms.add(Math.max(0, began - expected), began - current.started_ms);
    if (current.previous_timer_ms !== null) {
      current.timer_interval_ms.add(began - current.previous_timer_ms, began - current.started_ms);
    }
    current.previous_timer_ms = began;
    if (began >= current.next_pool_sample_ms) {
      boundedPush(current.pool_samples, {elapsed_ms: began - current.started_ms, ...poolSnapshot()},
        poolCapacity, 'pool_samples_dropped');
      boundedPush(current.phase_samples, {elapsed_ms: began - current.started_ms, ...latestPhases()},
        poolCapacity, 'phase_samples_dropped');
      current.next_pool_sample_ms = began + poolPeriodMs;
    }
    account('timer', began);
    // No catch-up burst after a blocked callback or background-tab interval.
    const nowExpected = now() + timerPeriodMs;
    timerId = setTimeout(() => onTimer(nowExpected), timerPeriodMs);
  }

  function onInput(event) {
    if (!current?.active || !armedInput || event.type !== armedInput.eventType) return;
    if (event.target?.tagName?.toLowerCase() !== 'canvas') return;
    const began = now(), stamp = finite(event.timeStamp);
    const dispatchDelay = stamp !== null && stamp >= 0 && stamp <= began && began - stamp < 60000
      ? began - stamp : null;
    const row = {
      label: armedInput.label, witness: armedInput.witness, timeout_ms: armedInput.timeoutMs,
      event_type: event.type, event_is_trusted: event.isTrusted === true,
      dispatch_ms: began, event_timestamp_ms: stamp, event_timestamp_to_listener_ms: dispatchDelay,
      before: appCounters(), status: 'pending', first_raf_after_event_ms: null,
      witness_observed_ms: null, witness_observation_sequence: null,
      raf_callbacks_since_witness: 0, event_to_witness_plus_two_raf_ms: null,
    };
    boundedPush(current.input_events, row, inputCapacity, 'input_events_dropped');
    armedInput = null;
    account('input', began);
  }

  function result(endedAt) {
    const endCounters = current.application_end ?? appCounters(), startCounters = current.application_start;
    const applicationInterval = numericDelta(startCounters.observation_uptime_ms ?? null,
      endCounters.observation_uptime_ms ?? null);
    const sameWorld = startCounters.available && endCounters.available
      && startCounters.world_generation !== null
      && startCounters.world_generation === endCounters.world_generation
      && startCounters.scene === endCounters.scene;
    const firstActor = startCounters.actor_owner_identity, lastActor = endCounters.actor_owner_identity;
    const sameActor = Boolean(sameWorld && firstActor && lastActor
      && firstActor.session_id === lastActor.session_id && firstActor.epoch === lastActor.epoch);
    const rates = {};
    for (const key of ['native_ticks', 'owner_turns', 'process_callbacks', 'physics_callbacks', 'engine_frames_drawn', 'actor_physics_steps']) {
      const admitted = sameWorld && (key !== 'actor_physics_steps' || sameActor);
      const delta = admitted ? numericDelta(startCounters[key], endCounters[key]) : null;
      rates[key] = {completed: delta, per_second: delta !== null && applicationInterval > 0
        ? delta * 1000 / applicationInterval : null};
    }
    return {
      schema: 'cybersand-web-scheduling-window-v1', label: current.label,
      status: current.active ? 'running' : 'complete', metadata: current.metadata,
      started_ms: current.started_ms, ended_ms: endedAt, wall_ms: endedAt - current.started_ms,
      document_visibility_start: current.visibility_start,
      document_visibility_end: current.visibility_end ?? document.visibilityState,
      hidden_transitions: current.hidden_transitions,
      raf_callbacks: current.raf_callbacks,
      raf_callback_hz: current.raf_callbacks * 1000 / Math.max(.001, endedAt - current.started_ms),
      raf_interval_ms: current.raf_interval_ms.receipt(),
      timer_period_ms: timerPeriodMs, timer_callbacks: current.timer_callbacks,
      timer_lateness_ms: current.timer_lateness_ms.receipt(),
      timer_interval_ms: current.timer_interval_ms.receipt(),
      longtasks: {supported: supportsLongTasks, boundary_clipped_entries: current.longtask_clipped,
        overlap_ms: supportsLongTasks ? current.longtask_overlap_ms.receipt() : null,
        full_duration_ms: supportsLongTasks ? current.longtask_full_duration_ms.receipt() : null},
      application_start: startCounters, application_end: endCounters,
      application_observation_interval_ms: applicationInterval,
      application_rates: rates, same_world: Boolean(sameWorld), same_actor_owner: sameActor,
      pool_samples: current.pool_samples.slice(), pool_samples_dropped: current.pool_samples_dropped,
      subsampled_completed_phases: {nominal_sample_interval_ms: poolPeriodMs,
        samples: current.phase_samples.slice(), samples_dropped: current.phase_samples_dropped,
        scope: 'Latest copied completed phases sampled on a timer, not a census of every native tick or callback. Samples may repeat a publication and phases overlap or have different ages. Previous-observer fields are already milliseconds from the previous completed application observation; observation_sequence identifies the carrying publication, not that phase execution. Do not sum them into frame time.'},
      input_events: current.input_events.map(row => ({...row})),
      input_events_dropped: current.input_events_dropped,
      armed_input_at_end: current.armed_input_at_end ?? null,
      instrumentation_cost_ms: {...current.instrumentation_cost_ms},
      instrumentation_callbacks: {...current.instrumentation_callbacks},
      scopes: {
        raf: 'Browser animation callback opportunities, not Godot draw completion, GPU time, or display scanout.',
        timer: 'Monotonic timer lateness and spacing; includes main-thread work and host/browser scheduling. Not pure idle time.',
        longtasks: 'Long Tasks API where implemented; absence of support is unavailable, not zero blocking. Overlap clips to the measurement window.',
        application_rates: 'Deltas of copied application counters over their own observation uptime. Endpoint telemetry is subsampled; these are not per-tick timings.',
        engine_draws: 'Copied Engine.get_frames_drawn counter when the application exposes it. Engine drawn-frame count is distinct from browser RAF opportunities, GPU completion and physical scanout.',
        workers: 'PThread running/unused/registered entries describe ownership metadata, not executing workers, CPU occupancy, or utilization.',
        input: 'Canvas event listener to observed witness plus two later RAF callbacks. Includes application observer delay; no GPU/scanout fence. Upload-revision causality requires a controlled paused fixture with no competing edits.',
        overhead: 'Elapsed time inside probe callbacks; excludes browser delivery overhead, instrumentation perturbation, result serialization and caller polling. Use separate probe OFF/ON windows for observer-effect measurement.',
      },
      unavailable: {
        native_worker_cpu_occupancy: 'Requires native per-worker execution instrumentation; no inference from pool counts.',
        native_worker_idle_time: 'Requires native worker wait instrumentation.',
        gpu_draw_completion: 'No GPU timer/fence is installed by this observer.',
        physical_input_to_photon_latency: 'No physical input or scanout instrumentation.',
      },
    };
  }

  const visibility = () => {
    if (current?.active && document.visibilityState !== 'visible') current.hidden_transitions++;
  };
  addEventListener('pointerup', onInput, true);
  addEventListener('keydown', onInput, true);
  document.addEventListener('visibilitychange', visibility);

  root.__cybersandPerfScheduling = {
    schema: 'cybersand-web-scheduling-window-v1',
    start(label = 'measurement', metadata = {}) {
      if (disposed) throw new Error('Scheduling probe has been disposed');
      if (current?.active) throw new Error('Finish the active scheduling window before starting another');
      const started = now();
      current = {
        active: true, label: String(label).slice(0, 160), metadata,
        started_ms: started, visibility_start: document.visibilityState, hidden_transitions: 0,
        previous_raf_ms: null, previous_timer_ms: null, next_pool_sample_ms: started,
        raf_callbacks: 0, timer_callbacks: 0, longtask_clipped: 0,
        raf_interval_ms: ring(capacity), timer_lateness_ms: ring(capacity), timer_interval_ms: ring(capacity),
        longtask_overlap_ms: ring(capacity), longtask_full_duration_ms: ring(capacity),
        application_start: appCounters(), pool_samples: [], pool_samples_dropped: 0,
        phase_samples: [], phase_samples_dropped: 0,
        input_events: [], input_events_dropped: 0,
        instrumentation_cost_ms: {raf: 0, timer: 0, input: 0, longtask: 0},
        instrumentation_callbacks: {raf: 0, timer: 0, input: 0, longtask: 0},
      };
      armedInput = null;
      if (supportsLongTasks) {
        observer = new PerformanceObserver(list => collectLongTasks(list.getEntries()));
        observer.observe({type: 'longtask', buffered: false});
      }
      rafId = requestAnimationFrame(onRaf);
      timerId = setTimeout(() => onTimer(started + timerPeriodMs), timerPeriodMs);
      return {schema: this.schema, started_ms: started, label: current.label};
    },
    armInput(label, {witness = 'upload-revision', eventType = 'pointerup', timeoutMs = 10000} = {}) {
      if (!current?.active) throw new Error('Start a scheduling window before arming input');
      if (!['upload-revision', 'pause-state'].includes(witness)) throw new Error('Unsupported input witness');
      if (!['pointerup', 'keydown'].includes(eventType)) throw new Error('Unsupported input event');
      if (armedInput) throw new Error('An input probe is already armed');
      armedInput = {label: String(label).slice(0, 160), witness, eventType,
        timeoutMs: integer(timeoutMs, 10000, 100, 60000)};
    },
    inputStatus() {
      return {active: current?.active ?? false, armed_label: armedInput?.label ?? null,
        events: (current?.input_events ?? []).map(row => ({label: row.label, status: row.status,
          witness: row.witness, event_to_witness_plus_two_raf_ms: row.event_to_witness_plus_two_raf_ms}))};
    },
    endpoint() {
      // No timers, histories or long-task observer are activated by this read.
      return {browser_now_ms: now(), application: appCounters(), visibility: document.visibilityState};
    },
    read() {
      if (!current) return {schema: this.schema, status: 'not-started'};
      return result(current.ended_ms ?? now());
    },
    stop() {
      if (!current) return {schema: this.schema, status: 'not-started'};
      if (current.active) {
        const ended = now();
        if (observer) {
          collectLongTasks(observer.takeRecords(), ended);
          observer.disconnect();
          observer = null;
        }
        current.active = false;
        current.ended_ms = ended;
        current.visibility_end = document.visibilityState;
        current.application_end = appCounters();
        for (const row of current.input_events) {
          if (row.status === 'pending') row.status = 'window-ended-before-witness';
        }
        current.armed_input_at_end = armedInput ? {...armedInput} : null;
        armedInput = null;
        cancelAnimationFrame(rafId);
        clearTimeout(timerId);
      }
      return result(current.ended_ms);
    },
    dispose() {
      const receipt = this.stop();
      removeEventListener('pointerup', onInput, true);
      removeEventListener('keydown', onInput, true);
      document.removeEventListener('visibilitychange', visibility);
      disposed = true;
      return receipt;
    },
  };
}

export async function installBrowserSchedulingProbe(page, options = {}) {
  await page.addInitScript(browserSchedulingProbeBootstrap, options);
  await page.evaluate(browserSchedulingProbeBootstrap, options);
}

export async function startBrowserSchedulingWindow(page, label, metadata = {}) {
  return page.evaluate(({label, metadata}) => globalThis.__cybersandPerfScheduling.start(label, metadata),
    {label, metadata});
}

export async function finishBrowserSchedulingWindow(page) {
  return page.evaluate(() => globalThis.__cybersandPerfScheduling.stop());
}
