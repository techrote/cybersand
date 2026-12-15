"""Explicit schema-5 botanical source transition; historical gates retained."""
from pathlib import Path
import re
import tempfile
PREDECESSOR='19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
NAMES=tuple('giant-redwood banyan-tree weeping-willow umbrella-acacia fern-bracken bamboo-reed water-lily hanging-epiphyte shelf-fungus puffball-colony spiral-coral living-lattice'.split())
HARD_IDS=frozenset((186,187,188,189,191,194,196,197))
# Completed only after the integrated source commit exists; no auto-refresh.
SUCCESSOR = {'disposition': 'Draft/HOLD',
 'inputs_lf_sha256': {'docs/reference/liquid-policy-wire-vectors.json': '00423789d0b6196a3d7ec0c29011ed1bbfe54f45a2ea1952ba1aef359dfd0276',
                      'docs/reference/liquid-run-receipt-vectors.json': '5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8',
                      'docs/reference/liquid-solver-capability-matrix.json': '67e719b04eef3befd465e3272ec48a2cac5e625259a5116972d2f27470dc6c5f',
                      'docs/reference/water-normalization-vectors.json': 'ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17',
                      'godot/scripts/cell_world.gd': '7c7a94a51a25d5a06eaa7487e328b9df3e8a117db69c930c29881d50bc433f97',
                      'godot/scripts/interaction_policy.gd': '7f5da5e4f7f850c6899d1208a7d4d4ac1b53aa8fe63703970b6c2cbb3ee9bd47',
                      'godot/scripts/material_appearance_lut.gd': '99f4fc315141d3fdf2767207ab54cae3380abee832f2cba284211ca883038cee',
                      'godot/scripts/transport_profiles.gd': 'ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21',
                      'godot/shaders/material_palette.gdshader': 'fff1610ec555e7a689292f1acc950cee3fbff53f3c9604619cd2099d3cbb8425',
                      'materials/catalogue/catalogue.json': 'd5b359741232c6660858f254a26658545279b1c3f2473e895447a88711d6df0f',
                      'native/include/cybersand/interaction_rules.hpp': 'aaffab99ddc7413f82a77de69b9d97aea37bd8cf46211b867ed303a6776448a5',
                      'native/include/cybersand/liquid_policy_catalogue.hpp': '643d682a17b33b3e698f4c75d037d111c07777109ad45e11bf57ece3293bfee5',
                      'native/include/cybersand/liquid_solver_policy.hpp': 'c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e',
                      'native/include/cybersand/material.hpp': '573ddc76efc087bdc589126870b8bc5e251b3dbe59690b9cb75460877ab77dfc',
                      'native/include/cybersand/material_appearance.hpp': '19fc28cfb6d3b3b613b0f969c32f6231f84654366e4847bc02c4dea6db63333e',
                      'native/include/cybersand/material_audition.hpp': '5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3',
                      'native/include/cybersand/material_capabilities.hpp': '30b9a2feea79f1cce96763064c41111f7fafe2311647185d8ff7660949963797',
                      'native/include/cybersand/material_rules.hpp': '175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362',
                      'native/include/cybersand/megaflora.hpp': '65da81bcdba60cdbf0228b8c6836b4b31d0ec7edad913ecb35f1cde5833c5f0d',
                      'native/include/cybersand/megaflora_colonies.hpp': '4ec85227d49118dee5659be907062f0ebae6c61d5e85ac3bcadd0a63254e374b',
                      'native/include/cybersand/megaflora_fungal.hpp': '09f088b458762dbf3e54d7d46d057809af275973e506b6a6d14f4c9ed93556a5',
                      'native/include/cybersand/megaflora_woody.hpp': 'e1caccd738a6d1fce7dd646164d4222bbd249d8d0a46fc7e3ec2aabbf6575085',
                      'native/include/cybersand/precision_storage.hpp': '7b7bbdfa6ac5618665b22cf619bbba64c03caeea997a24c94ebdff9902dd4266',
                      'native/include/cybersand/quantity_ledger.hpp': 'd8c6463c7cea7193e8257115f6eddee911cc85467d5f2ab9be830f6ee7756a79',
                      'native/include/cybersand/transport_policy.hpp': '5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29',
                      'native/include/cybersand/water_experiment_policy.hpp': '60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf',
                      'native/src/material_renaissance002_artistic.inc': '62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a',
                      'native/src/material_renaissance002_living.inc': 'a5d057be069d25e5659dd85ff5bac18e3234d980739bca64bf366704a6666f85',
                      'native/src/material_renaissance_exotic.inc': '2b487d4e9ead80329773b452f09ef1d4b154a43d002fc3e614bcaeaa9ede1ac8',
                      'native/src/material_rules.cpp': '94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d',
                      'native/src/world.cpp': '72c02ca9174392daca812b4f521ae73fbaaac21d228fdea6bbbbc7589e24896b',
                      'native/src/world_inertial.inc': '51fa78b33df7ea5e7e468c670b348ae24a19fd41905e2e78d9e841fa99af1491',
                      'native/src/world_living_kernels.inc': '1e0d4f83704da27334ef139815ab98c3c7acdbc6b6073d5c700c350c2276095a',
                      'native/src/world_megaflora.inc': '22a0fb3bbdd55782c7453043c4054711edc5dad6d6b46c0e070d299b23393ccb',
                      'native/src/world_pressure.inc': 'afebf3acd88b43405e3ab0f858beeb3d31dbc453c6c20a6f3dc86aad075caf04',
                      'native/src/world_quantity.inc': '4ff7dd56d93d389cb3451dae82619edf0934d2bed5703ce673e1a5d95310d489',
                      'tools/lcb/derive_capability_matrix.py': '8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea',
                      'tools/lcb/native_policy_artifacts.py': '1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230',
                      'tools/lcb/policy_contract.py': '8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98',
                      'tools/material_catalogue/compiler.py': '0ecf5db60ace5d1793315be317760bab89ca7cfb6a42b322b1ded72da821b748',
                      'tools/material_catalogue/native_capabilities.py': '1b20bd467e62e5f64c293ee7cb3f087c3d386a577a62a3bd669fbf857d8a3ccf'},
 'mission': 'MEGAFLORA-002',
 'predecessor_commit': '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d',
 'record': 'docs/audits/2026-12-02-megaflora-002-source-transition.md',
 'source_commit': '3c5e95ca71f5b4276e2607979ae6d11378b51a32'}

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


