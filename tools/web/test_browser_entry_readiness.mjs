import assert from 'node:assert/strict';
import test from 'node:test';
import vm from 'node:vm';
import {ordinaryBrowserEntryReady} from './browser_entry_readiness.mjs';

const observed=(options={})=>{
  const canvas={getBoundingClientRect:()=>({x:0,y:0,width:options.hidden?0:1600,height:1000})};
  const window={cybersand:{scene:options.scene??'res://feature_launcher.tscn',process_frames:options.frames??23}};
  if(!options.legacy)window.CyberSandStartup={snapshot:()=>options.state??{phase:'ready',terminal:true}};
  const document={querySelector:()=>options.missing?null:canvas,elementFromPoint:()=>options.splash?{}:canvas};
  return vm.runInNewContext('('+ordinaryBrowserEntryReady.toString()+')('+JSON.stringify(options.suffix??'feature_launcher.tscn')+')',{window,document});
};

test('native launcher observations alone cannot admit an interaction through startup splash',()=>{
  assert.equal(observed({state:{phase:'preparing',terminal:false}}),false);
  assert.equal(observed({state:{phase:'ready',terminal:false}}),false);
  assert.equal(observed({splash:true}),false);
  assert.equal(observed(),true);
});

test('terminal refusal and invalid or unacknowledged startup remain unready',()=>{
  for(const phase of ['busy','failed','timeout','unsupported'])
    assert.equal(observed({state:{phase,terminal:true}}),false);
  assert.equal(observed({state:{}}),false);
  assert.equal(observed({missing:true}),false);
  assert.equal(observed({hidden:true}),false);
});

test('legacy scenes still require live native frames and pointer-reachable canvas',()=>{
  assert.equal(observed({legacy:true}),true);
  assert.equal(observed({legacy:true,splash:true}),false);
  assert.equal(observed({frames:4}),false);
  assert.equal(observed({scene:'res://main.tscn'}),false);
  assert.equal(observed({scene:'res://goblin.tscn',suffix:'goblin.tscn'}),true);
});
