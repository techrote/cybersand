#!/usr/bin/env python3
"""Run a real Firefox/Chromium process against a sealed, loopback-served export.

The preview server and browser are children of one invocation, including in
isolated execution environments. HTTP availability alone never passes this gate.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
from functools import partial
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import subprocess
import threading
import tempfile
import sys
import os
import socket
import time
import urllib.error
import urllib.request

from package_web import verify_export
from serve_web import WebHandler

ROOT = Path(__file__).resolve().parents[1]


@contextmanager
def serve_snapshot(served: Path, output: Path, without_isolation: bool, windows_preview: bool):
    """Own one serving transport and retire it even if startup or browser launch fails."""
    server = None
    thread = None
    preview = None
    with (output/'http.log').open('w',encoding='utf-8') as access:
        try:
            if windows_preview:
                launcher = served/'Start-WebPreview.ps1'
                if not launcher.is_file():
                    raise ValueError('The extracted evaluator has no bundled Windows preview')
                # Keep the owner hostname. A disposable port isolates concurrent
                # qualification jobs without claiming to restore owner storage.
                with socket.socket() as reservation:
                    reservation.bind(('127.0.0.1',0))
                    port = reservation.getsockname()[1]
                url = f'http://localhost:{port}/'
                command = [shutil.which('powershell.exe') or 'powershell.exe',
                           '-NoProfile','-ExecutionPolicy','Bypass','-File',str(launcher),
                           '-Port',str(port),'-NoOpen']
                preview = subprocess.Popen(command,stdout=access,stderr=subprocess.STDOUT,cwd=served.parent)
                deadline = time.monotonic()+45
                while time.monotonic() < deadline:
                    if preview.poll() is not None:
                        raise RuntimeError('Bundled Windows preview exited before browser launch; see http.log')
                    try:
                        with urllib.request.urlopen(url,timeout=2) as response:
                            if response.read() != (served/'index.html').read_bytes():
                                raise RuntimeError('Bundled Windows preview served different index bytes')
                        break
                    except urllib.error.HTTPError as error:
                        raise RuntimeError('Bundled Windows preview refused its root request') from error
                    except (OSError,urllib.error.URLError):
                        time.sleep(.1)
                else:
                    raise RuntimeError('Bundled Windows preview did not become ready; see http.log')
                yield url,{'kind':'bundled-windows-powershell','command':command,
                           'privilege_scope':'Browser/preview integration; separate standard-user transport gate proves the nonadmin account.'}
            else:
                class LoggedHandler(WebHandler):
                    isolation_headers = not without_isolation
                    def log_message(self, format, *values):
                        access.write(f'{self.log_date_time_string()} {format % values}\n')
                        access.flush()
                server = ThreadingHTTPServer(('127.0.0.1',0),partial(LoggedHandler,directory=str(served)))
                thread = threading.Thread(target=server.serve_forever,daemon=True)
                thread.start()
                yield f'http://127.0.0.1:{server.server_port}/',{'kind':'python-static-preview'}
        finally:
            if preview is not None and preview.poll() is None:
                preview.terminate()
                try:
                    preview.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    preview.kill()
                    preview.wait(timeout=5)
            if server is not None:
                if thread is not None and thread.is_alive():
                    server.shutdown()
                server.server_close()
            if thread is not None and thread.ident is not None:
                thread.join(timeout=5)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--browser',choices=('chromium','firefox'),required=True)
    parser.add_argument('--chromium-graphics',choices=('swiftshader','platform-default'),default='swiftshader',help='Chromium qualification backend request; platform-default keeps the sandbox and does not force a renderer')
    parser.add_argument('--presentation',choices=('reference','desktop-angle-experimental'),default='reference',help='Select the next Workbench presentation through the ordinary launcher; reference remains the default')
    parser.add_argument('--executable',type=Path)
    parser.add_argument('--headed',action='store_true')
    parser.add_argument('--windows-preview',action='store_true',help='Run the actual bundled PowerShell preview for browser integration on Windows')
    parser.add_argument('--observe-only',action='store_true',help='Diagnostic launcher observation; never a complete pass')
    parser.add_argument('--scenario',choices=('workbench','persistence','persistence-adversarial','persistent-backup','tools','advanced-tools','materials','cellular-art','cellular-generator','cellular-materials','cellular-strata','engine-capture','wave-visual','envelopes','goblin','launcher-features','browser-shell','catalogue','workloads','performance','material-corpus'),default='workbench')
    parser.add_argument('--engine-filesystem-probe',action='store_true',help='Run the pinned engine IDBFS scratch regression without an application main or renderer')
    parser.add_argument('--residency-probe',action='store_true')
    parser.add_argument('--memory-probe',action='store_true')
    parser.add_argument('--skip-native-probe',action='store_true',help='Observe ordinary startup without constructing private qualification Worlds')
    parser.add_argument('--native-probe-pacing',choices=('single','bounded'),default='bounded',help='Matched explicit native qualification control; no ordinary gameplay effect')
    parser.add_argument('--skip-core-interaction',action='store_true',help='Feature debugging only: omit the basic brush/file roundtrip, retaining all selected feature actions')
    parser.add_argument('--without-isolation',action='store_true',help='Serve without COOP/COEP and require the observed browser to agree')
    parser.add_argument('--expect-isolation-refusal',action='store_true',help='Qualify a threaded engine refusing startup without its required isolation')
    parser.add_argument('--render-quality',choices=('detailed','efficient'))
    parser.add_argument('--observation-note',help='Record relevant concurrent host activity or measurement limitations')
    parser.add_argument('--timeout-seconds',type=int,default=300)
    args = parser.parse_args()
    if args.chromium_graphics != 'swiftshader' and (args.browser != 'chromium' or args.engine_filesystem_probe):
        parser.error('--chromium-graphics platform-default requires Chromium and the application browser harness')
    if args.presentation != 'reference' and (args.engine_filesystem_probe or args.scenario == 'goblin'):
        parser.error('This isolated probe has no ordinary Workbench presentation selector')
    if args.windows_preview and (os.name != 'nt' or args.without_isolation or args.engine_filesystem_probe):
        parser.error('--windows-preview requires Windows and the unmodified isolated application payload')
    if args.timeout_seconds < 30 or args.timeout_seconds > 1800:
        parser.error('Browser deadline must be between 30 and 1800 seconds')
    if args.skip_core_interaction and args.scenario not in ('tools','advanced-tools','materials','cellular-art','cellular-generator','cellular-materials','cellular-strata','engine-capture','wave-visual','envelopes','performance','workloads'):
        parser.error('--skip-core-interaction applies only to focused feature, cellular capability, performance, or workload scenarios')
    if args.scenario == 'material-corpus' and (args.residency_probe or args.memory_probe or args.observe_only or args.skip_core_interaction or args.without_isolation):
        parser.error('The private material corpus is a distinct isolated qualification route')
    if args.scenario == 'performance' and (args.residency_probe or args.memory_probe or args.observe_only):
        parser.error('The isolated performance route cannot share other private probes or observation-only mode')
    directory, output = args.directory.resolve(), args.output.resolve()
    if (output/'report.json').exists(): parser.error('Use a fresh evidence output directory')
    output.mkdir(parents=True,exist_ok=True)
    identity = verify_export(directory)
    if args.engine_filesystem_probe and (identity['profile'] != 'compat' or args.without_isolation or args.scenario != 'workbench' or args.observe_only or args.residency_probe or args.memory_probe):
        parser.error('The isolated engine filesystem regression requires the compatibility export and no application scenario or private probes')
    if args.expect_isolation_refusal and (not args.without_isolation or identity['profile'] != 'threaded'
            or args.scenario != 'workbench' or args.observe_only or args.residency_probe or args.memory_probe):
        parser.error('Isolation refusal requires a threaded export, --without-isolation, and no application scenario/private probe')
    (output/'served-build-info.json').write_text(json.dumps(identity,indent=2)+'\n')
    # Concurrent compiler/export work must not replace PCK/WASM midway through
    # a cold/warm qualification. Seal a private copy and verify it independently.
    snapshot = tempfile.TemporaryDirectory(prefix='cybersand-browser-export-')
    served = Path(snapshot.name)/'export'
    shutil.copytree(directory,served)
    if verify_export(served) != identity:
        snapshot.cleanup()
        raise ValueError('Export changed while preparing the browser source snapshot')
    # Keep the exact input inventory after the private serving directory closes.
    # A later export may legitimately replace the shared build directory.
    shutil.copy2(served/'SHA256SUMS',output/'served-SHA256SUMS')
    source_manifest=identity.get('application_source_manifest')
    if source_manifest:
        manifest_path=served/source_manifest
        if not manifest_path.resolve().is_relative_to(served.resolve()) or not manifest_path.is_file():
            snapshot.cleanup()
            raise ValueError('Application source manifest is missing or outside the sealed export')
        shutil.copy2(manifest_path,output/'served-application-source.json')
    try:
        with serve_snapshot(served,output,args.without_isolation,args.windows_preview) as (url,transport):
            browser_script = 'idbfs_probe.mjs' if args.engine_filesystem_probe else 'browser_smoke.mjs'
            command = [shutil.which('node') or 'node',str(ROOT/'tools/web'/browser_script),
                       '--url',url,'--output',str(output),
                       '--browser',args.browser,'--timeout-ms',str(args.timeout_seconds*1000),'--scenario',args.scenario]
            if not args.engine_filesystem_probe:
                command += ['--presentation',args.presentation,'--chromium-graphics',args.chromium_graphics]
            if args.executable: command += ['--executable',str(args.executable.resolve())]
            if args.headed: command += ['--headed','true']
            if args.observe_only: command += ['--observe-only','true']
            if args.residency_probe: command += ['--residency-probe','true']
            if args.memory_probe: command += ['--memory-probe','true']
            if args.skip_native_probe: command += ['--skip-native-probe','true']
            if not args.engine_filesystem_probe: command += ['--native-probe-pacing',args.native_probe_pacing]
            if args.skip_core_interaction: command += ['--skip-core-interaction','true']
            if args.without_isolation: command += ['--without-isolation','true']
            if args.expect_isolation_refusal: command += ['--expect-isolation-refusal','true']
            if args.render_quality: command += ['--render-quality',args.render_quality]
            if args.observation_note: command += ['--observation-note',args.observation_note]
            (output/'process.json').write_text(json.dumps({'command':command,'served_directory':str(directory),'served_snapshot_directory':str(served),'preview_transport':transport},indent=2)+'\n')
            with (output/'process.log').open('w',encoding='utf-8') as log:
                environment = os.environ.copy()
                environment['CYBERSAND_BROWSER_PYTHON'] = sys.executable
                result = subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=args.timeout_seconds+60,env=environment)
            print((output/'process.log').read_text(encoding='utf-8'))
            if not (output/'report.json').is_file():
                print('Browser process supplied no structured report; see retained process.log')
                return 1
            report = json.loads((output/'report.json').read_text())
            if not args.engine_filesystem_probe and report.get('chromium_graphics_requested') != (args.chromium_graphics if args.browser == 'chromium' else None):
                print('Requested Chromium graphics mode mismatch')
                return 1
            if report.get('build_info') != identity:
                print('Served source identity mismatch')
                return 1
            return result.returncode
    finally:
        snapshot.cleanup()


if __name__ == '__main__': raise SystemExit(main())
