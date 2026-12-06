import ast
from datetime import datetime, timezone
import gzip
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET
import hosted_startup as diagnostic
import owned_trace as trace

def event(provider, opcode, seconds, **data):
    root = ET.Element('Event'); system = ET.SubElement(root, 'System')
    ET.SubElement(system, 'Provider', Guid='{' + provider + '}')
    ET.SubElement(system, 'Opcode').text = str(opcode)
    ET.SubElement(system, 'TimeCreated', SystemTime=datetime.fromtimestamp(seconds, timezone.utc).isoformat())
    ET.SubElement(system, 'Execution', ProcessID='9999', ThreadID='9998')
    values = ET.SubElement(root, 'EventData')
    for name, value in data.items(): ET.SubElement(values, 'Data', Name=name).text = str(value)
    return ET.tostring(root, encoding='unicode')

def process(pid, parent, time, image='cmd.exe'):
    return event(trace.PROCESS, 1, time, ProcessId=pid, ParentId=parent, ImageFileName=image,
        UniqueProcessKey=f'key-{pid}-{time}', CommandLine='PRIVATE_NOT_FOR_EXPORT', UserSID='PRIVATE_SID')

def thread(pid, tid, time): return event(trace.THREAD, 1, time, ProcessId=pid, TThreadId=tid)
def sample(tid, time): return event(trace.PERF, 46, time, ThreadId=tid, InstructionPointer='0x1010')

