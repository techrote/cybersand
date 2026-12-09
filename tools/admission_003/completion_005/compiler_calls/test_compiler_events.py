#!/usr/bin/env python3
"""Adverse controls for captured-event custody; no simulated compiler evidence."""
from __future__ import annotations
import copy,hashlib,json,tempfile,unittest
from pathlib import Path
from read_compiler_events import read_events
RAW=b'unit fixture f_m_material_colour; not an executed shader'
class Reader(unittest.TestCase):
    def setUp(self):
        self.area=tempfile.TemporaryDirectory();self.root=Path(self.area.name)
        self.rows=[{'event':'process_begin','pid':41,'qpc':100,'qpc_frequency':1000,'debug_heap_policy':'_NO_DEBUG_HEAP=1','executable':'C:/engine/Godot_v4.7-stable_win64.exe'},
          {'event':'compiler_loaded','path':'C:/Windows/System32/D3DCompiler_47.dll','entry_rva':1234,'qpc':110},
          {'event':'compile_begin','index':0,'thread':51,'qpc':120,'input':'call-000.hlsl','input_bytes':len(RAW),'input_sha256':hashlib.sha256(RAW).hexdigest(),'entry':'main','profile':'ps_5_0','flags':49152,'flags2':0,'macros':[{'name':'ANGLE_ENABLE_LOOP_FLATTEN','definition':'1'}]},
          {'event':'compile_end','index':0,'thread':51,'qpc':100120,'hresult':0,'wall_seconds':100.0,'compiler_thread_user_seconds':89.0,'compiler_thread_kernel_seconds':1.0,'process_user_seconds':94.0,'process_kernel_seconds':2.0,'observed_debug_event_handler_seconds':.012},
          {'event':'compiler_unloaded','qpc':100130},
          {'event':'process_end','pid':41,'natural_exit':True,'exit_code':1,'compiler_calls':1,'retained_input_bytes':len(RAW),'wall_seconds':101.0,'debug_event_handler_seconds':.025}]
        (self.root/'call-000.hlsl').write_bytes(RAW)
    def tearDown(self):self.area.cleanup()
    def read(self):
        (self.root/'events.jsonl').write_text(''.join(json.dumps(x)+'\n' for x in self.rows));return read_events(self.root)
    def reject(self):
        with self.assertRaises((ValueError,KeyError)):self.read()
    def test_natural_failure_is_observed_not_admitted(self):
        r=self.read();self.assertEqual(r['termination']['exit_code'],1);self.assertFalse(r['application_admission']);self.assertEqual(len(r['palette_calls']),1)
    def test_missing_heap_policy(self):del self.rows[0]['debug_heap_policy'];self.reject()
    def test_missing_end(self):self.rows.pop();self.reject()
    def test_duplicate_begin(self):self.rows.insert(3,copy.deepcopy(self.rows[2]));self.reject()
    def test_missing_return(self):self.rows.pop(3);self.reject()
    def test_wrong_thread(self):self.rows[3]['thread']=52;self.reject()
    def test_changed_same_size_input(self):(self.root/'call-000.hlsl').write_bytes(RAW[:-1]+b'X');self.reject()
    def test_wrong_bytes(self):self.rows[2]['input_bytes']+=1;self.reject()
    def test_stale_extra_input(self):(self.root/'call-001.hlsl').write_bytes(RAW);self.reject()
    def test_wrong_compiler(self):self.rows[1]['path']='C:/other/D3DCompiler_47.dll';self.reject()
    def test_reversed_time(self):self.rows[3]['qpc']=119;self.reject()
    def test_unbound_duration(self):self.rows[3]['wall_seconds']=99;self.reject()
    def test_nonfinite_cpu(self):self.rows[3]['process_user_seconds']=float('nan');self.reject()
    def test_excess_thread_cpu(self):self.rows[3]['compiler_thread_user_seconds']=95;self.reject()
    def test_handler_duration_outside_call(self):self.rows[3]['observed_debug_event_handler_seconds']=101;self.reject()
    def test_observer_failure(self):self.rows.insert(-1,{'event':'observer_failure','reason':'control'});self.reject()
    def test_unsafe_input(self):self.rows[2]['input']='../call-000.hlsl';self.reject()
    def test_active_unload(self):self.rows.insert(3,self.rows.pop(4));self.reject()
    def test_call_after_unload(self):self.rows.insert(2,{'event':'compiler_unloaded','qpc':115});self.reject()
    def test_wrong_pid(self):self.rows[-1]['pid']=42;self.reject()
    def test_non_natural_termination(self):self.rows[-1]['natural_exit']=False;self.reject()
    def test_wrong_population(self):self.rows[-1]['compiler_calls']=2;self.reject()
    def test_duplicate_module(self):self.rows.insert(2,copy.deepcopy(self.rows[1]));self.reject()
    def test_unknown_event(self):self.rows.insert(-1,{'event':'silently_accepted'});self.reject()
if __name__=='__main__':unittest.main()
