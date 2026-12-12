import unittest

from request import paint_trace_mode


class DiagnosticBoundary(unittest.TestCase):
    def test_existing_requests_do_not_enable_trace(self):
        self.assertIs(paint_trace_mode({}), False)

    def test_trace_refuses_publication_delivery_registry_or_rebuild(self):
        request = {"paint_trace": True, "mode": "reuse", "deliver": False,
                   "canonical_registry": False, "publish_runtime": False}
        self.assertIs(paint_trace_mode(request), True)
        for field in ("deliver", "canonical_registry", "publish_runtime"):
            with self.subTest(field=field), self.assertRaises(ValueError):
                paint_trace_mode(dict(request, **{field: True}))
        for mode in ("build", "disabled"):
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                paint_trace_mode(dict(request, mode=mode))
        with self.assertRaises(ValueError):
            paint_trace_mode(dict(request, paint_trace=1))


if __name__ == "__main__":
    unittest.main()