class OwnedTraceTests(unittest.TestCase):
    def project(self, rows):
        with tempfile.TemporaryDirectory() as temp:
            xml, out = Path(temp) / 'private.xml', Path(temp) / 'owned.jsonl.gz'
            xml.write_text('<Events>' + ''.join(rows) + '</Events>', encoding='utf-8')
            result = trace.project(xml, out, 10, 7, 0, 10, trace.loss_counters('Events Lost: 0\nBuffers Lost: 0'))
            text = gzip.decompress(out.read_bytes()).decode('utf-8')
            self.assertNotIn('PRIVATE', text)
            return result, [json.loads(line) for line in text.splitlines()]

    def test_only_descendants_and_owned_switch_side(self):
        result, rows = self.project([process(10, 7, 1), process(20, 10, 2, 'Godot.exe'),
            process(90, 80, 2.1, 'PRIVATE.exe'), thread(20, 30, 2.2), thread(90, 91, 2.3),
            sample(30, 2.4), sample(91, 2.5),
            event(trace.THREAD, 36, 2.6, OldThreadId=30, NewThreadId=91, OldThreadWaitReason='Executive'),
            event(trace.STACK, 32, 2.7, StackProcess=20, StackThread=30, Stack1='0x1010')])
        self.assertEqual([p['pid'] for p in result['owned_processes']], [10, 20])
        self.assertEqual(result['event_counts'], {'sample': 1, 'switch_old': 1, 'stack': 1})
        self.assertNotIn('91', json.dumps(rows))

    def test_missing_stop_excludes_reused_pid_and_new_children(self):
        result, rows = self.project([process(10, 7, 1), process(20, 10, 2), thread(20, 30, 2.1),
            sample(30, 2.5), process(20, 900, 3, 'PRIVATE.exe'), thread(20, 31, 3.1),
            process(21, 20, 3.2, 'PRIVATE.exe'), sample(30, 3.3), sample(31, 3.4)])
        self.assertEqual([p['pid'] for p in result['owned_processes']], [10, 20])
        self.assertEqual(result['event_counts']['sample'], 1)
        self.assertEqual(result['owned_threads'][0]['end'], 3)

    def test_missing_thread_stop_excludes_reused_tid(self):
        result, rows = self.project([process(10, 7, 1), process(20, 10, 2), thread(20, 30, 2.1),
            sample(30, 2.5), thread(900, 30, 3), sample(30, 3.5)])
        self.assertEqual(result['event_counts']['sample'], 1)

    def test_classic_named_provider_task_opcode_and_payload_layout(self):
        def classic(row, name, opcode):
            node=ET.fromstring(row); provider=node.find('./System/Provider')
            provider.attrib.clear(); provider.set('Name', 'MSNT_SystemTrace')
            ET.SubElement(node.find('./System'), 'Task').text=name
            node.find('./System/Opcode').text=opcode
            return ET.tostring(node,encoding='unicode')
        header=ET.fromstring(event(trace.PROCESS,0,0,BufferSize=1024))
        provider=header.find('./System/Provider');provider.attrib.clear();provider.set('Name','EventTrace')
        result,rows=self.project([ET.tostring(header,encoding='unicode'),classic(process(10,7,1),'Process','Start'),
            classic(process(20,10,2),'Process','Start'),classic(thread(20,30,2.1),'Thread','Start'),
            classic(sample(30,2.5),'PerfInfo','SampleProfile')])
        self.assertEqual(result['event_counts']['sample'],1)

    def test_unsupported_named_nonroot_lifecycle_still_fails_closed(self):
        node=ET.fromstring(event(trace.THREAD,1,3,Process_ID=900,Thread_ID=30))
        provider=node.find('./System/Provider');provider.attrib.clear();provider.set('Name','Thread')
        with self.assertRaisesRegex(ValueError,'Unsupported'):
            self.project([process(10,7,1),process(20,10,2),thread(20,30,2.1),ET.tostring(node,encoding='unicode'),sample(30,3.5)])

    def test_unrelated_guid_or_name_cannot_borrow_process_task(self):
        for explicit in (True,False):
            node=ET.fromstring(process(99,10,3,'PRIVATE.exe'))
            provider=node.find('./System/Provider');provider.attrib.clear()
            provider.set('Name','UnrelatedProvider')
            if explicit: provider.set('Guid','{11111111-2222-3333-4444-555555555555}')
            ET.SubElement(node.find('./System'),'Task').text='Process'
            rows=[process(10,7,1),ET.tostring(node,encoding='unicode'),thread(99,100,3.1),sample(100,3.5)]
            if explicit:
                result,projected=self.project(rows)
                self.assertEqual([p['pid'] for p in result['owned_processes']],[10]);self.assertFalse(projected)
            else:
                with self.assertRaisesRegex(ValueError,'Unsupported provider'): self.project(rows)

    def test_reused_root_pid_is_not_descendant_authority(self):
        result, rows = self.project([process(10, 7, 1), process(10, 900, 4, 'PRIVATE.exe'),
            process(20, 10, 5, 'PRIVATE.exe'), thread(20, 30, 5.1), sample(30, 5.2)])
        self.assertEqual(len(result['owned_processes']), 1); self.assertFalse(rows)

    def test_unload_removes_module_attribution(self):
        result, rows = self.project([process(10, 7, 1), process(20, 10, 2), thread(20, 30, 2.1),
            event(trace.IMAGE, 10, 2.2, ProcessId=20, ImageBase='0x1000', ImageSize='0x100', FileName='C:\\Windows\\System32\\d3dcompiler_47.dll'),
            sample(30, 2.3), event(trace.IMAGE, 2, 2.4, ProcessId=20, ImageBase='0x1000'), sample(30, 2.5)])
        self.assertEqual(result['sample_categories'], {'FXC': 1, 'unresolved': 1})

    def test_wrong_observer_root_and_missing_layout_fail_closed(self):
        for rows in ([process(10, 900, 1)], [event(trace.PROCESS, 1, 1, ProcessId=10)]):
            with self.assertRaises(ValueError): self.project(rows)

    def test_malformed_nonroot_reuse_denies_export_before_output_creation(self):
        for malformed in (event(trace.PROCESS, 1, 3, Process_ID=20, Parent_ID=900, ImageFileName='PRIVATE.exe'),
                          event(trace.THREAD, 1, 3, Process_ID=900, Thread_ID=30)):
            with tempfile.TemporaryDirectory() as temp:
                xml, out = Path(temp) / 'private.xml', Path(temp) / 'owned.gz'
                rows = [process(10, 7, 1), process(20, 10, 2), thread(20, 30, 2.1), malformed, sample(30, 3.5)]
                xml.write_text('<Events>'+''.join(rows)+'</Events>', encoding='utf-8')
                with self.assertRaisesRegex(ValueError, 'Unsupported'):
                    trace.project(xml, out, 10, 7, 0, 10, trace.loss_counters('Events Lost: 0'))
                self.assertFalse(out.exists())

    def test_cache_bounds_exclude_unowned_and_oversize(self):
        with tempfile.TemporaryDirectory() as temp:
            base = Path(temp); package, profile, out = base / 'package', base / 'profile', base / 'out'
            cache = package / 'godot/.godot/shader_cache/GLES3'; cache.mkdir(parents=True); out.mkdir()
            (cache / 'owned.cache').write_bytes(b'generated-shader')
            (package / 'PRIVATE.txt').write_text('PRIVATE_NOT_FOR_EXPORT', encoding='utf-8')
            with (cache / 'oversize.cache').open('wb') as stream: stream.truncate(17 * 1024**2)
            result = diagnostic.collect_caches(package, profile, out)
            self.assertEqual(len(result['files']), 1); self.assertEqual(len(result['skipped_by_explicit_bounds']), 1)
            self.assertFalse((out / 'PRIVATE.txt').exists())

    def test_nonzero_or_unknown_loss_denies_export_before_output_creation(self):
        with tempfile.TemporaryDirectory() as temp:
            out = Path(temp) / 'owned.gz'
            for text in ('', 'Events Lost: 1', 'Events Lost: 0\nBuffers Lost: 1'):
                with self.assertRaisesRegex(ValueError, 'export denied'):
                    trace.project(Path(temp) / 'absent-private.xml', out, 10, 7, 0, 10, trace.loss_counters(text))
                self.assertFalse(out.exists())
            self.assertTrue(trace.loss_counters('<Summary><EventsLost>0</EventsLost><BuffersLost>0</BuffersLost></Summary>')['lifecycle_integrity_established'])

    def test_profile_upload_and_original_default_timeout_are_preserved(self):
        directory = Path(__file__).resolve().parent
        profile = ET.parse(directory / 'startup_cpu.wprp')
        self.assertEqual({p.get('Value') for p in profile.findall('.//Keyword')},
                         {'ProcessThread', 'Loader', 'SampledProfile', 'CSwitch', 'ReadyThread'})
        source = (directory / 'hosted_startup.py').read_text(encoding='utf-8')
        calls = [n for n in ast.walk(ast.parse(source)) if isinstance(n, ast.Call)
                 and isinstance(n.func, ast.Attribute) and isinstance(n.func.value, ast.Name)
                 and n.func.value.id == 'package_window_close' and n.func.attr == 'run']
        self.assertEqual(len(calls), 1); self.assertNotIn('timeout', {k.arg for k in calls[0].keywords})
        workflow = (directory.parents[1] / '.github/workflows/admission-003-hosted-startup-diagnostic.yml').read_text(encoding='utf-8')
        self.assertIn('timeout-minutes: 30', workflow)
        self.assertIn('path: build/admission-003-startup/public/', workflow)
        self.assertNotIn('path: ${{ runner.temp }}', workflow)
        self.assertIn('contents: read', workflow); self.assertIn('actions: read', workflow)

    def test_instance_scoped_cleanup_and_private_numeric_pid_export(self):
        source = Path(diagnostic.__file__).read_text(encoding='utf-8')
        mutations = []
        for node in ast.walk(ast.parse(source)):
            if not isinstance(node, ast.Call) or not isinstance(node.func, ast.Name) or node.func.id != 'command': continue
            if not node.args or not isinstance(node.args[0], ast.List): continue
            values = node.args[0].elts
            constants = [v.value for v in values if isinstance(v, ast.Constant)]
            if any(v in constants for v in ('-start', '-stop', '-cancel')):
                mutations.append(node)
                self.assertEqual(values[-2].value, '-instancename')
                self.assertEqual(values[-1].id, 'instance')
        self.assertEqual(len(mutations), 3)
        self.assertNotIn('owned-symbol-tokens.json', source)
        self.assertIn("private / 'owned-stacks.txt'", source)

if __name__ == '__main__': unittest.main()
