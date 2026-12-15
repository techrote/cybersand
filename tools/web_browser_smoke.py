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
import hashlib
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


def external_preview_identity(script: Path, application: Path) -> dict:
    """Bind an explicit transport override to committed harness bytes, not the app."""
    if not script.is_absolute():
        raise ValueError('External Windows preview script must be an absolute path')
    script = script.resolve(strict=True)
    if not script.is_file() or script.suffix.lower() != '.ps1':
        raise ValueError('External Windows preview script must be an existing PowerShell file')
    if script.is_relative_to(application.resolve()):
        raise ValueError('External Windows preview script must be outside the sealed application')
    checkout = ROOT.resolve()
    if not script.is_relative_to(checkout):
        raise ValueError('External Windows preview script must belong to this committed harness checkout')
    relative = script.relative_to(checkout).as_posix()
    def git(*arguments: str) -> bytes:
        return subprocess.check_output(['git','-C',str(checkout),*arguments],timeout=30)
    commit = git('rev-parse','HEAD').decode('ascii').strip()
    tree = git('rev-parse',commit+'^{tree}').decode('ascii').strip()
    committed = git('rev-parse',commit+':'+relative).decode('ascii').strip()
    # The repository declares CRLF checkout for PowerShell. Compare its Git
    # normalized blob, while separately retaining the exact executed-file hash.
    observed = git('hash-object','--path='+relative,str(script)).decode('ascii').strip()
    content = script.read_bytes()
    if observed != committed:
        raise ValueError('External Windows preview script differs from its committed harness source')
    return {'path':str(script),'sha256':hashlib.sha256(content).hexdigest(),
            'source_commit':commit,'source_tree':tree,'source_path':relative}


@contextmanager
def serve_snapshot(served: Path, output: Path, without_isolation: bool, windows_preview: bool,
                   windows_preview_script: Path | None = None):
    """Own one serving transport and retire it even if startup or browser launch fails."""
    server = None
    thread = None
    preview = None
    with (output/'http.log').open('w',encoding='utf-8') as access:
        try:
            if windows_preview:
                external = external_preview_identity(windows_preview_script,served) if windows_preview_script else None
                launcher = Path(external['path']) if external else served/'Start-WebPreview.ps1'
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
                if external: command += ['-Root',str(served)]
                transport = {'kind':'external-windows-powershell' if external else 'bundled-windows-powershell',
                             'command':command,
                             'privilege_scope':'Browser/preview integration; separate standard-user transport gate proves the nonadmin account.'}
                if external:
                    # Retain the exact executed checkout bytes (including the
                    # declared CRLF form), but execute the original source path.
                    evidence_path = output/'external-preview/Start-WebPreview.ps1'
                    evidence_path.parent.mkdir(parents=True,exist_ok=True)
                    evidence_bytes = launcher.read_bytes()
                    evidence_sha = hashlib.sha256(evidence_bytes).hexdigest()
                    if evidence_sha != external['sha256']:
                        raise ValueError('External Windows preview changed before launch')
                    evidence_path.write_bytes(evidence_bytes)
                    transport['external_script'] = external
                    transport['external_script_evidence'] = {
                        'path':evidence_path.relative_to(output).as_posix(),'sha256':evidence_sha}
                    transport['application_root'] = str(served)
                    transport['identity_scope'] = 'External committed transport; sealed application and native runtime identities remain unchanged.'
                    (output/'preview-transport.json').write_text(json.dumps(transport,indent=2)+'\n',encoding='utf-8')
                preview = subprocess.Popen(command,stdout=access,stderr=subprocess.STDOUT,cwd=served.parent)
                deadline = time.monotonic()+45
                while time.monotonic() < deadline:
                    if preview.poll() is not None:
                        raise RuntimeError('Windows preview exited before browser launch; see http.log')
                    try:
                        with urllib.request.urlopen(url,timeout=2) as response:
                            if response.read() != (served/'index.html').read_bytes():
                                raise RuntimeError('Windows preview served different index bytes')
                        break
                    except urllib.error.HTTPError as error:
                        raise RuntimeError('Windows preview refused its root request') from error
                    except (OSError,urllib.error.URLError):
                        time.sleep(.1)
                else:
                    raise RuntimeError('Windows preview did not become ready; see http.log')
                yield url,transport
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


def _record_browser_failure(output: Path, field: str, metadata: dict, message: str, raw_name: str) -> None:
    report_path = output / "report.json"
    report = {}
    if report_path.is_file():
        raw = report_path.read_bytes()
        (output / raw_name).write_bytes(raw)
        try:
            decoded = json.loads(raw)
            if isinstance(decoded, dict):
                report = decoded
        except (ValueError, UnicodeDecodeError):
            report["original_report_unreadable"] = True
    report["status"] = "failed"
    if not report.get("failure"):
        report["failure"] = message
    report[field] = metadata
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


