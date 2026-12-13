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
var config: Dictionary = {}
func _initialize() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--config="):
            var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(argument.trim_prefix("--config=")))
            if decoded is Dictionary: config = decoded
    if not config.has_all(["receipt", "finish"]):
        push_error("Missing memory fixture command-line configuration")
        quit(2)
        return
    var receipt := FileAccess.open(str(config.receipt), FileAccess.WRITE)
    if receipt == null:
        push_error("Memory identity receipt could not open: " + str(FileAccess.get_open_error()))
        quit(2)
        return
    receipt.store_string(JSON.stringify({"pid":OS.get_process_id(), "executable":OS.get_executable_path()}))
    receipt.close()
func _process(_delta: float) -> bool:
    if not config.is_empty() and (FileAccess.file_exists(str(config.finish)) or Time.get_ticks_msec() - started > 45000):
        quit(0)
    return false
"""
        # Keep the complete Windows fixture, child output and identity record in
        # the existing uploaded campaign evidence. A failed assertion must not
        # discard the diagnostic that explains a missing readiness receipt.
        evidence = root / 'build/rapier-production-app/process-memory-tests'
        evidence.mkdir(parents=True, exist_ok=True)
        directory = Path(tempfile.mkdtemp(prefix='official-wrapper-', dir=evidence))
        receipt, finish = directory / 'engine.json', directory / 'finish'
        config_path = directory / 'config.json'
        (directory / 'project.godot').write_text('config_version=5\n')
        (directory / 'memory.gd').write_text(script)
        config_path.write_text(json.dumps({'receipt': receipt.as_posix(), 'finish': finish.as_posix()}))
        command = [str(console), '--headless', '--audio-driver', 'Dummy', '--path', str(directory),
                   '--script', 'res://memory.gd', '--', '--config=' + config_path.as_posix()]
        started = time.monotonic()
        sample, proof, timed_out = {}, {}, False
        wrong_sample, wrong_proof, wrapper_control_live = None, {}, False
        with (directory / 'stdout.txt').open('wb') as out, (directory / 'stderr.txt').open('wb') as err:
            with subprocess.Popen(command, stdout=out, stderr=err, cwd=directory) as process:
                sampler = engine.EngineSampler(process.pid, target, receipt)
                try:
                    # This is a bounded cold-start handshake, outside every
                    # physics measurement. Identity and memory predicates stay exact.
                    deadline = time.monotonic() + 30
                    while process.poll() is None and time.monotonic() < deadline:
                        sample = sampler.sample()
                        if sample or sampler.refused:
                            break
                        time.sleep(.02)
                    # Exercise the wrapper refusal while the actual pair is live,
                    # then assert only after all child diagnostics are retained.
                    wrapper_control_live = process.poll() is None
                    wrong_receipt = directory / 'wrong.json'
                    wrong_receipt.write_text(json.dumps({'pid': process.pid, 'executable': target['path']}))
                    wrong = engine.EngineSampler(process.pid, target, wrong_receipt)
                    try:
                        wrong_sample = wrong.sample()
                        wrong_proof = dict(wrong.proof)
                    finally:
                        wrong.close()
                finally:
                    proof = dict(sampler.proof)
                    sampler.close()
                    finish.write_text('complete')
                    try:
                        process.wait(timeout=15)
                    except subprocess.TimeoutExpired:
                        timed_out = True
                        process.kill()  # Pinned wrapper closes its child-process job.
                        process.wait(timeout=10)
                    record = {'command': command, 'launcher_pid': process.pid,
                        'returncode': process.returncode, 'timed_out': timed_out,
                        'natural_completion': process.returncode == 0 and not timed_out,
                        'elapsed_seconds': time.monotonic() - started,
                        'handshake_limit_seconds': 30, 'memory': sample, 'proof': proof,
                        'identity_receipt_observed': receipt.is_file(),
                        'wrapper_control_live': wrapper_control_live,
                        'wrapper_control_memory': wrong_sample, 'wrapper_control_proof': wrong_proof,
                        'fixture_sha256': engine.digest(directory / 'memory.gd')}
                    (directory / 'process.json').write_text(json.dumps(record, indent=2) + '\n')
        stdout = (directory / 'stdout.txt').read_text(errors='replace')
        stderr = (directory / 'stderr.txt').read_text(errors='replace')
        diagnostic = json.dumps(record) + '\n' + stdout + stderr
        self.assertTrue(record['natural_completion'], diagnostic)
        self.assertNotIn('SCRIPT ERROR:', stdout + stderr, diagnostic)
        self.assertNotIn('ERROR:', stdout + stderr, diagnostic)
        self.assertTrue(sample, diagnostic)
        self.assertTrue(proof['authenticated'], diagnostic)
        self.assertNotEqual(proof['engine_pid'], record['launcher_pid'])
        self.assertEqual(proof['engine_executable_sha256'], target['sha256'])
        self.assertGreater(sample['peak_working_set_bytes'], 0)
        identity = json.loads(receipt.read_text())
        self.assertEqual(identity['pid'], proof['engine_pid'])
        self.assertEqual(engine.canonical(identity['executable']), target['path'])
        self.assertTrue(wrapper_control_live, diagnostic)
        self.assertEqual(wrong_sample, {})
        self.assertFalse(wrong_proof['authenticated'])
        print('WINDOWS_ENGINE_MEMORY_ACTUAL ' + json.dumps({'proof': proof, 'memory': sample,
            'natural_completion': True, 'evidence': str(directory)}))

if __name__=='__main__':unittest.main()
