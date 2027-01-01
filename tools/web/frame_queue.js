// The offscreen Emscripten blit is the only producer. Bound the number of
// submitted frames without waiting synchronously on either GPU or compositor.
// Keep the engine's own rAF implementation (including XR) and callback intact.
if (typeof window !== 'undefined') (() => {
  const queue = [];
  const requested = new URLSearchParams(location.search).get('gpu');
  let enabled = requested !== 'stock';
  let submitted = 0, retired = 0, deferred = 0, peak = 0, fallback = '';
  function stop(reason) {
    enabled = false;
    fallback = reason;
    for (const entry of queue.splice(0)) entry.gl.deleteSync(entry.sync);
  }
  function commit(gl) {
    submitted++;
    if (!enabled) return;
    // If this template isn't driving rAF or its context changes, retain the
    // command query. Never accumulate an unbounded list of unsignalled fences.
    if (queue.length >= 2 || (queue.length && queue[0].gl !== gl))
      return stop('scheduler or context changed');
    const sync = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
    if (!sync) return stop('fence unavailable');
    gl.flush();
    queue.push({gl, sync, at:performance.now()});
    peak = Math.max(peak,queue.length);
  }
  function schedule(raf, run) {
    if (!enabled || queue.length < 2) return raf(run);
    return raf(function poll(time) {
      if (queue.length >= 2) {
        const {gl, sync, at} = queue[0];
        const status = gl.clientWaitSync(sync, 0, 0);
        if (status === gl.TIMEOUT_EXPIRED && performance.now() - at < 2000) {
          deferred++;
          return raf(poll);
        }
        if (status === gl.ALREADY_SIGNALED || status === gl.CONDITION_SATISFIED) {
          gl.deleteSync(queue.shift().sync);
          retired++;
        } else stop('fence stalled or failed');
      }
      return run(time);
    });
  }
  Object.defineProperty(window,'CyberSandFrames',{value:Object.freeze({
    scissor:gl => enabled ? gl.isEnabled(3089) : gl.getParameter(3089),
    commit, schedule,
    snapshot:() => ({mode:enabled?'bounded':'stock',submitted,retired,deferred,peak,
      pending:queue.length,fallback})
  })});
})();
