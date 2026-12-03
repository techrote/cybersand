"""Engine identity controls plus actual Windows descendant/handle execution."""
import ctypes
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
import windows_engine_memory as engine

class FakeInspection:
    def __init__(self,image):
        self.image_path,self.parent_pid=image,7
        self.closed,self.opens,self.samples=[],[],0
        self.child_created=10
    def open(self,pid):self.opens.append(pid);return pid+1000
    def close(self,handle):self.closed.append(handle)
    def parent(self,pid):return self.parent_pid
    def image(self,handle):return self.image_path
    def created(self,handle):return self.child_created if handle==1008 else 5
    def memory(self,handle):self.samples+=1;return {'peak_working_set_bytes':7*1024**3}

class EngineIdentityTests(unittest.TestCase):
    def setUp(self):
        self.directory=tempfile.TemporaryDirectory();self.root=Path(self.directory.name)
        self.exe=self.root/'engine.exe';self.exe.write_bytes(b'bound engine')
        self.receipt=self.root/'identity.json';self.receipt.write_text(json.dumps({'pid':8,'executable':str(self.exe)}))
        self.target={'path':engine.canonical(self.exe),'sha256':engine.digest(self.exe)};self.api=FakeInspection(str(self.exe))
    def tearDown(self):self.directory.cleanup()
    def sampler(self,launcher=7):return engine.EngineSampler(launcher,self.target,self.receipt,self.api)
    def test_retains_authenticated_child_handle_and_closes_once(self):
        s=self.sampler();self.assertEqual(s.sample(),{'peak_working_set_bytes':7*1024**3});self.assertTrue(s.proof['authenticated']);self.assertEqual(s.proof['engine_pid'],8);self.assertEqual(self.api.closed,[1007]);s.sample();self.assertEqual(self.api.opens,[8,7]);s.close();s.close();self.assertEqual(self.api.closed,[1007,1008]);self.assertEqual(s.sample(),{})
    def test_wrapper_identity_is_not_engine_memory(self):
        s=self.sampler(8);self.assertEqual(s.sample(),{});self.assertIn('Console launcher',s.proof['unavailable_reason']);self.assertEqual(self.api.opens,[])
    def test_unrelated_process_cannot_substitute_engine(self):
        self.api.parent_pid=44;s=self.sampler();self.assertEqual(s.sample(),{});self.assertEqual(set(self.api.closed),{1007,1008});self.assertEqual(self.api.samples,0)
    def test_actual_image_must_match_receipt_and_pin(self):
        wrong=self.root/'other.exe';wrong.write_bytes(b'wrong');self.api.image_path=str(wrong);s=self.sampler();self.assertEqual(s.sample(),{});self.assertEqual(set(self.api.closed),{1007,1008})
    def test_child_must_follow_launcher_lifetime(self):
        self.api.child_created=1;s=self.sampler();self.assertEqual(s.sample(),{});self.assertIn('predates',s.proof['unavailable_reason']);self.assertEqual(set(self.api.closed),{1007,1008})
    def test_missing_and_incomplete_receipts_are_explicitly_unavailable(self):
        self.receipt.unlink();s=self.sampler();self.assertEqual(s.sample(),{});self.receipt.write_text('{');self.assertEqual(s.sample(),{});self.assertFalse(s.proof['authenticated']);self.receipt.write_text(json.dumps({'pid':8,'executable':str(self.exe)}));self.assertTrue(s.sample());s.close()
    def test_pinned_pair_hashes_cannot_follow_altered_executable(self):
        console=self.root/'engine_console.exe';console.write_bytes(b'console');lock=self.root/'pin.json';lock.write_text(json.dumps({'official_reference':{'gui':self.exe.name,'console':console.name,'gui_sha256':engine.digest(self.exe),'console_sha256':engine.digest(console)}}));self.assertEqual(engine.official_target(console,lock),self.target);self.exe.write_bytes(b'altered engine')
        with self.assertRaises(ValueError):engine.official_target(console,lock)
    def test_duplicate_and_boolean_pid_refused(self):
        for payload in ['{"pid":8,"pid":8,"executable":"x"}',json.dumps({'pid':True,'executable':str(self.exe)})]:
            self.receipt.write_text(payload);self.assertEqual(self.sampler().sample(),{})
        self.assertEqual(self.api.samples,0)

