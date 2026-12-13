"""ABI, wide counters, handle retirement and explicit missing-sample controls."""
import ctypes
import os
import unittest

import process_memory_probe as probe


class ProcessMemoryTests(unittest.TestCase):
    def fake_api(self, opened=17, query_ok=True, raises=False):
        self.open_calls, self.close_calls = [], []
        def open_process(rights, inherit, pid):
            self.open_calls.append((rights, inherit, pid))
            return opened
        def query(handle, pointer, size):
            self.assertEqual(handle, opened)
            self.assertEqual(size, ctypes.sizeof(probe.ProcessMemoryCountersEx))
            if raises:
                raise OSError("API unavailable control")
            value = ctypes.cast(pointer, ctypes.POINTER(probe.ProcessMemoryCountersEx)).contents
            self.assertEqual(value.cb, size)
            value.PeakWorkingSetSize = 7 * 1024 ** 3
            value.WorkingSetSize = 5 * 1024 ** 3
            value.PrivateUsage = 11 * 1024 ** 3
            value.PeakPagefileUsage = 13 * 1024 ** 3
            return query_ok
        return open_process, query, self.close_calls.append

    def test_windows_64_bit_abi_and_full_width_counters(self):
        if ctypes.sizeof(ctypes.c_void_p) != 8:
            self.skipTest("This gate registers the Windows x64 delivery ABI")
        self.assertEqual(ctypes.sizeof(probe.ProcessMemoryCountersEx), 80)
        self.assertEqual(probe.ProcessMemoryCountersEx.PrivateUsage.offset, 72)
        actual = probe.sample_windows(123, self.fake_api())
        self.assertEqual(actual, {"peak_working_set_bytes": 7 * 1024 ** 3,
            "working_set_sample_max_bytes": 5 * 1024 ** 3,
            "private_commit_sample_max_bytes": 11 * 1024 ** 3,
            "peak_private_commit_bytes": 13 * 1024 ** 3})
        self.assertEqual(self.open_calls, [(0x1010, False, 123)])
        self.assertEqual(self.close_calls, [17])

    def test_open_refusal_has_no_fabricated_zero_or_handle_close(self):
        self.assertEqual(probe.sample_windows(123, self.fake_api(opened=None)), {})
        self.assertEqual(self.close_calls, [])

    def test_query_refusal_retires_handle(self):
        self.assertEqual(probe.sample_windows(123, self.fake_api(query_ok=False)), {})
        self.assertEqual(self.close_calls, [17])

    def test_query_exception_retires_handle(self):
        self.assertEqual(probe.sample_windows(123, self.fake_api(raises=True)), {})
        self.assertEqual(self.close_calls, [17])

    def test_live_host_process_has_positive_memory(self):
        sample = probe.sample(os.getpid())
        if os.name != "nt" and not os.path.exists("/proc/self/status"):
            self.skipTest("Live process memory provider unavailable on this platform")
        self.assertTrue(sample)
        self.assertTrue(all(type(value) is int and value > 0 for value in sample.values()))

    @unittest.skipUnless(os.name == "nt", "Actual Windows PSAPI execution requires Windows")
    def test_live_windows_repeated_queries_and_invalid_process(self):
        # Count the sampler's own OS handles independently of its close calls.
        # Prime DLL/function loading before taking the lifetime baseline.
        probe.windows_api()
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.GetCurrentProcess.argtypes, kernel.GetCurrentProcess.restype = [], ctypes.c_void_p
        kernel.GetProcessHandleCount.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
        kernel.GetProcessHandleCount.restype = ctypes.c_int
        def handles():
            count = ctypes.c_uint32()
            self.assertTrue(kernel.GetProcessHandleCount(kernel.GetCurrentProcess(), ctypes.byref(count)))
            return count.value
        before = handles()
        for _ in range(100):
            self.assertGreater(probe.sample_windows(os.getpid())["peak_working_set_bytes"], 0)
        self.assertEqual(probe.sample_windows(0), {})
        self.assertEqual(handles(), before, "Repeated process-memory sampling retains an OS handle")


if __name__ == "__main__":
    unittest.main()
