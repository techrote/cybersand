"""External environment adapter. Does not start any process when imported."""
from pathlib import Path
import json,os,subprocess,threading

PROFILE_KEYS=('APPDATA','LOCALAPPDATA','TEMP','TMP','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')

def fresh_environment(root,label,base=None):
    root=Path(root).resolve();env=dict(os.environ if base is None else base)
    for key in PROFILE_KEYS:
        path=(root/label/key).resolve()
        if not path.is_relative_to(root):raise RuntimeError('Profile escaped owned output')
        path.mkdir(parents=True,exist_ok=False);env[key]=str(path)
    return env


class IsolatedPopen:
    """Forward fresh seven-variable environments through original supervisors.

    Every Popen from the in-process original CLI receives its own directories,
    including version/import/probe children. No parent environment clear/restore
    occurs; original command, flags, timeout and process cleanup are untouched.
    """
    def __init__(self,root,original):
        self.root=Path(root);self.original=original;self.counter=0;self.lock=threading.Lock();self.rows=[];self.diagnostic_errors=[]
    def __call__(self,*args,**kwargs):
        with self.lock:
            self.counter+=1;label=f'child-{self.counter:04d}'
        env=fresh_environment(self.root/'process-profiles',label,kwargs.get('env'))
        kwargs['env']=env
        process=self.original(*args,**kwargs)
        # Once spawned, always return the handle to the unchanged supervisor.
        # An observation-write failure fails the outer apparatus result without
        # stranding a live child outside its wait/timeout/cleanup authority.
        try:
            row={'child':label,'pid':process.pid,'command':list(args[0]) if args and isinstance(args[0],(tuple,list)) else str(args[0]) if args else None,
                 'profiles':{key:env[key] for key in PROFILE_KEYS}}
            with self.lock:
                self.rows.append(row)
                (self.root/'process-environments.json').write_text(json.dumps(self.rows,indent=2)+'\n',encoding='utf-8')
        except Exception as error:
            with self.lock:self.diagnostic_errors.append({'child':label,'pid':process.pid,'error':type(error).__name__+': '+str(error)})
        return process