def record_browser_timeout(output: Path, timeout_seconds: float) -> None:
    """Retain the raw partial report and fail at the existing process deadline."""
    _record_browser_failure(output, "supervisor_timeout", {
        "timeout_seconds": timeout_seconds,
        "scope": "Browser harness process deadline; retained checks are partial and do not qualify the case.",
    }, "Browser harness exceeded its existing supervisor deadline", "report-before-supervisor-timeout.json")


def record_browser_exit(output: Path, exit_code: int) -> None:
    """A nonzero process exit is never an on-disk running or successful case."""
    if exit_code:
        _record_browser_failure(output, "process_failure", {
            "exit_code": exit_code,
            "scope": "Browser harness returned nonzero; see the retained process log for its original cause.",
        }, "Browser harness returned a nonzero process exit", "report-before-process-exit.json")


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
    parser.add_argument('--windows-preview-script',type=Path,help='Optional absolute path to a committed external PowerShell preview; requires --windows-preview and preserves the sealed application')
    parser.add_argument('--observe-only',action='store_true',help='Diagnostic launcher observation; never a complete pass')
    parser.add_argument('--scenario',choices=('workbench','persistence','persistence-adversarial','persistence-runtime-refusal','persistence-runtime-retirement-diagnostic','persistent-backup','tools','advanced-tools','materials','cellular-art','cellular-generator','cellular-materials','cellular-strata','engine-capture','wave-visual','envelopes','goblin','launcher-features','browser-shell','catalogue','workloads','performance','material-corpus','runtime-resilience'),default='workbench')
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
    if args.windows_preview_script and (not args.windows_preview or not args.windows_preview_script.is_absolute()):
        parser.error('--windows-preview-script requires --windows-preview and an absolute path')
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
    if args.windows_preview_script:
        external_preview_identity(args.windows_preview_script,directory)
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
        with serve_snapshot(served,output,args.without_isolation,args.windows_preview,args.windows_preview_script) as (url,transport):
            browser_script = ('idbfs_probe.mjs' if args.engine_filesystem_probe else
                              'runtime_resilience_probe.mjs' if args.scenario == 'runtime-resilience' else 'browser_smoke.mjs')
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
            process_receipt = {'command':command,'served_directory':str(directory),
                               'served_snapshot_directory':str(served),'preview_transport':transport}
            (output/'process.json').write_text(json.dumps(process_receipt,indent=2)+'\n')
            try:
                with (output/'process.log').open('w',encoding='utf-8') as log:
                    environment = os.environ.copy()
                    environment['CYBERSAND_BROWSER_PYTHON'] = sys.executable
                    result = subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=args.timeout_seconds+60,env=environment)
                    record_browser_exit(output, result.returncode)
            except subprocess.TimeoutExpired:
                record_browser_timeout(output, args.timeout_seconds + 60)
                return 124
            finally:
                if args.windows_preview_script:
                    transport['external_script_unchanged'] = False
                    transport['sealed_snapshot_unchanged'] = False
                    try:
                        transport['external_script_unchanged'] = external_preview_identity(args.windows_preview_script,served) == transport['external_script']
                        transport['sealed_snapshot_unchanged'] = verify_export(served) == identity
                    except (OSError,ValueError,subprocess.SubprocessError) as error:
                        transport['verification_error'] = str(error)
                    (output/'preview-transport.json').write_text(json.dumps(transport,indent=2)+'\n',encoding='utf-8')
                    (output/'process.json').write_text(json.dumps(process_receipt,indent=2)+'\n',encoding='utf-8')
                    report_path = output/'report.json'
                    if report_path.is_file():
                        recorded = json.loads(report_path.read_text(encoding='utf-8'))
                        recorded['preview_transport'] = transport
                        report_path.write_text(json.dumps(recorded,indent=2)+'\n',encoding='utf-8')
            print((output/'process.log').read_text(encoding='utf-8'))
            if not (output/'report.json').is_file():
                print('Browser process supplied no structured report; see retained process.log')
                return 1
            report = json.loads((output/'report.json').read_text())
            if not args.engine_filesystem_probe and report.get('chromium_graphics_requested') != (args.chromium_graphics if args.browser == 'chromium' else None):
                print('Requested Chromium graphics mode mismatch')
                return 1
            if args.windows_preview_script and not (transport['external_script_unchanged'] and transport['sealed_snapshot_unchanged']):
                print('External preview or sealed application changed during qualification')
                return 1
            if report.get('build_info') != identity:
                print('Served source identity mismatch')
                return 1
            return result.returncode
    finally:
        snapshot.cleanup()


if __name__ == '__main__': raise SystemExit(main())
