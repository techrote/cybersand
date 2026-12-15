"""Lab: server (COOP/COEP) + headless Firefox (BiDi) + vm2.mjs; kills only what it started.
Env APP (lab dir), DRIVER args: scenario label. Prints driver JSON lines; raw stays in scratch."""
import subprocess, sys, time, os, tempfile, shutil
lab = os.path.dirname(os.path.abspath(__file__)); scenario, label = sys.argv[1:3]
port, bport = int(os.environ.get('PORT','8781')), int(os.environ.get('BPORT','9241'))
out = os.path.join(lab, 'srv2-%s.jsonl' % label)
srv = subprocess.Popen([sys.executable, os.path.join(lab, 'server.py'), os.path.join(lab, os.environ.get('APP', 'proto')), out, str(port)])
prof = tempfile.mkdtemp(prefix='ffv-', dir=os.path.join(lab, 'profiles'))
open(os.path.join(prof, 'user.js'), 'w').write('user_pref("webgl.force-enabled", true);\nuser_pref("webgl.disabled", false);\nuser_pref("gfx.webrender.software", true);\n')
ff = r'C:\Users\_\AppData\Local\ms-playwright\firefox-1495\firefox\firefox.exe'
p = subprocess.Popen([ff, '-headless', '-no-remote', '-profile', prof, '--remote-debugging-port', str(bport)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(4)
import threading, json as _j
peak = {'private_mb': 0, 'ws_mb': 0, 'procs': 0}; stop = threading.Event()
def sample():
    while not stop.is_set():
        r = subprocess.run(['powershell', '-NoProfile', '-Command', "Get-Process firefox -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*ms-playwright*' } | Measure-Object -Property PrivateMemorySize64,WorkingSet64 -Sum | ForEach-Object { $_.Sum }"], capture_output=True, text=True)
        v = [int(x) for x in r.stdout.split() if x.strip().isdigit()]
        if len(v) == 2:
            peak['private_mb'] = max(peak['private_mb'], v[0] // 2**20); peak['ws_mb'] = max(peak['ws_mb'], v[1] // 2**20)
        time.sleep(2)
th = threading.Thread(target=sample, daemon=True); th.start()
try:
    r = subprocess.run(['node', os.path.join(lab, 'vm2.mjs'), str(bport), 'http://127.0.0.1:%d' % port, scenario, label], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=float(os.environ.get('TMO', '600')))
    print(r.stdout.strip())
except subprocess.TimeoutExpired as e:
    print('TIMEOUT', e.stdout[-1500:] if e.stdout else '')
finally:
    stop.set(); print(_j.dumps({'label': label, 'step': 'firefox-tree-peak-memory', **peak}))
    subprocess.run(['taskkill', '/T', '/F', '/PID', str(p.pid)], capture_output=True); srv.terminate(); time.sleep(1); shutil.rmtree(prof, ignore_errors=True)
