"""Explicit schema-5 botanical source transition; historical gates retained."""
from pathlib import Path
import re
import tempfile
PREDECESSOR='19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
NAMES=tuple('giant-redwood banyan-tree weeping-willow umbrella-acacia fern-bracken bamboo-reed water-lily hanging-epiphyte shelf-fungus puffball-colony spiral-coral living-lattice'.split())
HARD_IDS=frozenset((186,187,188,189,191,194,196,197))
# Completed only after the integrated source commit exists; no auto-refresh.
SUCCESSOR=None

def facts(before,current,g):
    def require(ok,why):
        if not ok:raise g.CompatibilityError('botanical successor: '+why)
    old=g._catalogue_json(before['materials/catalogue/catalogue.json'])
    new=g._catalogue_json(current['materials/catalogue/catalogue.json'])
    require(old['schema_version']==4 and new['schema_version']==5 and new['scope']==old['scope'],'only schema 4 to 5 is admitted')
    a,b=old['native'],new['native']
    require(set(a)==set(b) and b['identity']=={**a['identity'],'allocated_slots':198},'exact append-only identity required')
    require(len(a['materials'])==186 and len(b['materials'])==198 and b['materials'][:186]==a['materials'],'all 186 prior descriptors must remain unchanged')
    for section in a:
        if section not in ('identity','materials','capabilities','appearance'):
            require(a[section]==b[section],'retained section changed: '+section)
    for i,name in enumerate(NAMES,186):
        row=b['materials'][i]
        require(row=={**a['materials'][167],'id':i,'name':name,'rgba':row.get('rgba')},'new descriptor must use paid local flora kernel')
        require(isinstance(row['rgba'],list) and len(row['rgba'])==4 and all(type(x)is int and 0<=x<=255 for x in row['rgba']),'invalid color')
    for section in ('capabilities','appearance'):
        require(len(b[section])==256 and b[section][:186]==a[section][:186] and b[section][198:]==a[section][198:],'metadata outside new identities: '+section)
    for i in range(186,198):
        require(b['capabilities'][i]==dict(id=i,valid=True,current_rule=True,hard_surface=i in HARD_IDS,granular_support=False,free_leveling_liquid=False,pair_participant=False),'explicit capability mismatch')
        require(b['appearance'][i]=={**a['appearance'][i],'visual_state_source':2},'appearance must use StateB')
    for enum in ('Material','RuleKernel'):
        pattern=rb'enum class '+enum.encode()+rb' : std::uint8_t \{(.*?)\n\};'
        left=re.search(pattern,before['native/include/cybersand/material.hpp'],re.S)
        right=re.search(pattern,current['native/include/cybersand/material.hpp'],re.S)
        require(left is not None and right is not None,'native enum absent')
        left=re.sub(rb'//[^\n]*',b'',left[1]).split();right=re.sub(rb'//[^\n]*',b'',right[1]).split()
        extra=[] if enum=='RuleKernel' else ''.join(f' {"".join(w.title() for w in n.split("-"))} = {i},' for i,n in enumerate(NAMES,186)).encode().split()
        require(right==left+extra,'native enum prefix changed')
    immutable=(
      'native/include/cybersand/precision_storage.hpp','native/include/cybersand/quantity_ledger.hpp',
      'native/include/cybersand/interaction_rules.hpp','native/include/cybersand/material_rules.hpp',
      'native/include/cybersand/material_audition.hpp','native/include/cybersand/transport_policy.hpp',
      'native/include/cybersand/water_experiment_policy.hpp','native/include/cybersand/liquid_solver_policy.hpp',
      'native/src/material_rules.cpp','native/src/world_quantity.inc','native/src/world_inertial.inc',
      'native/src/world_living_kernels.inc','native/src/material_renaissance_exotic.inc',
      'native/src/material_renaissance002_artistic.inc','native/src/material_renaissance002_living.inc',
      'godot/scripts/interaction_policy.gd','godot/scripts/transport_profiles.gd',
      'docs/reference/liquid-run-receipt-vectors.json','docs/reference/water-normalization-vectors.json',
      'tools/lcb/derive_capability_matrix.py','tools/lcb/native_policy_artifacts.py','tools/lcb/policy_contract.py')
    for path in immutable:require(g.lf(before[path])==g.lf(current[path]),'retained law/carrier changed: '+path)
    replacements={
      'native/src/world.cpp':[
       ('// Four-byte hot cell: byte material ID, two material-specific state\n    // registers, and one update epoch. Temperature remains an optional','// Eight-byte PrecisionStorage hot cell: material ID, two material-specific\n    // registers (including 16-bit state_a), and update epoch. Temperature remains an optional'),
       ('if (material != Material::Water && state_a_value > 255)','if (material != Material::Water && !megaflora::is_flora(material) && state_a_value > 255)'),
       ('if(material<=Material::LatticeTree) colour=','if(megaflora::is_woody(material)) colour='),
       ('else if(material<=Material::FloatingFern) colour=','else if(megaflora::is_colony(material)) colour=')],
      'native/src/world_pressure.inc':[
       ('if (value != Material::Water && a > 255U) refuse_state("byte state out of domain");','if (value != Material::Water && !megaflora::is_flora(value) && a > 255U) refuse_state("byte state out of domain");')]}
    for path,changes in replacements.items():
        expected=g.lf(before[path]).decode()
        for prior,after in changes:
            require(expected.count(prior)==1,'ambiguous source boundary');expected=expected.replace(prior,after)
        require(expected.encode()==g.lf(current[path]),'unrelated World law changed: '+path)
    return dict(from_schema=4,to_schema=5,retained_material_rows=186,appended_ids=list(range(186,198)),appended_kernels=[],invalid_id=10,existing_cell_bytes=8,additional_cell_bytes=0,development_bits=8,nutrient_bits=8,explicit_new_hard_surface_ids=sorted(HARD_IDS))


