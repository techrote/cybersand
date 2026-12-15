import assert from 'node:assert/strict';
import {test} from 'node:test';
import {installFileTransportObservation} from './file_transport_observation.mjs';

test('passive observations distinguish trusted canvas input, native file input and pending chooser without file data',()=>{
  const callbacks=new Map(),removed=[];let mutation,disconnected=0;
  const input={tagName:'INPUT',type:'file',nodeType:1,isConnected:true};
  // Accessing any file payload/identity is a diagnostic failure.
  for(const key of ['value','files','name'])Object.defineProperty(input,key,{get(){throw Error('private file data');}});
  const fakeDocument={visibilityState:'visible',hasFocus:()=>true,querySelectorAll:()=>[input],
    addEventListener:(kind,fn,options)=>{assert.deepEqual(options,{capture:true,passive:true});callbacks.set(kind,fn);},
    removeEventListener:(kind,fn,capture)=>{assert.equal(capture,true);removed.push(kind);}};
  const saved={window:globalThis.window,document:globalThis.document,MutationObserver:globalThis.MutationObserver};
  globalThis.window={CyberSandPlatform:{sequence:7,pending:{element:input}}};
  globalThis.document=fakeDocument;
  globalThis.MutationObserver=class{constructor(fn){mutation=fn;}observe(doc,options){assert.equal(doc,fakeDocument);assert.deepEqual(options,{childList:true,subtree:true});}disconnect(){++disconnected;}};
  try{
    installFileTransportObservation();
    callbacks.get('click')({target:{tagName:'CANVAS'},isTrusted:true,clientX:525,clientY:828});
    mutation([{addedNodes:[input]}]);
    callbacks.get('click')({target:input,isTrusted:false});
    callbacks.get('cancel')({target:input,type:'cancel',isTrusted:true});
    const result=window.__cybersandFileTransportObservation.snapshot();
    assert.deepEqual(result.events.map(row=>[row.kind,row.target,row.trusted]),
      [['click','canvas',true],['file-input-added',undefined,undefined],['click','file-input',false],['cancel',undefined,true]]);
    assert.equal(result.current.platform_pending,true);
    assert.equal(result.current.platform_sequence,7);
    assert.equal(result.current.pending_input_connected,true);
    assert.equal(result.current.file_input_count,1);
    assert.deepEqual(result.events[0].point,[525,828]);
    for(let index=0;index<130;index++)callbacks.get('click')({target:input,isTrusted:false});
    const capped=window.__cybersandFileTransportObservation.snapshot();
    assert.equal(capped.events.length,128);assert.equal(capped.retired,true);
    assert.equal(disconnected,1);assert.deepEqual(removed,['click','change','cancel']);
    assert.ok(capped.dropped>0);
    assert.equal(window.CyberSandPlatform.sequence,7);
    assert.equal(window.CyberSandPlatform.pending.element,input);
  }finally{Object.assign(globalThis,saved);}
});
