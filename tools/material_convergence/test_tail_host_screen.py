import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import tail_host_screen as subject


class HostScreen(unittest.TestCase):
    def test_timed_source_must_equal_screened_source(self):
        request = {'schema': 'cybersand.material-admission-tail.request.v1',
                   'candidate_sha': subject.CANDIDATE, 'purpose': 'Registered source'}
        self.assertEqual(subject.CANDIDATE, subject.validate_timing_request(json.dumps(request).encode()))
        request['candidate_sha'] = 'a' * 40
        with self.assertRaisesRegex(ValueError, 'timed candidate'):
            subject.validate_timing_request(json.dumps(request).encode())

    def request(self, allocation=1, receipts=None):
        return {'schema': 'cybersand.material-tail-host-screen.request.v1',
                'protocol': subject.PROTOCOL, 'allocation': allocation,
                'prior_receipts': receipts or []}

    def test_exact_original_processor_only_and_no_admission_claim(self):
        for cpu in ('AMD EPYC 9V74 80-Core Processor', 'INTEL(R) XEON(R) PLATINUM 8573C', 'unavailable', 'AMD EPYC 7763'):
            row = subject.classify(cpu, 1)
            self.assertEqual('unsupported-host', row['status'])
            self.assertFalse(row['admission_requirement_closed'])
        self.assertTrue(subject.classify(subject.TARGET, 1)['stop_after_this_allocation'])
        self.assertTrue(subject.classify('unavailable', 4)['stop_after_this_allocation'])

    def test_fifth_allocation_missing_or_extra_fields_refused(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            for changed in (self.request(5), self.request(0), self.request(True), self.request(2),
                            dict(self.request(), optional_runner='other')):
                with self.assertRaises(ValueError): subject.read_request(changed, root, 'a'*64)
            self.assertEqual(1, subject.read_request(self.request(), root, 'a'*64))

    def prior(self):
        return {'protocol': subject.PROTOCOL, 'allocation': 1, 'plan_sha256': 'a'*64,
                'candidate_source': subject.CANDIDATE, 'target_cpu_model': subject.TARGET,
                'maximum_allocations': 4, 'status': 'unsupported-host', 'supported_host': False,
                'cpu_model': 'AMD EPYC 9V74 80-Core Processor', 'stop_after_this_allocation': False,
                'run_id': 123, 'run_attempt': 1, 'execution_source': 'b'*40}

    def test_exact_prior_receipt_required_and_supported_host_stops_protocol(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name); relative = subject.PREFIX+'allocation-01.json'
            path = root/relative;path.parent.mkdir(parents=True)
            changes = ({}, {'supported_host': True}, {'cpu_model': subject.TARGET},
                       {'status': 'supported-host'}, {'candidate_source': 'c'*40},
                       {'plan_sha256': 'c'*64}, {'allocation': 2}, {'run_id': None},
                       {'stop_after_this_allocation': True})
            for change in changes:
                previous = self.prior();previous.update(change)
                path.write_text(json.dumps(previous))
                receipt = {'path': relative, 'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
                if change:
                    with self.assertRaises(ValueError): subject.read_request(self.request(2,[receipt]),root,'a'*64)
                else:
                    self.assertEqual(2,subject.read_request(self.request(2,[receipt]),root,'a'*64))
                    damaged=copy.deepcopy(receipt);damaged['sha256']='0'*64
                    with self.assertRaises(ValueError):subject.read_request(self.request(2,[damaged]),root,'a'*64)
                    damaged['path']='../elsewhere'
                    with self.assertRaises(ValueError):subject.read_request(self.request(2,[damaged]),root,'a'*64)


if __name__ == '__main__':unittest.main()