def check(root,lock,targets,repository,g):
    def require(ok,why):
        if not ok:raise g.CompatibilityError('botanical successor: '+why)
    route=SUCCESSOR;fields={'predecessor_commit','source_commit','inputs_lf_sha256','record','mission','disposition'}
    require(isinstance(route,dict) and set(route)==fields,'missing complete explicit source checkpoint (Draft/HOLD)')
    predecessor,commit=route['predecessor_commit'],route['source_commit']
    require(predecessor==PREDECESSOR and isinstance(commit,str) and re.fullmatch('[0-9a-f]{40}',commit) and commit!=predecessor,'full source identity required')
    require(route['mission']=='MEGAFLORA-002' and route['disposition']=='Draft/HOLD','only MEGAFLORA-002 Draft/HOLD is admitted')
    require(g._is_ancestor(repository,predecessor,commit) and g._is_ancestor(repository,commit,'HEAD'),'source checkpoint outside admitted ancestry')
    pins=route['inputs_lf_sha256'];require(isinstance(pins,dict) and set(pins)==g.MEGAFLORA_INPUTS,'exact protected input inventory required')
    before={name:g._retained_file(repository,predecessor,name) for name in g.MEGAFLORA_INPUTS}
    with tempfile.TemporaryDirectory(prefix='catalogue-retained-827-') as directory:
        retained=Path(directory)
        for name,data in before.items():
            p=retained/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
        prior=g.megaflora_catalogue_successor(retained,lock,targets,repository)
    current={};record=[predecessor,commit,route['mission'],'Draft/HOLD',prior['source_commit']]
    for name,expected in sorted(pins.items()):
        p=root/name
        require(isinstance(expected,str) and re.fullmatch('[0-9a-f]{64}',expected),'invalid digest '+name)
        require(g.sha(g._retained_file(repository,commit,name))==expected,'retained source pin mismatch '+name)
        require(not p.is_symlink() and p.is_file(),'source must be a regular file '+name)
        current[name]=p.read_bytes();require(g.sha(current[name])==expected,'source-byte drift requires a further reviewed checkpoint: '+name)
        record.extend([name,expected,g.sha(before[name])])
    g._successor_record(repository,route['record'],record)
    identity=facts(before,current,g)
    require(g.native_capability_consumers(root)==[g.NATIVE_CAPABILITY_CONSUMER],'unadmitted capability consumer')
    catalogue=g._catalogue_json(current['materials/catalogue/catalogue.json']);generated=g.lf(current[g.NATIVE_CAPABILITY_HEADER]).decode()
    for field,symbol in (('hard_surface','kHardSurface'),('granular_support','kGranularSupport')):
        words=[0]*4
        for row in catalogue['native']['capabilities']:
            if row[field]:words[row['id']>>6]|=1<<(row['id']&63)
        match=re.search(rf'\b{symbol}\s*\{{\{{(.*?)\}}\}};',generated,re.S)
        actual=[] if match is None else re.findall(r'0x([0-9a-fA-F]{16})ULL',match[1])
        require([int(word,16) for word in actual]==words,'stale generated '+field)
    return {**identity,'predecessor_commit':predecessor,'source_commit':commit,'input_count':len(pins),'record':route['record'],'mission':route['mission'],'disposition':'Draft/HOLD','runtime_execution':False,'prior_identity_successor':prior}
