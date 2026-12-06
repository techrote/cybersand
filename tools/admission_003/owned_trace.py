"""Allowlisted ETW XML projection; never publish a system-wide trace/export.

Only process starts descended from the exact CMD creation event are admitted.
Thread membership is time bounded. CSwitch projections contain only the owned
side, never the other machine thread. Unknown event layouts fail closed.
"""
from __future__ import annotations
from collections import Counter, defaultdict
from datetime import datetime
import gzip
import json
from pathlib import PureWindowsPath
import re
import xml.etree.ElementTree as ET

PROCESS = '3d6fa8d0-fe05-11d0-9dda-00c04fd7ba7c'
THREAD = '3d6fa8d1-fe05-11d0-9dda-00c04fd7ba7c'
IMAGE = '2cb15d1d-5fc1-11d2-abe1-00a0c911f518'
PERF = 'ce1dbfb4-137e-4da6-87b0-3f59aa102cbc'
STACK = 'def2fe46-7bd6-4b80-bd94-f57fe20d0ce3'
ALIASES = {'process': PROCESS, 'thread': THREAD, 'image': IMAGE, 'imageload': IMAGE,
           'perfinfo': PERF, 'sampledprofile': PERF, 'stackwalk': STACK,
           'eventtrace': '68fdd900-4a3e-11d1-84f4-0000f80464e3',
           'systemconfig': '01853a65-418f-4f36-aefc-dc0f1d2fd235'}
OPCODES = {'start': 1, 'end': 2, 'stop': 2, 'dcstart': 3, 'dcend': 4,
           'load': 10, 'unload': 2, 'cswitch': 36, 'sampleprofile': 46,
           'sampledprofile': 46, 'readythread': 50, 'stack': 32, 'stackwalk': 32}
GENERIC_GUIDS = {'9e814aad-3204-11d2-9a82-006008a86939'}  # SystemTraceControlGuid
GENERIC_NAMES = {'msnt_systemtrace'}
MAX_ROWS = 750000
MAX_BYTES = 128 * 1024**2

def loss_counters(text):
    counters = {'events_lost': [], 'buffers_lost': []}
    for label, key in (('Events', 'events_lost'), ('Buffers', 'buffers_lost')):
        counters[key].extend(int(v) for v in re.findall(r'(?i)' + label + r'\s*Lost\s*[:=]?\s*(\d+)', text))
    try:
        for node in ET.fromstring(text).iter():
            name = node.tag.rsplit('}', 1)[-1].replace('_', '').lower()
            key = 'events_lost' if name == 'eventslost' else 'buffers_lost' if name.endswith('bufferslost') else None
            if key and (node.text or '').strip().isdigit(): counters[key].append(int(node.text.strip()))
    except ET.ParseError:
        pass
    counters['lifecycle_integrity_established'] = bool(counters['events_lost']) and not any(counters['events_lost'] + counters['buffers_lost'])
    counters['buffer_loss_counter_available'] = bool(counters['buffers_lost'])
    return counters

def integer(value, default=-1):
    try:
        text = str(value).strip()
        return int(text, 16 if text.lower().startswith('0x') else 10)
    except (TypeError, ValueError):
        return default

def instant(value):
    return datetime.fromisoformat(value.replace('Z', '+00:00')).timestamp()

def events(path):
    """Streaming parser, including classic kernel-provider GUID events."""
    with path.open('rb') as source:
        yield from decoded_events(source)

def decoded_events(source):
    parser = ET.iterparse(source, events=('start', 'end'))
    _, root = next(parser)
    for action, element in parser:
        if action != 'end' or element.tag.rsplit('}', 1)[-1] != 'Event':
            continue
        def find(name):
            return element.find('.//{*}' + name)
        provider, timing, execution = find('Provider'), find('TimeCreated'), find('Execution')
        payload = {}
        for data in element.findall('.//{*}EventData/*'):
            payload[data.get('Name', data.tag.rsplit('}', 1)[-1])] = ' '.join(data.itertext()).strip()
        if provider is None or timing is None:
            raise ValueError('Unsupported event provider/timestamp layout')
        if provider is not None and timing is not None:
            opcode = find('Opcode')
            identity = (provider.get('Guid') or '').strip().strip('{}').lower()
            candidates = []
            name = provider.get('Name', '').lower()
            # A Task name is not provider authentication. Only the registered
            # generic classic kernel identity may use its Task for classifying
            # Process/Thread records. Unrelated explicit GUIDs stay unrelated.
            if not identity or identity in GENERIC_GUIDS:
                if name in ALIASES:
                    candidates.append(name)
                if name in GENERIC_NAMES or identity in GENERIC_GUIDS:
                    candidates += [provider.get('EventSourceName', '')]
                    candidates += [node.get('Name') or node.text or '' for node in element.findall('.//{*}Task')]
                for candidate in candidates:
                    if candidate.lower() in ALIASES:
                        identity = ALIASES[candidate.lower()]
                        break
            if not re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', identity):
                shape = {'provider_attribute_names': sorted(provider.attrib),
                         'provider_name': re.sub(r'[^A-Za-z0-9 _./:{}-]', '?', provider.get('Name', ''))[:120],
                         'classification_names': [re.sub(r'[^A-Za-z0-9 _./:{}-]', '?', v)[:120] for v in candidates],
                         'payload_field_names': sorted(payload)}
                raise ValueError('Unsupported provider identity layout: ' + json.dumps(shape))
            parsed_opcode = integer(opcode.text if opcode is not None else None)
            if parsed_opcode < 0 and opcode is not None:
                parsed_opcode = OPCODES.get((opcode.text or '').lower(), -1)
            if parsed_opcode < 0:
                raise ValueError('Unsupported event opcode layout')
            yield {'provider': identity,
                'opcode': parsed_opcode,
                'time': instant(timing.get('SystemTime')), 'data': payload,
                'pid': integer(execution.get('ProcessID')) if execution is not None else -1,
                'tid': integer(execution.get('ThreadID')) if execution is not None else -1}
        element.clear()
        root.clear()

