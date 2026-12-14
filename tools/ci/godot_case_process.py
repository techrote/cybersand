"""Windows ownership of one unchanged Godot command, including its wrapper child.

Reuse the campaign owner's suspended Job assignment and exact live-process
handles. This proves retirement of the live tree at cleanup, not complete
historical custody of every process that already exited during the case.
"""
from __future__ import annotations

import ctypes
from pathlib import Path
import subprocess
import time

from bounded_campaign_process import _WindowsJob


class WindowsCaseProcess(_WindowsJob):
    def launch(self, command: list[str], cwd: Path, *, stdout, stderr, env) -> subprocess.Popen:
        # The existing command, output handles and profile remain unchanged.
        # Assign before resume so no engine child can escape the owned Job.
        process = subprocess.Popen(command, cwd=cwd, stdout=stdout, stderr=stderr, env=env,
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP | 0x4)  # CREATE_SUSPENDED
        self.process = process
        if not self.api.AssignProcessToJobObject(self.handle, int(process._handle)):
            raise ctypes.WinError(ctypes.get_last_error())
        self.assigned = True
        self._resume_initial_thread(process.pid)
        return process

    def retire(self, *, timeout: float = 10.0) -> dict:
        started = time.monotonic()
        deadline = started + timeout
        record = {"method": self.method, "status": "failed", "retired": False,
            "scope": "Owned Job empty and all retained live-process handles signalled",
            "timeout_seconds": timeout, "error": None, "live_pids": [],
            "parent_left_live_descendants": False}
        try:
            self._retain_members()
            # Job counters may lag an already-signalled process. The unjoined
            # child failure uses exact live handles, not that transient count.
            record["parent_left_live_descendants"] = (self.process is not None
                and self.process.poll() is not None and any(
                    pid != self.process.pid and self.api.WaitForSingleObject(handle, 0) == 258
                    for pid, handle in self.retained.items()))
            # terminate() snapshots handles before requesting termination. Its
            # finally block also kills an exact child after assignment refusal.
            self.terminate()
            record["live_pids"] = sorted(self.retained)
            if self.process is not None:
                self.process.wait(timeout=max(0.001, deadline-time.monotonic()))
            while self.active():
                remaining = deadline-time.monotonic()
                if remaining <= 0:
                    raise TimeoutError("Owned Godot process handles did not signal before cleanup deadline")
                time.sleep(min(0.02, remaining))
            record.update(status="retired", retired=True, active_processes=0)
        except Exception as error:
            record["error"] = f"{type(error).__name__}: {error}"
        finally:
            # Closing the non-inheritable, non-breakaway Job is an additional
            # kill-on-close fence, never a substitute for the observed wait.
            try:
                self.close()
            except Exception as error:
                record.update(status="failed", retired=False,
                    error=f"{type(error).__name__}: {error}")
        record["seconds"] = round(time.monotonic()-started, 6)
        return record
