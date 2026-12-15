"""Run one headless Firefox (Playwright-cached binary, throwaway profile) on a URL
served by the lab server; wait for `want` report lines or timeout; kill only the
process tree this script started. Diagnostic only."""
import subprocess, sys, time, os, json, shutil, tempfile
root, url_path, want, timeout = sys.argv[1], sys.argv[2], int(sys.argv[3]), float(sys.argv[4])
port = int(sys.argv[5]) if len(sys.argv) > 5 else 8765
lab = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(lab, 'report-%d.jsonl' % int(time.time()*1000))
srv = subprocess.Popen([sys.executable, os.path.join(lab, 'server.py'), root, out, str(port)])
prof = tempfile.mkdtemp(prefix='ff-', dir=os.path.join(lab, 'profiles'))
ff = r'C:\Users\_\AppData\Local\ms-playwright\firefox-1495\firefox\firefox.exe'
time.sleep(0.8)
p = subprocess.Popen([ff, '-headless', '-no-remote', '-profile', prof] + ['http://127.0.0.1:%d/%s' % (port, u) for u in url_path.split('|')],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
t = time.time(); lines = []
while time.time() - t < timeout:
    time.sleep(0.5)
    if os.path.exists(out):
        lines = [l for l in open(out, encoding='utf-8') if l.strip()]
        if len(lines) >= want: break
subprocess.run(['taskkill', '/T', '/F', '/PID', str(p.pid)], capture_output=True)
srv.terminate(); time.sleep(0.5)
shutil.rmtree(prof, ignore_errors=True)
for l in lines: print(l.strip()[:1500])
print('elapsed %.1fs lines %d' % (time.time() - t, len(lines)))
