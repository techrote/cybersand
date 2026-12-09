import copy
import json
import unittest
import run_paused_publication_controls as observer


class Refusals(unittest.TestCase):
    def marker(self):
        return {'schema':'cybersand.completion005.paused-publication-idle.v1',
                'owner_joined':True, 'native_tick_credit':0, 'heartbeat_usec':100000,
                'poll_usec':1000, 'waits':2, 'polls':3, 'wait_usec':3200,
                'wakes':{'heartbeat':1, 'owner_work_or_identity':1}}

    def read(self, row, arm='1'):
        return observer.wait_markers('CYBERSAND_PAUSED_PUBLICATION_IDLE '+json.dumps(row), arm)

    def test_exact_worker_frontier_only(self):
        self.assertTrue(observer.admitted_worker_delta(['godot/scripts/simulation_worker.gd']))
        for paths in ([], ['godot/scripts/main.gd'], ['godot/scripts/simulation_worker.gd','godot/shaders/material_palette.gdshader'],
                      ['godot/scripts/simulation_worker.gd']*2):
            with self.subTest(paths=paths):self.assertFalse(observer.admitted_worker_delta(paths))

    def test_enabled_witness_and_disabled_absence(self):
        result=self.read(self.marker())
        self.assertEqual(result['waits'],2)
        self.assertFalse(result['performance_benefit_proved'])
        self.assertEqual(observer.wait_markers('', '0')['waits'],0)
        with self.assertRaises(ValueError):self.read(self.marker(),'0')
        with self.assertRaises(ValueError):observer.wait_markers('', '1')

    def test_scope_credit_and_owner_refused(self):
        for key,value in (('schema','foreign'),('owner_joined',False),('native_tick_credit',1),
                          ('heartbeat_usec',100001),('poll_usec',2000)):
            row=self.marker();row[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):self.read(row)

    def test_counter_and_wake_forgery_refused(self):
        for key in ('waits','polls','wait_usec'):
            for value in (-1,True,1.0,'1',None):
                row=self.marker();row[key]=value
                with self.subTest(key=key,value=value),self.assertRaises(ValueError):self.read(row)
        for value in ({'foreign':2},{'heartbeat':True},{'heartbeat':1},None):
            row=self.marker();row['wakes']=copy.deepcopy(value)
            with self.subTest(value=value),self.assertRaises(ValueError):self.read(row)


if __name__ == '__main__':unittest.main()
