"""Bounded real-thread toy executor; NOT an implementation or test of Rayon."""
import json
import queue
import subprocess
import sys
import threading
import time


def child(case):
    work = queue.LifoQueue()
    result = queue.Queue()
    gate = threading.Event()
    occupied = threading.Event()
    entered = threading.Event()
    def spare():
        occupied.set()
        gate.wait()
    def producer():
        result.put(37)
        print('PRODUCER_SENT', flush=True)
    def nested():
        print('NESTED_ENTERED', flush=True)
        entered.set()
        gate.wait()  # parent releases this only after the receive returns
    def external_producer():
        entered.wait()
        producer()
    def receive(cooperative):
        if not cooperative:
            return result.get()
        while True:
            try:
                return result.get_nowait()
            except queue.Empty:
                try:
                    job = work.get_nowait()
                except queue.Empty:
                    time.sleep(0)  # toy OS scheduling yield
                else:
                    job()
    if case == 'nested-ready':
        threading.Thread(target=external_producer, daemon=True).start()
        work.put(nested)
    else:
        threading.Thread(target=spare, daemon=True).start()
        assert occupied.wait(1)
        work.put(producer)
        if case == 'nested-queued':
            work.put(nested)
    print('ARMED', flush=True)
    assert receive(case != 'blocking') == 37
    gate.set()
    print('RETURNED', flush=True)


def main():
    cases = {'blocking': ('timeout', ['ARMED']),
             'cooperative': ('pass', ['ARMED', 'PRODUCER_SENT', 'RETURNED']),
             'nested-queued': ('timeout', ['ARMED', 'NESTED_ENTERED']),
             'nested-ready': ('timeout', ['ARMED', 'NESTED_ENTERED', 'PRODUCER_SENT'])}
    records = []
    for name, (expected, markers) in cases.items():
        try:
            p = subprocess.run([sys.executable, __file__, name], capture_output=True,
                               text=True, timeout=1.5)
            actual = 'pass' if p.returncode == 0 else 'error'
            out, err = p.stdout, p.stderr
        except subprocess.TimeoutExpired as exc:
            actual = 'timeout'
            out = (exc.stdout or b'').decode('utf-8', 'replace')
            err = (exc.stderr or b'').decode('utf-8', 'replace')
        lines = out.splitlines()
        ok = actual == expected and lines == markers and not err
        records.append(dict(case=name, expected=expected, observed=actual,
                            markers=lines, stderr=err, oracle_pass=ok))
    print(json.dumps({'scope': 'Python toy executor, not Rayon',
                      'timeout_seconds': 1.5, 'records': records}, indent=2))
    return 0 if all(r['oracle_pass'] for r in records) else 1


if __name__ == '__main__':
    if len(sys.argv) == 2:
        child(sys.argv[1])
    else:
        sys.exit(main())