def member(instances, pid, time):
    matches = [p for p in instances if p['pid'] == pid and p['start'] <= time < p['end']]
    return matches[-1] if matches else None

def discover(xml, root_pid, observer_pid, begin, end):
    processes, threads = [], []
    for event in events(xml):
        data, time, opcode = event['data'], event['time'], event['opcode']
        if event['provider'] == PROCESS:
            pid = integer(data.get('ProcessId', data.get('ProcessID')))
            if opcode in (1, 2, 3, 4) and pid < 0:
                raise ValueError('Unsupported process lifecycle ID layout')
            if opcode == 1:
                parent = integer(data.get('ParentId', data.get('ParentID')))
                if parent < 0 or not data.get('ImageFileName'):
                    raise ValueError('Unsupported process creation layout')
                processes.append({'pid': pid, 'parent': parent,
                    'start': time, 'end': end + 10, 'key': data.get('UniqueProcessKey', ''),
                    'image': PureWindowsPath(data.get('ImageFileName', '')).name})
            elif opcode == 2:
                current = member(processes, pid, time)
                if current:
                    current['end'] = time
        elif event['provider'] == THREAD:
            tid = integer(data.get('TThreadId', data.get('ThreadId', data.get('ThreadID'))))
            pid = integer(data.get('ProcessId', data.get('ProcessID')))
            if opcode in (1, 2, 3, 4) and (pid < 0 or tid < 0):
                raise ValueError('Unsupported thread lifecycle ID layout')
            if opcode in (1, 3):
                threads.append({'tid': tid, 'pid': pid, 'start': time, 'end': end + 10})
            elif opcode == 2:
                for thread in reversed(threads):
                    if thread['tid'] == tid and thread['start'] <= time:
                        thread['end'] = time
                        break
    # Missing Stop events must never extend ownership into unrelated PID/TID
    # reuse. Cap against ALL global creations before discarding unowned rows.
    for instances, identifier in ((processes, 'pid'), (threads, 'tid')):
        following = {}
        for instance in sorted(instances, key=lambda p: p['start'], reverse=True):
            value = instance[identifier]
            if value in following:
                instance['end'] = min(instance['end'], following[value])
            following[value] = instance['start']
    roots = [p for p in processes if p['pid'] == root_pid and p['parent'] == observer_pid
             and begin - 1 <= p['start'] <= end and p['image'].lower() == 'cmd.exe']
    if len(roots) != 1:
        raise ValueError('Cannot authenticate exactly one returned CMD creation event')
    owned = [roots[0]]
    for process in sorted(processes, key=lambda p: p['start']):
        if process not in owned and member(owned, process['parent'], process['start']):
            owned.append(process)
    owned_threads = []
    for thread in threads:
        owner = member(owned, thread['pid'], thread['start'])
        if owner:
            thread['end'] = min(thread['end'], owner['end'])
            thread['owner_start'] = owner['start']
            owned_threads.append(thread)
    return owned, owned_threads

def category(module):
    module = module.lower()
    if module == 'd3dcompiler_47.dll': return 'FXC'
    if module == 'd3d10warp.dll': return 'WARP'
    if module in ('libegl.dll', 'libglesv2.dll'): return 'ANGLE'
    if module.startswith('godot'): return 'Godot'
    if 'cybersand_native' in module: return 'native'
    return 'other' if module != 'unresolved' else module

