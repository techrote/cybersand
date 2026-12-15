// Harness-only custody. Start the original bounded event wait before the same
// real UI click, and observe both promises immediately: either may fail while
// the other is still pending. No retry, replacement input or added time budget.
async function eventWithClick({page, report, options, click, label, eventName,
  now = () => performance.now()}) {
  const begun = now();
  const evidence = report[eventName === 'download' ? 'download_click_diagnostics' : 'filechooser_click_diagnostics'] ||= {
    schema: 'cybersand-' + eventName + '-click-diagnostics-v1',
    clock: 'Node performance.now; elapsed fields are relative to each attempt',
    attempts: [],
  };
  // These are finite scenario file calls, not a browser event stream.
  const attempt = {label, started_ms: begun, timeout_ms: options.timeout,
    event_status: 'pending', click_status: 'not-started', outcome: 'pending'};
  evidence.attempts.push(attempt);
  const elapsed = () => now() - begun;
  const observe = (pending, kind) => Promise.resolve(pending).then(value => {
    attempt[kind + '_status'] = 'completed';
    attempt[kind + '_finished_ms'] = elapsed();
    return value;
  }, error => {
    attempt[kind + '_status'] = 'failed';
    attempt[kind + '_finished_ms'] = elapsed();
    attempt[kind + '_error'] = String(error).slice(0, 2048);
    throw error;
  });
  try {
    let pending;
    try {
      pending = page.waitForEvent(eventName, options);
    } catch (error) {
      attempt.event_status = 'failed';
      attempt.event_finished_ms = elapsed();
      attempt.event_error = String(error).slice(0, 2048);
      throw error;
    }
    const event = observe(pending, 'event');
    const clicked = observe(Promise.resolve().then(() => {
      attempt.click_started_ms = elapsed();
      attempt.click_status = 'pending';
      return click();
    }), 'click');
    const [download] = await Promise.all([event, clicked]);
    attempt.outcome = 'completed';
    return download;
  } catch (error) {
    attempt.outcome = 'failed';
    attempt.failed_ms = elapsed();
    // Keep the actual first error object/stack. The other promise already has
    // rejection handlers; its later failure cannot escape or become a pass.
    throw error;
  }
}

export const downloadWithClick = options => eventWithClick({...options,eventName:'download'});
export const fileChooserWithClick = options => eventWithClick({...options,eventName:'filechooser'});
