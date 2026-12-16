// Public Playwright subscription, installed before navigation. This observer
// neither accepts a chooser nor substitutes for an action's bounded event wait.
export function installEarlyFileChooserSubscription(page,report) {
  const state=report.early_file_chooser_subscription={
    enabled:true,events_observed:0,dropped_events:0,retired:false,
    scope:'Public filechooser listener before navigation; every action retains its original bounded wait, one real click and file/identity checks.'};
  const observed=()=>{
    if(state.events_observed<128)++state.events_observed;
    else ++state.dropped_events;
  };
  page.on('filechooser',observed);
  return ()=>{
    if(state.retired)return;
    state.retired=true;page.off('filechooser',observed);
  };
}
