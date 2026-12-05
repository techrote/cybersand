#!/usr/bin/env python3
"""Resource readback only; no cleanup or system changes."""
import json,os,platform,shutil,subprocess,sys,datetime
from pathlib import Path
def read(path):
    try:return Path(path).read_text().strip()
    except OSError:return None
def command(*args):
    try:return subprocess.run(args,text=True,capture_output=True,timeout=8).stdout.strip()
    except (OSError,subprocess.TimeoutExpired):return None
def filesystem(path):
    usage=shutil.disk_usage(path)
    info={"path":str(path),"total":usage.total,"used":usage.used,"free":usage.free}
    if hasattr(os,"statvfs"):
        v=os.statvfs(path);info.update(inodes=v.f_files,free_inodes=v.f_favail)
    return info
paths=[Path.cwd(),Path(os.environ.get("RUNNER_TEMP",os.getcwd()))]
if Path("/dev/shm").exists():paths.append(Path("/dev/shm"))
report={"utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"phase":sys.argv[1] if len(sys.argv)>1 else "unspecified","platform":platform.platform(),"cpu_count":os.cpu_count(),"filesystems":[filesystem(p) for p in paths],"mount":command("findmnt","-T",str(Path.cwd())),"meminfo":read("/proc/meminfo"),"cgroup":{n:read("/sys/fs/cgroup/"+n) for n in ("memory.max","memory.current","cpu.max","pids.max")},"tools":{t:shutil.which(t) for t in ("git","g++","clang++","cmake","python","scons","godot","xvfb-run")},"source":command("git","rev-parse","HEAD"),"github_actions":os.environ.get("GITHUB_ACTIONS"),"workspace":str(Path.cwd())}
print(json.dumps(report,sort_keys=True))
