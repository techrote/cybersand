self.onmessage = async ({data}) => {
  let phase = 'import';
  const runtime = {cross_origin_isolated: crossOriginIsolated,
    shared_array_buffer_available: typeof SharedArrayBuffer !== 'undefined'};
  try {
    const pkg = await import('./pkg/rapier_threads.js');
    phase = 'instantiate';
    self.postMessage({type: 'progress', phase, runtime});
    const exports = await pkg.default();
    runtime.shared_memory = typeof SharedArrayBuffer !== 'undefined' && exports.memory.buffer instanceof SharedArrayBuffer;
    runtime.initial_memory_bytes = exports.memory.buffer.byteLength;
    phase = 'init_thread_pool';
    self.postMessage({type: 'progress', phase, runtime});
    await pkg.initThreadPool(data.threads);
    phase = 'rapier_probe';
    self.postMessage({type: 'progress', phase, runtime});
    const start = performance.now();
    const probe = JSON.parse(pkg.runProbe());
    runtime.elapsed_probe_ms = performance.now() - start;
    runtime.final_memory_bytes = exports.memory.buffer.byteLength;
    self.postMessage({type: 'result', status: 'completed', phase, runtime, probe});
  } catch (error) {
    self.postMessage({type: 'error', status: 'refused', phase, runtime,
      error: {name: error?.name, message: String(error?.message ?? error), stack: error?.stack}});
  }
};