@unittest.skipUnless(os.name=='nt','Actual Windows child-process APIs require Windows')
class WindowsEngineIdentityTests(unittest.TestCase):
    def test_real_descendant_identity_negative_controls_and_handle_lifetime(self):
        api=engine.WindowsInspection();self.assertEqual(ctypes.sizeof(engine.ProcessEntry32W),568);k=api.kernel
        k.GetCurrentProcess.argtypes,k.GetCurrentProcess.restype=[],ctypes.c_void_p
        k.GetProcessHandleCount.argtypes=[ctypes.c_void_p,ctypes.POINTER(ctypes.c_uint32)];k.GetProcessHandleCount.restype=ctypes.c_int
        def count():
            value=ctypes.c_uint32();self.assertTrue(k.GetProcessHandleCount(k.GetCurrentProcess(),ctypes.byref(value)));return value.value
        with tempfile.TemporaryDirectory()as temporary,subprocess.Popen([sys.executable,'-c','import sys; sys.stdin.read(1)'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)as child:
            receipt=Path(temporary)/'identity.json';receipt.write_text(json.dumps({'pid':child.pid,'executable':sys.executable}));target={'path':engine.canonical(sys.executable),'sha256':engine.digest(sys.executable)};before=count()
            try:
                for _ in range(100):
                    sampler=engine.EngineSampler(os.getpid(),target,receipt,api)
                    try:
                        self.assertGreater(sampler.sample()['peak_working_set_bytes'],0);self.assertEqual(sampler.proof['observed_parent_pid'],os.getpid())
                    finally:sampler.close()
                self.assertEqual(count(),before,'Authenticated engine sampling retained process or snapshot handles')
                receipt.write_text(json.dumps({'pid':os.getpid(),'executable':sys.executable}));wrong=engine.EngineSampler(child.pid,target,receipt,api)
                try:
                    self.assertEqual(wrong.sample(),{});self.assertIn('not the launched',wrong.proof['unavailable_reason'])
                finally:wrong.close()
                self.assertEqual(count(),before)
            finally:
                child.communicate('x',timeout=10)
            self.assertEqual(child.returncode,0)

    def test_actual_official_console_wrapper_binds_gui_engine(self):
        console = Path(os.environ['GODOT_BIN'])
        root = Path(__file__).resolve().parents[2]
        target = engine.official_target(console, root / 'third_party/workbench-godot.lock.json')
        script = """extends SceneTree
var started: int = Time.get_ticks_msec()
func _initialize() -> void:
    var receipt := FileAccess.open(OS.get_environment("CYBERSAND_MEMORY_TEST_RECEIPT"), FileAccess.WRITE)
    receipt.store_string(JSON.stringify({"pid":OS.get_process_id(), "executable":OS.get_executable_path()}))
    receipt.close()
func _process(_delta: float) -> bool:
    if FileAccess.file_exists(OS.get_environment("CYBERSAND_MEMORY_TEST_FINISH")) or Time.get_ticks_msec() - started > 10000:
        quit(0)
    return false
"""
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            receipt, finish = directory / 'engine.json', directory / 'finish'
            (directory / 'project.godot').write_text('config_version=5\n')
            (directory / 'memory.gd').write_text(script)
            env = dict(os.environ, CYBERSAND_MEMORY_TEST_RECEIPT=str(receipt), CYBERSAND_MEMORY_TEST_FINISH=str(finish))
            command = [str(console), '--headless', '--audio-driver', 'Dummy', '--path', str(directory), '--script', 'res://memory.gd']
            with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, cwd=directory, env=env) as process:
                sampler = engine.EngineSampler(process.pid, target, receipt)
                sample = {}
                try:
                    deadline = time.monotonic() + 10
                    while process.poll() is None and time.monotonic() < deadline:
                        sample = sampler.sample()
                        if sample:
                            break
                        time.sleep(.02)
                    self.assertTrue(sample, sampler.proof)
                    self.assertTrue(sampler.proof['authenticated'])
                    self.assertNotEqual(sampler.proof['engine_pid'], process.pid)
                    self.assertEqual(sampler.proof['engine_executable_sha256'], target['sha256'])
                    self.assertGreater(sample['peak_working_set_bytes'], 0)
                    # Supplying the real wrapper PID cannot become an engine sample.
                    wrong_receipt = directory / 'wrong.json'
                    wrong_receipt.write_text(json.dumps({'pid': process.pid, 'executable': target['path']}))
                    wrong = engine.EngineSampler(process.pid, target, wrong_receipt)
                    self.assertEqual(wrong.sample(), {})
                    wrong.close()
                    print('WINDOWS_ENGINE_MEMORY_ACTUAL ' + json.dumps({'proof': sampler.proof, 'memory': sample}))
                finally:
                    sampler.close()
                    finish.write_text('complete')
                    stdout, stderr = process.communicate(timeout=15)
                self.assertEqual(process.returncode, 0, stdout + stderr)
                self.assertNotIn('SCRIPT ERROR:', stdout + stderr)

if __name__=='__main__':unittest.main()