def project(xml, destination, root_pid, observer_pid, begin, end, integrity=None):
    if not integrity or integrity.get('lifecycle_integrity_established') is not True:
        raise ValueError('Lifecycle loss is nonzero or unknown; owned export denied')
    owned, threads = discover(xml, root_pid, observer_pid, begin, end)
    images, counts, categories, timeline = [], Counter(), Counter(), defaultdict(Counter)
    schemas, dropped, size, rows = Counter(), 0, 0, 0
    def thread_at(tid, when):
        return next((t for t in reversed(threads) if t['tid'] == tid and t['start'] <= when < t['end']), None)
    def module(pid, address, when):
        owner = member(owned, pid, when)
        if owner is None: return 'unresolved', address
        for image in reversed(images):
            if image['pid'] == pid and image['owner_start'] == owner['start'] \
                    and image['time'] <= when < image['end'] \
                    and image['base'] <= address < image['base'] + image['size']:
                return image['module'], address - image['base']
        return 'unresolved', address
    with gzip.open(destination, 'wt', encoding='utf-8') as output:
        def emit(record):
            nonlocal rows, size, dropped
            encoded = json.dumps(record, separators=(',', ':')) + '\n'
            if rows >= MAX_ROWS or size + len(encoded) > MAX_BYTES:
                dropped += 1
                return
            output.write(encoded); size += len(encoded); rows += 1
            counts[record['kind']] += 1
        for event in events(xml):
            data, when, provider = event['data'], event['time'], event['provider']
            schemas[(provider, event['opcode'], tuple(sorted(data)))] += 1
            if when < begin - 1 or when > end + 10:
                continue
            pid = integer(data.get('ProcessId', data.get('ProcessID', data.get('StackProcess', event['pid']))))
            if provider == IMAGE and member(owned, pid, when):
                owner = member(owned, pid, when)
                base = integer(data.get('ImageBase'))
                if event['opcode'] in (2, 11):
                    for image in images:
                        if image['pid'] == pid and image['owner_start'] == owner['start'] and image['base'] == base:
                            image['end'] = min(image['end'], when)
                    emit({'kind': 'image_unload', 'time': when, 'pid': pid, 'base': base})
                    continue
                name = data.get('FileName', data.get('ImageFileName', ''))
                image = {'pid': pid, 'time': when, 'base': integer(data.get('ImageBase')),
                    'size': integer(data.get('ImageSize')), 'path': name, 'module': PureWindowsPath(name).name,
                    'owner_start': owner['start'], 'end': owner['end']}
                if image['base'] >= 0 and image['size'] > 0:
                    images.append(image)
                    emit({'kind': 'image', 'time': when, 'pid': pid, 'module': image['module'],
                          'base': image['base'], 'size': image['size']})
            elif provider == PERF and event['opcode'] == 46:
                tid = integer(data.get('ThreadId', data.get('ThreadID', event['tid'])))
                thread = thread_at(tid, when)
                if thread:
                    name, offset = module(thread['pid'], integer(data.get('InstructionPointer')), when)
                    kind = category(name); categories[kind] += 1; timeline[int(when - begin)][kind] += 1
                    emit({'kind': 'sample', 'time': when, 'pid': thread['pid'], 'tid': tid,
                          'module': name, 'offset': offset})
            elif provider == STACK:
                tid = integer(data.get('StackThread', data.get('ThreadId', event['tid'])))
                thread = thread_at(tid, when)
                if thread and member(owned, pid, when) and pid == thread['pid']:
                    addresses = []
                    for key, value in data.items():
                        if re.fullmatch(r'Stack\d*', key):
                            addresses.extend(int(v, 16) for v in re.findall(r'0x[0-9A-Fa-f]+', value))
                    emit({'kind': 'stack', 'time': when, 'pid': pid, 'tid': tid,
                        'event_timestamp': data.get('EventTimeStamp'),
                        'frames': [{'module': module(pid, a, when)[0], 'offset': module(pid, a, when)[1]} for a in addresses[:128]]})
            elif provider == THREAD and event['opcode'] == 36:
                for side in ('Old', 'New'):
                    tid = integer(data.get(side + 'ThreadId'))
                    thread = thread_at(tid, when)
                    if thread:
                        emit({'kind': 'switch_' + side.lower(), 'time': when, 'pid': thread['pid'], 'tid': tid,
                            'state': data.get(side + 'ThreadState'), 'wait_reason': data.get(side + 'ThreadWaitReason'),
                            'wait_mode': data.get(side + 'ThreadWaitMode')})
    return {'owned_processes': owned, 'owned_threads': threads, 'owned_images': images,
        'exported_rows': rows, 'exported_uncompressed_bytes': size, 'dropped_owned_rows': dropped,
        'event_counts': dict(counts), 'sample_categories': dict(categories),
        'sample_timeline_seconds': {str(k): dict(v) for k, v in sorted(timeline.items())},
        'layout_counts': [{'provider': p, 'opcode': op, 'fields': list(keys), 'count': count}
            for (p, op, keys), count in schemas.items() if p in (PROCESS, THREAD, IMAGE, PERF, STACK)],
        'sampling_interval': 'Not assumed; counts/fractions only unless recorded interval is independently established',
        'symbol_gap': 'tracerpt raw owned stacks are module+offset; no symbol server/dependency download'}
