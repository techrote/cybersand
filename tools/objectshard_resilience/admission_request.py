"""Validate the isolated, fresh-build admission campaign; never admit retained bytes."""
import json
import os
from request import validate, BASE_SOURCE, ROOT, common, require

BRANCH = 'integration/objectshard-m4-admission-001'
REQUEST = '.github/objectshard-admission-run.json'
INTEGRATED = '7f6563f821afbf6ed105e9247f4f20072dae4338'
MAIN = '7b991938a2b66e3d82e062873eac654eada02282'
CLOSURE_BASE = '6c98b1d57f7838319f9abc2add14682c443174ce'
CLOSURE_DONORS = {
    'admission': '3e4ef5cc20745ab0ae41e1276fba8185327bebce',
    'chemistry': '58fd48665d9af24c09a448087f8ab44a20047f3c',
    'dynamics': '9698891ebf902cbacf8adff538f3752b347084d0',
}
CLOSURE_SCOPE = 'separate current-source gates required; physical owner acceptance pending'


def validate_closure(value):
    require(value.get('schema') == 'objectshard-m4-admission-closure-campaign-v1'
            and type(value.get('request_sequence')) is int and value['request_sequence'] >= 2,
            'Unknown admission closure request')
    require(value.get('phase') == 'build' and value.get('runtime_source') is None
            and value.get('retained_runtime') is None,
            'Admission closure requires freshly built current-source runtimes')
    require(value.get('runtime_publication') is False and value.get('merge_authorized') is False
            and value.get('full_integrated_qualification') == CLOSURE_SCOPE,
            'Admission closure does not publish runtimes or authorize a merge')
    require(value.get('integrated_source') == CLOSURE_BASE and value.get('accepted_main') == MAIN
            and value.get('donors') == CLOSURE_DONORS,
            'Admission closure ancestry differs from the reviewed cumulative source')
    return value

def main():
    source = common.admit_source(ROOT)
    require(source['source_commit'] == os.environ['GITHUB_SHA']
            and os.environ['GITHUB_REF'] == 'refs/heads/' + BRANCH,
            'Unexpected admission source or branch')
    for ancestor in (BASE_SOURCE, INTEGRATED, MAIN):
        common.git(ROOT, 'merge-base', '--is-ancestor', ancestor, source['source_commit'])
    raw = common.git(ROOT, 'show', 'HEAD:' + REQUEST)
    require((ROOT / REQUEST).read_bytes() == raw, 'Admission request differs from committed bytes')
    value = json.loads(raw)
    if value.get('schema') == 'objectshard-m4-admission-closure-campaign-v1':
        validate_closure(value)
        for ancestor in (CLOSURE_BASE, *CLOSURE_DONORS.values()):
            common.git(ROOT, 'merge-base', '--is-ancestor', ancestor, source['source_commit'])
    else:
        validate(value)
        require(value.get('phase') == 'build' and value.get('integrated_source') == INTEGRATED
                and value.get('accepted_main') == MAIN, 'Only exact fresh-build admission is permitted')
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as stream:
            stream.write('phase=build\n')
    print(json.dumps({'source': source, 'request': value, 'full_ci_claimed': False}))

if __name__ == '__main__':
    main()
