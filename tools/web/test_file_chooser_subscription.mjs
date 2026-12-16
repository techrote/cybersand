import assert from 'node:assert/strict';
import {EventEmitter} from 'node:events';
import {test} from 'node:test';
import {installEarlyFileChooserSubscription} from './file_chooser_subscription.mjs';
import {fileChooserWithClick} from './download_click_diagnostics.mjs';

test('early public subscription observes only; original bounded event and single click still acknowledge',async()=>{
  const page=new EventEmitter(),report={},calls=[];
  const retire=installEarlyFileChooserSubscription(page,report);
  const options={timeout:8245},chooser={setFiles(){throw Error('subscription must not accept files');}};
  page.waitForEvent=(name,received)=>{
    assert.equal(name,'filechooser');assert.equal(received,options);calls.push('bounded-event');
    return new Promise(resolve=>page.once(name,resolve));
  };
  const value=await fileChooserWithClick({page,report,options,label:'profile.json',click:()=>{
    calls.push('one-click');page.emit('filechooser',chooser);
  }});
  assert.equal(value,chooser);assert.deepEqual(calls,['bounded-event','one-click']);
  assert.equal(report.early_file_chooser_subscription.events_observed,1);
  for(let index=0;index<130;index++)page.emit('filechooser',chooser);
  assert.equal(report.early_file_chooser_subscription.events_observed,128);
  assert.equal(report.early_file_chooser_subscription.dropped_events,3);
  retire();retire();assert.equal(page.listenerCount('filechooser'),0);
  assert.equal(report.early_file_chooser_subscription.retired,true);
});
