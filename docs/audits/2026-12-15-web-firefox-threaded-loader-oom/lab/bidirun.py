"""Start lab server + headless Firefox with BiDi, run bidi.mjs, kill only what we started."""
import subprocess, sys, time, os, tempfile, shutil
lab = os.path.dirname(os.path.abspath(__file__)); indep, gap, label = sys.argv[1:4]
port, bport = 8771, 9231
out = os.path.join(lab, 'srv-%s.jsonl' % label)
srv = subprocess.Popen([sys.executable, os.path.join(lab, 'server.py'), os.path.join(lab, os.environ.get('APP','app')), out, str(port)])
prof = tempfile.mkdtemp(prefix='ffb-', dir=os.path.join(lab, 'profiles'))
open(os.path.join(prof, 'user.js'), 'w').write('user_pref("webgl.force-enabled", true);\nuser_pref("webgl.disabled", false);\nuser_pref("gfx.webrender.software", true);\n')
ff = r'C:\Users\_\AppData\Local\ms-playwright\firefox-1495\firefox\firefox.exe'
p = subprocess.Popen([ff, '-headless', '-no-remote', '-profile', prof, '--remote-debugging-port', str(bport)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(4)
try:
    log = open(os.path.join(lab, 'bidi-%s.log' % label), 'w')
    r = subprocess.run(['node', os.path.join(lab, os.environ.get('DRIVER','bidi.mjs')), str(bport), 'http://127.0.0.1:%d' % port, indep, gap, label], stdout=subprocess.PIPE, stderr=log, text=True, timeout=float(os.environ.get('TMO', '420')))
    print(r.stdout.strip())
except subprocess.TimeoutExpired as e:
    print('TIMEOUT', (e.stdout or b'')[-2000:] if e.stdout else '')
finally:
    subprocess.run(['taskkill', '/T', '/F', '/PID', str(p.pid)], capture_output=True); srv.terminate()
    time.sleep(1); shutil.rmtree(prof, ignore_errors=True)