def retained_mechanical_context(optimization, repository, g):
    """Keep the exact M5 reader admission under its authenticated old World.

    The caller has already validated the complete current optimisation chain.
    A later 010A World is never relabelled as the historical M5 checkpoint.
    """
    import botanical_optimizations as reviewed
    if optimization is None:
        return None
    if optimization['mission'] == reviewed.OBJECTSHARD_RECONCILIATION_MISSION:
        return optimization
    if optimization['mission'] not in (reviewed.DEVELOPMENT_BASELINE_MISSION,
            reviewed.WAVE_HYBRID_MISSION, reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
            reviewed.WAVE_DISCHARGE_MISSION, reviewed.WAVE_DISCHARGE_HASH_MISSION):
        return None
    import mechanical_consumers
    def require(ok, why):
        if not ok:
            raise g.CompatibilityError('botanical successor: retained M5 predecessor ' + why)
    chain = optimization['transitions']
    prior = [(index, row) for index, row in enumerate(chain)
             if row['mission'] == reviewed.OBJECTSHARD_RECONCILIATION_MISSION]
    current = [(index, row) for index, row in enumerate(chain)
               if row['mission'] == reviewed.DEVELOPMENT_BASELINE_MISSION]
    if optimization['mission'] in (reviewed.WAVE_HYBRID_MISSION, reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
                                   reviewed.WAVE_DISCHARGE_MISSION, reviewed.WAVE_DISCHARGE_HASH_MISSION):
        hybrid = [(index, row) for index, row in enumerate(chain)
                  if row['mission'] == reviewed.WAVE_HYBRID_MISSION]
        require(len(hybrid) == 3 and {row['path'] for _, row in hybrid} ==
                reviewed.MISSION_PATHS[reviewed.WAVE_HYBRID_MISSION],
                'requires its exact three Wave Hybrid source records')
        require(current and max(index for index, _ in current) < min(index for index, _ in hybrid),
                '010A must precede the Wave Hybrid source records')
        hybrid_source = (optimization['source_commit'] if optimization['mission'] == reviewed.WAVE_HYBRID_MISSION
                         else "18acc5f91fa041535a58c5791b6ab36c5a58158e")
        require({row['source_commit'] for _, row in hybrid} == {hybrid_source},
                'requires the same Wave Hybrid source identity')
        if optimization['mission'] in (reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION, reviewed.WAVE_DISCHARGE_MISSION,
                                       reviewed.WAVE_DISCHARGE_HASH_MISSION):
            refusal = [(index, row) for index, row in enumerate(chain)
                       if row['mission'] == reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION]
            registered_refusal = [row for row in reviewed.TRANSITIONS
                                  if row['mission'] == reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION]
            refusal_source = (optimization['source_commit']
                              if optimization['mission'] == reviewed.WAVE_HYBRID_LEGACY_REFUSAL_MISSION
                              else "ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2")
            require(len(registered_refusal) == 1 and len(refusal) == 1
                    and refusal[0][1] == registered_refusal[0]
                    and refusal[0][1]['source_commit'] == refusal_source,
                    'requires its exact single legacy-save refusal record')
            require(max(index for index, _ in hybrid) < refusal[0][0]
                    and g._is_ancestor(repository, hybrid_source, refusal_source),
                    'Wave Hybrid must precede the legacy-save refusal')
            if optimization['mission'] in (reviewed.WAVE_DISCHARGE_MISSION, reviewed.WAVE_DISCHARGE_HASH_MISSION):
                discharge = [(index, row) for index, row in enumerate(chain)
                             if row['mission'] == reviewed.WAVE_DISCHARGE_MISSION]
                registered = [row for row in reviewed.TRANSITIONS if row['mission'] == reviewed.WAVE_DISCHARGE_MISSION]
                discharge_source = (optimization['source_commit'] if optimization['mission'] == reviewed.WAVE_DISCHARGE_MISSION
                                    else "76cd2ad747058091cce469d36d73ba3c72c64f9b")
                require(len(registered) == 2 and len(discharge) == 2
                        and [row for _, row in discharge] == registered
                        and {row['path'] for _, row in discharge} == reviewed.MISSION_PATHS[reviewed.WAVE_DISCHARGE_MISSION]
                        and {row['source_commit'] for _, row in discharge} == {discharge_source},
                        'requires its exact two drain-slot source records')
                require(refusal[0][0] < min(index for index, _ in discharge)
                        and g._is_ancestor(repository, refusal_source, discharge_source),
                        'legacy-save refusal must precede the drain slot')
                if optimization['mission'] == reviewed.WAVE_DISCHARGE_HASH_MISSION:
                    corrected = [(index, row) for index, row in enumerate(chain)
                                 if row['mission'] == reviewed.WAVE_DISCHARGE_HASH_MISSION]
                    registered_hash = [row for row in reviewed.TRANSITIONS if row['mission'] == reviewed.WAVE_DISCHARGE_HASH_MISSION]
                    require(len(registered_hash) == 1 and len(corrected) == 1
                            and corrected[0][1] == registered_hash[0]
                            and corrected[0][1]['source_commit'] == optimization['source_commit'],
                            'requires its exact single drain physical-hash record')
                    require(max(index for index, _ in discharge) < corrected[0][0]
                            and g._is_ancestor(repository, discharge_source, optimization['source_commit']),
                            'drain slot must precede the physical-hash correction')
    require(len(prior) == 2 and {row['path'] for _, row in prior} ==
            reviewed.MISSION_PATHS[reviewed.OBJECTSHARD_RECONCILIATION_MISSION],
            'requires its exact two World source records')
    route = mechanical_consumers.REGISTRATION
    source = route.get('source_commit') if isinstance(route, dict) else None
    require(isinstance(source, str) and re.fullmatch('[0-9a-f]{40}', source),
            'requires the complete retained reader source identity')
    require({row['source_commit'] for _, row in prior} == {source},
            'source does not match the retained reader registration')
    require(current and max(index for index, _ in prior) < min(index for index, _ in current)
            and chain[-1]['mission'] == optimization['mission']
            and chain[-1]['source_commit'] == optimization['source_commit'],
            'must precede the authenticated current source')
    require(g._is_ancestor(repository, optimization['base_source_commit'], source)
            and g._is_ancestor(repository, source, optimization['source_commit']),
            'is outside the retained current-source ancestry')
    return {'mission': reviewed.OBJECTSHARD_RECONCILIATION_MISSION,
            'source_commit': source, 'base_source_commit': optimization['base_source_commit']}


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
    current={};frozen={};record=[predecessor,commit,route['mission'],'Draft/HOLD',prior['source_commit']]
    import botanical_optimizations
    optimization = (botanical_optimizations.admitted(root,repository,route,g)
                    if botanical_optimizations.TRANSITIONS else None)
    for name,expected in sorted(pins.items()):
        p=root/name
        require(isinstance(expected,str) and re.fullmatch('[0-9a-f]{64}',expected),'invalid digest '+name)
        frozen[name]=g._retained_file(repository,commit,name)
        require(g.sha(frozen[name])==expected,'retained source pin mismatch '+name)
        require(not p.is_symlink() and p.is_file(),'source must be a regular file '+name)
        current[name]=p.read_bytes()
        if optimization is None:
            require(g.sha(current[name])==expected,'source-byte drift requires a further reviewed checkpoint: '+name)
        else:
            require(current[name]==optimization['sources'][name],'source changed during reviewed optimisation verification: '+name)
        record.extend([name,expected,g.sha(before[name])])
    g._successor_record(repository,route['record'],record)
    # Authenticate the original schema transition against its original source.
    # Separately reviewed native optimisations cannot repin descriptors, storage,
    # liquid laws or these historical facts; their exact chain was checked above.
    identity=facts(before,frozen if optimization is not None else current,g)
    readers = None
    reader_context = retained_mechanical_context(optimization, repository, g)
    if reader_context is not None:
        import mechanical_consumers
        readers = mechanical_consumers.admitted(root, repository, reader_context, g)
    else:
        require(g.native_capability_consumers(root)==[g.NATIVE_CAPABILITY_CONSUMER],'unadmitted capability consumer')
    catalogue=g._catalogue_json(current['materials/catalogue/catalogue.json']);generated=g.lf(current[g.NATIVE_CAPABILITY_HEADER]).decode()
    for field,symbol in (('hard_surface','kHardSurface'),('granular_support','kGranularSupport')):
        words=[0]*4
        for row in catalogue['native']['capabilities']:
            if row[field]:words[row['id']>>6]|=1<<(row['id']&63)
        match=re.search(rf'\b{symbol}\s*\{{\{{(.*?)\}}\}};',generated,re.S)
        actual=[] if match is None else re.findall(r'0x([0-9a-fA-F]{16})ULL',match[1])
        require([int(word,16) for word in actual]==words,'stale generated '+field)
    result={**identity,'predecessor_commit':predecessor,'source_commit':commit,'input_count':len(pins),'record':route['record'],'mission':route['mission'],'disposition':'Draft/HOLD','runtime_execution':False,'prior_identity_successor':prior}
    if optimization is not None:
        result['identity_source_commit']=commit
        result['source_commit']=optimization['source_commit']
        result['reviewed_optimizations']={key:value for key,value in optimization.items() if key!='sources'}
    if readers is not None:
        result['reviewed_capability_readers'] = readers
    return result
