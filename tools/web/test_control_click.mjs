import assert from 'node:assert/strict';
import {test} from 'node:test';
import {prepareControlClick} from './control_click.mjs';
import {downloadWithClick,fileChooserWithClick} from './download_click_diagnostics.mjs';

function canvasPage({clipped=false}={}) {
  const calls=[],control={text:'Save named profile…',path:'/save',disabled:false,
    rect:[100,clipped?924:300,140,26],clip_rect:[100,215,1243,701],scroll_rect:[100,215,1243,701]};
  const state={controls:[control],viewport:[1600,1000],process_frames:10};
  const page={
    waitForFunction:async()=>{calls.push('observation');},
    evaluate:async fn=>fn.toString().includes('process_frames')?state.process_frames:state,
    locator:()=>({boundingBox:async()=>({x:20,y:30,width:800,height:500})}),
    mouse:{move:async()=>calls.push('move'),wheel:async()=>{calls.push('wheel');control.rect[1]=728;},
      click:async(x,y)=>{calls.push(['click',x,y]);}},
    waitForEvent:async(name,options)=>{calls.push(['event',name,options.timeout]);return {kind:name};},
  };
  return {page,calls,control};
}

test('clipped control is prepared before bounded event registration and activated exactly once',async()=>{
  const {page,calls}=canvasPage({clipped:true}),report={};
  let remaining=900000;
  const click=await prepareControlClick({pattern:/^Save named profile/,page,report,deadline:()=>remaining});
  assert.equal(calls.includes('wheel'),true);
  assert.equal(calls.some(row=>Array.isArray(row)),false);
  // Preparation consumes route time. The event bound is recomputed afterwards,
  // so preparation cannot enlarge the remaining original case deadline.
  remaining=8245;
  const event=await downloadWithClick({page,report,click,label:'profile.json',options:{timeout:Math.min(remaining,30000)}});
  assert.equal(event.kind,'download');
  assert.deepEqual(calls.filter(row=>Array.isArray(row)),[['event','download',8245],['click',105,400.5]]);
  assert.equal(report.control_scroll_actions.length,1);
});

test('file chooser uses the same prepared single click and keeps its original event limit',async()=>{
  const {page,calls}=canvasPage(),report={};
  const click=await prepareControlClick({pattern:/^Save named profile/,page,report,deadline:()=>900000});
  const chooser=await fileChooserWithClick({page,report,click,label:'start.cybersand',options:{timeout:30000}});
  assert.equal(chooser.kind,'filechooser');
  assert.deepEqual(calls.filter(row=>Array.isArray(row)),[['event','filechooser',30000],['click',105,186.5]]);
  assert.equal(report.filechooser_click_diagnostics.attempts[0].outcome,'completed');
});

test('preparation refuses fully clipped controls instead of activating an unrelated coordinate',async()=>{
  const {page,calls,control}=canvasPage();
  control.rect=[100,300,140,26];control.clip_rect=[100,215,0,701];
  await assert.rejects(prepareControlClick({pattern:/^Save/,page,report:{},deadline:()=>900000}),/no visible scroll surface/);
  assert.equal(calls.some(row=>Array.isArray(row)),false);
});

test('prepared action refuses reuse and refuses activation after the original route expires',async()=>{
  const first=canvasPage();
  const once=await prepareControlClick({pattern:/^Save/,page:first.page,report:{},deadline:()=>900000});
  await once();await assert.rejects(once(),/single-use/);
  assert.equal(first.calls.filter(row=>Array.isArray(row)&&row[0]==='click').length,1);
  const second=canvasPage();let remaining=900000;
  const expired=await prepareControlClick({pattern:/^Save/,page:second.page,report:{},deadline:()=>remaining});
  remaining=1;
  await assert.rejects(expired(),/Original route deadline exhausted/);
  assert.equal(second.calls.some(row=>Array.isArray(row)),false);
});
