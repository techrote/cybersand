#!/usr/bin/env python3
"""Run a local development graphical command on an authenticated dummy Xorg.

The server and client share one process environment. This is software-rendered
Linux development evidence, never physical Windows acceptance. Hosted CI keeps
its existing xvfb/display preparation route.
"""
import argparse
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import time

CONFIG = '''Section "ServerFlags"
 Option "AutoAddDevices" "false"
 Option "AutoEnableDevices" "false"
 Option "DontVTSwitch" "true"
EndSection
Section "Device"
 Identifier "BotanicalDummy"
 Driver "dummy"
 VideoRam 256000
EndSection
Section "Monitor"
 Identifier "BotanicalMonitor"
 HorizSync 5-1000
 VertRefresh 5-200
 Modeline "1920x1080" 148.5 1920 2008 2052 2200 1080 1084 1089 1125
EndSection
Section "Screen"
 Identifier "BotanicalScreen"
 Device "BotanicalDummy"
 Monitor "BotanicalMonitor"
 DefaultDepth 24
 SubSection "Display"
  Depth 24
  Modes "1920x1080"
 EndSubSection
EndSection
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ['--'] else args.command
    if not command:
        parser.error('a graphical command is required')
    args.output.mkdir(parents=True, exist_ok=True)
    number = next(i for i in range(2200,2400) if not Path(f'/tmp/.X{i}-lock').exists())
    display = f'127.0.0.1:{number}'
    with tempfile.TemporaryDirectory(prefix='megaflora-graphical-') as temporary:
        tmp = Path(temporary)
        config, authority = tmp/'xorg.conf', tmp/'Xauthority'
        config.write_text(CONFIG)
        subprocess.run(['xauth','-f',str(authority),'add',display,'.',secrets.token_hex(16)],
                       check=True, capture_output=True)
        env = {**os.environ, 'DISPLAY':display, 'XAUTHORITY':str(authority),
               'LIBGL_ALWAYS_SOFTWARE':'1', 'GODOT_SILENCE_ROOT_WARNING':'1'}
        with (args.output/'xorg.log').open('w') as log:
            server = subprocess.Popen(['/usr/lib/xorg/Xorg',f':{number}','-config',str(config),
                '-noreset','-nolisten','unix','-nolisten','local','-listen','tcp',
                '-auth',str(authority),'-logfile',str((args.output/'xorg-server.log').resolve())],
                stdout=log, stderr=subprocess.STDOUT)
            try:
                ready = None
                for _ in range(100):
                    ready = subprocess.run(['xdpyinfo'],env=env,capture_output=True,text=True)
                    if ready.returncode == 0 or server.poll() is not None:
                        break
                    time.sleep(.1)
                if ready is None or ready.returncode:
                    raise RuntimeError('authenticated development display did not initialize')
                (args.output/'display.txt').write_text(ready.stdout)
                result = subprocess.run(command,env=env)
                return result.returncode
            finally:
                if server.poll() is None:
                    server.terminate()
                    server.wait(timeout=10)


if __name__ == '__main__':
    raise SystemExit(main())
