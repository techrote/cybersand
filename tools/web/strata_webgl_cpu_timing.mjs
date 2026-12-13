// Optional diagnostic only. The ordinary STRATA scenario, controls, timeouts,
// application and shader bytes are unchanged. Do not interpret API wall time as
// GPU execution. Instrumentation itself can affect scheduling. Compat only:
// worker-created contexts are not observed by this page-local instrument.
export async function installStrataWebGlCpuTiming(context) {
  await context.addInitScript(() => {
    const timing = {
      schema: 'cybersand-strata-webgl-cpu-timing-v1',
      scope: 'Main-thread WebGL2 API call wall time, including synchronous driver waits; not GPU execution or a frame fence.',
      clock: 'performance.now', methods: {}, slow_calls: [], dropped_slow_calls: 0,
      installed: [], refused: [], slow_threshold_ms: 25
    };
    window.__cybersandStrataGlTiming = timing;
    const proto = window.WebGL2RenderingContext?.prototype;
    if (!proto) { timing.refused.push('WebGL2RenderingContext unavailable'); return; }
    const names = [
      'compileShader', 'linkProgram', 'getShaderParameter', 'getProgramParameter',
      'getShaderInfoLog', 'getProgramInfoLog', 'getUniformLocation',
      'drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced',
      'texImage2D', 'texSubImage2D', 'texStorage2D', 'bufferData', 'bufferSubData',
      'flush', 'finish', 'readPixels', 'clientWaitSync', 'checkFramebufferStatus'
    ];
    for (const name of names) {
      const original = proto[name];
      if (typeof original !== 'function') { timing.refused.push(name); continue; }
      const row = timing.methods[name] = {calls: 0, total_ms: 0, max_ms: 0, slow_calls: 0};
      try {
        Object.defineProperty(proto, name, {
          configurable: true, writable: true, value: function (...args) {
            const start = performance.now();
            try { return Reflect.apply(original, this, args); }
            finally {
              const ms = performance.now() - start;
              row.calls++;
              row.total_ms += ms;
              row.max_ms = Math.max(ms, row.max_ms);
              if (ms >= timing.slow_threshold_ms) {
                row.slow_calls++;
                const event = {method: name, start_ms: start, elapsed_ms: ms,
                  observed_process_frame: window.cybersand?.process_frames ?? null};
                if (name === 'getShaderParameter' || name === 'getProgramParameter')
                  event.parameter = typeof args[1] === 'number' ? args[1] : null;
                if (timing.slow_calls.length >= 512) {
                  timing.slow_calls.shift(); timing.dropped_slow_calls++;
                }
                timing.slow_calls.push(event);
              }
            }
          }
        });
        timing.installed.push(name);
      } catch (error) { timing.refused.push(name + ': ' + String(error)); }
    }
  });
}
