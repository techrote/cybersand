#!/usr/bin/env python3
"""Refuse timing that hides deferred observation work or missing consumers."""
import unittest
from unittest import mock
import run_observation_cost as reader


class ObservationCostAdmission(unittest.TestCase):
    def test_causal_scope_requires_exact_registered_changes(self):
        owner = reader.original.OWNER
        bridge = 'godot/scripts/rapier_physics_bridge.gd'
        for scope, paths in [('owner',[owner]),('completed-transform-capture',[owner,bridge])]:
            with mock.patch.object(reader.admission,'git',return_value='\n'.join(paths)):
                self.assertEqual(reader.source_changes(None,'reference','candidate',scope),paths)
            for changes in ([],paths+['godot/scripts/main.gd'],['native/src/world.cpp']):
                with mock.patch.object(reader.admission,'git',return_value='\n'.join(changes)):
                    with self.assertRaisesRegex(ValueError,'registered implementation changes'):
                        reader.source_changes(None,'reference','candidate',scope)
        with mock.patch.object(reader.admission,'git',return_value='\n'.join([owner,bridge])):
            with self.assertRaisesRegex(ValueError,'registered implementation changes'):
                reader.source_changes(None,'reference','candidate','owner')
        with self.assertRaisesRegex(ValueError,'Unregistered observation causal scope'):
            reader.source_changes(None,'reference','candidate','arbitrary')

    def specimen(self,interval=1):
        case = {'observe_every':interval,'warmup':60,'steps':3,'bodies':16}
        ticks = [tick+1 for tick in range(63) if interval and tick%interval == 0]
        rows = [[tick,10,4,14,int(bool(interval and (tick-1)%interval == 0)),int(bool(interval and (tick-1)%interval == 0))]
            for tick in range(61,64)]
        return {'config':case,'observation_cost_schema':'cybersand.rapier-production.observation-cost.v1',
            'observation_cost_columns':reader.COLUMNS,'observation_cost_samples':rows,
            'observation_calls':len(ticks),'observation_trace':[[tick,'a'*64] for tick in ticks],
            'timings':[[0,2,2,3,3,10,1,1,0,1] for _ in rows]}

    def test_modes_include_cost_and_require_exact_invocation_schedule(self):
        for interval,count in [(0,0),(1,3),(30,1)]:
            result = reader.inspect_observation_result(self.specimen(interval))
            self.assertEqual(result['calls_in_measured_window'],count)
            self.assertEqual(result['inclusive_semantic_ticks_s'],1e6/14)
        value = self.specimen()
        value['config'] = {key:float(number) for key,number in value['config'].items()}
        self.assertEqual(reader.inspect_observation_result(value)['calls_in_measured_window'],3)
        for malformed in (True,1.5,float('inf')):
            value['config']['observe_every'] = malformed
            with self.assertRaisesRegex(ValueError,'Malformed observation configuration'):
                reader.inspect_observation_result(value)

    def test_lazy_work_outside_timer_cannot_appear_as_speedup(self):
        value = self.specimen()
        value['observation_cost_samples'][0][3] = 10
        with self.assertRaisesRegex(ValueError,'excludes consumer cost'):
            reader.inspect_observation_result(value)

    def test_omitted_duplicate_or_stale_observer_delivery_refuses(self):
        for key in ('observation_calls','observation_trace'):
            value = self.specimen()
            value[key] = 0 if key.endswith('calls') else value[key][:-1]
            with self.subTest(key=key):
                with self.assertRaises(ValueError):reader.inspect_observation_result(value)
        for index,changed in [(0,60),(4,0),(5,0)]:
            value = self.specimen();value['observation_cost_samples'][0][index]=changed
            with self.subTest(index=index):
                with self.assertRaisesRegex(ValueError,'cadence or invocation'):
                    reader.inspect_observation_result(value)

    def test_observation_cost_must_bind_original_transaction(self):
        value = self.specimen();value['observation_cost_samples'][0][1]=9
        with self.assertRaisesRegex(ValueError,'bind original phases'):
            reader.inspect_observation_result(value)

    def test_nonfinite_boolean_negative_and_missing_samples_refuse(self):
        for bad in (-1,False,float('nan'),float('inf')):
            value = self.specimen();value['observation_cost_samples'][0][2]=bad
            with self.subTest(bad=bad):
                with self.assertRaisesRegex(ValueError,'malformed observation costs'):
                    reader.inspect_observation_result(value)
        value = self.specimen();value['observation_cost_samples'].pop()
        with self.assertRaisesRegex(ValueError,'Incomplete observation cost samples'):
            reader.inspect_observation_result(value)


if __name__ == '__main__':
    unittest.main()
