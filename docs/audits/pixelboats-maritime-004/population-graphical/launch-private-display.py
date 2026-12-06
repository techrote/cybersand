import os,sys,secrets,struct,subprocess,time
from pathlib import Path
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
cookie=secrets.token_bytes(16);fields=(b'',b'',b'MIT-MAGIC-COOKIE-1',cookie)
auth=out/'display-authority';auth.write_bytes(struct.pack('>H',65535)+b''.join(struct.pack('>H',len(v))+v for v in fields));auth.chmod(0o600)
env=dict(os.environ,LD_LIBRARY_PATH='/tmp/pixelboats-x11/root/usr/lib/x86_64-linux-gnu',DISPLAY='127.0.0.1:140',XAUTHORITY=str(auth),LIBGL_ALWAYS_SOFTWARE='1',CYBERSAND_PIXELBOATS_OUTPUT=str(out),CYBERSAND_SOURCE_REVISION=subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip(),CYBERSAND_MATERIAL_PUBLICATION='auto',XDG_DATA_HOME=str(out/'profile'))
with (out/'xserver.log').open('w') as log:
    p=subprocess.Popen(['/tmp/pixelboats-x11/root/usr/bin/Xvfb',':140','-screen','0','1920x1080x24','-nolisten','unix','-listen','tcp','-auth',str(auth)],env=env,stdout=log,stderr=subprocess.STDOUT)
    try:
        time.sleep(1)
        if p.poll() is not None:raise RuntimeError('X server failed '+str(p.returncode))
        with (out/'godot.log').open('w') as result:
            r=subprocess.run(['/tmp/pixelboats-toolchain/godot-4.7/Godot_v4.7-stable_linux.x86_64','--path','godot','--rendering-method','gl_compatibility','--rendering-driver','opengl3','--audio-driver','Dummy','--script',sys.argv[2]],env=env,stdout=result,stderr=subprocess.STDOUT,timeout=1100)
        print('Graphical engine exit',r.returncode)
    finally:
        if p.poll() is None:p.terminate();p.wait(timeout=5)
        auth.unlink(missing_ok=True)
sys.exit(r.returncode)
