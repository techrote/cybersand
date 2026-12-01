"""Validate the isolated, fresh-build admission campaign; never admit retained bytes."""
import json
import os
from request import validate, BASE_SOURCE, ROOT, common, require

BRANCH = 'integration/objectshard-m4-admission-001'
REQUEST = '.github/objectshard-admission-run.json'
INTEGRATED = '7f6563f821afbf6ed105e9247f4f20072dae4338'
MAIN = '7b991938a2b66e3d82e062873eac654eada02282'

def main():
    source = common.admit_source(ROOT)
    require(source['source_commit'] == os.environ['GITHUB_SHA']
            and os.environ['GITHUB_REF'] == 'refs/heads/' + BRANCH,
            'Unexpected admission source or branch')
    for ancestor in (BASE_SOURCE, INTEGRATED, MAIN):
        common.git(ROOT, 'merge-base', '--is-ancestor', ancestor, source['source_commit'])
    raw = common.git(ROOT, 'show', 'HEAD:' + REQUEST)
    require((ROOT / REQUEST).read_bytes() == raw, 'Admission request differs from committed bytes')
    value = validate(json.loads(raw))
    require(value.get('phase') == 'build' and value.get('integrated_source') == INTEGRATED
            and value.get('accepted_main') == MAIN, 'Only exact fresh-build admission is permitted')
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as stream:
            stream.write('phase=build\n')
    print(json.dumps({'source': source, 'request': value, 'full_ci_claimed': False}))

if __name__ == '__main__':
    main()
