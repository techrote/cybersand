import copy
from pathlib import PureWindowsPath
import unittest
import review
import review_consumers as consumer


class ConsumerCustodyTests(unittest.TestCase):
    def registration(self):
        return {'schema':'cybersand.material-convergence.consumer-review-request.v1','source_commit':review.SOURCE,
            'source_tree':review.TREE,'run_id':review.RUN,'run_attempt':1,'runtime_publication':False,
            'physical_owner_acceptance':False,'artifacts':{
                'windows-build':{'id':15671616836,'bytes':11430645,'sha256':'d3953805fd50d014350143474dfdcd91323912579db300cd0d9bc6eae781e5b5'},
                'relocated':{'id':1,'bytes':5,'sha256':'a'*64},'independent':{'id':2,'bytes':7,'sha256':'b'*64}}}

    def test_complete_registration(self):
        self.assertEqual(set(consumer.validate_registration(self.registration())),set(consumer.PRODUCERS))

    def test_missing_and_aliased_consumer_refused(self):
        for mode in ('missing','alias','new_build'):
            value=self.registration()
            if mode=='missing':del value['artifacts']['relocated']
            elif mode=='alias':value['artifacts']['relocated']['id']=2
            else:value['artifacts']['windows-build']['sha256']='c'*64
            with self.subTest(mode=mode),self.assertRaises(ValueError):consumer.validate_registration(value)

    def test_another_source_or_attempt_refused(self):
        for key,value in (('source_commit','0'*40),('source_tree','0'*40),('run_attempt',2),('runtime_publication',True)):
            registration=self.registration();registration[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):consumer.validate_registration(registration)

    def test_incomplete_or_failed_actual_producer_refused(self):
        expected=self.registration()['artifacts']['independent']
        job={'id':143965664130,'name':'Independently downloaded Windows archive and shipped commands',
            'run_id':review.RUN,'run_attempt':1,'head_sha':review.SOURCE,'status':'completed','conclusion':'success'}
        artifact={'id':2,'name':f'megaflora-performance-001-independent-windows-{review.SOURCE}-{review.RUN}-1',
            'size_in_bytes':7,'digest':'sha256:'+'b'*64,'expired':False,
            'workflow_run':{'id':review.RUN,'head_sha':review.SOURCE}}
        consumer.validate_producer('independent',expected,artifact,job)
        for key,value in (('conclusion','failure'),('conclusion','skipped'),('status','in_progress'),('run_attempt',2)):
            changed=copy.deepcopy(job);changed[key]=value
            with self.subTest(key=key,value=value),self.assertRaises(ValueError):
                consumer.validate_producer('independent',expected,artifact,changed)


class NativeShippedBindingTests(unittest.TestCase):
    def fixture(self):
        package = PureWindowsPath(r'C:\Fresh extraction with spaces')
        output = PureWindowsPath(r'D:\unrelated\native-comparison')
        independent = {'shipped_launcher': {'process': {'command': [str(package/'Open Workbench.cmd')]}},
            'processes': {'native_comparison': {'command': [str(package/'Compare native performance.cmd'),
                '--noninteractive', '--output', str(output), '--workers', '1']}}}
        bundle = {'source_inputs': {}, 'builds': {}, 'binaries': {}}
        for index, role in enumerate(('control', 'candidate')):
            bundle['source_inputs'][role] = {'commit': str(index)*40, 'native_inputs_sha256': str(index)*64}
            bundle['builds'][role] = {'binary_sha256': str(index)*64, 'compiler': 'registered compiler'}
            bundle['binaries'][role] = {'file': role+'-megaflora-scale.exe', 'sha256': str(index)*64}
        native = {'source_inputs': copy.deepcopy(bundle['source_inputs']), 'builds': copy.deepcopy(bundle['builds']), 'groups': []}
        for case in ('case-a', 'case-b', 'case-c'):
            runs=[]
            for sequence, role in enumerate(('control', 'candidate', 'candidate', 'control')):
                command=[str(package/'native-comparison'/bundle['binaries'][role]['file']),
                    str(output/'runs'/(case+'-w1')/f'{sequence}-{role}'), 'remaining-frozen-arguments']
                runs.append({'role':role,'sequence':sequence,'process':{'command':command}})
            native['groups'].append({'case':case,'workers':1,'runs':runs})
        return independent, native, bundle

    def test_all_twelve_exact_paths_are_bound(self):
        result=consumer.verify_shipped_native_bindings(*self.fixture())
        self.assertEqual(len(result['process_bindings']),12)

    def test_wrong_executable_or_output_refused(self):
        for index in (0,1):
            independent,native,bundle=self.fixture()
            native['groups'][0]['runs'][0]['process']['command'][index]=r'C:\other\substitution'
            with self.subTest(index=index),self.assertRaises(ValueError):
                consumer.verify_shipped_native_bindings(independent,native,bundle)

    def test_source_build_and_omitted_process_refused(self):
        for mode in ('source','build','omitted'):
            independent,native,bundle=self.fixture()
            if mode=='source':native['source_inputs']['candidate']['commit']='f'*40
            elif mode=='build':native['builds']['candidate']['compiler']='another compiler'
            else:native['groups'][0]['runs'].pop()
            with self.subTest(mode=mode),self.assertRaises(ValueError):
                consumer.verify_shipped_native_bindings(independent,native,bundle)


if __name__=='__main__':unittest.main()
