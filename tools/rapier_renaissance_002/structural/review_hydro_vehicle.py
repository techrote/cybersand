#!/usr/bin/env python3
"""Independent source/moment and polygon audit of the hydro vehicle reference.

No hydro implementation modules, Godot, native runtime or iterative root solver
are imported. Published roots are checked by separate half-plane clipping and
polygon moment formulas. This does not admit a loaded hull to the application.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import re
import subprocess
from pathlib import Path


def clip_water(vertices):
    result = []
    for a, b in zip(vertices, vertices[1:] + vertices[:1]):
        ain, bin_ = a[1] >= 0, b[1] >= 0
        if ain:
            result.append(a)
        if ain != bin_:
            t = -a[1] / (b[1] - a[1])
            result.append((a[0] + t * (b[0] - a[0]), 0.0))
    return result


def area_mx(vertices):
    crosses = [(a[0] * b[1] - b[0] * a[1], a[0] + b[0])
               for a, b in zip(vertices, vertices[1:] + vertices[:1])]
    return math.fsum(c for c, _ in crosses) / 2, math.fsum(c * x for c, x in crosses) / 6


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--evidence-dir', type=Path, required=True)
    parser.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise SystemExit('Refusing to overwrite an independent review')
    source_file = args.evidence_dir / 'vehicle-mass-reference.json'
    source_bytes = source_file.read_bytes()
    data = json.loads(source_bytes)
    sources = {}
    for path, expected in data['source_sha256'].items():
        raw = subprocess.check_output(['git', 'show', data['source_commit'] + ':' + path], cwd=args.repo)
        assert hashlib.sha256(raw).hexdigest() == expected, path
        sources[path] = raw.decode()
    profile = sources['godot/scripts/pixelboat_profile.gd']
    rectangles = [tuple(map(float, row)) for row in re.findall(
        r'\{"center":Vector2\(([-\d.]+),([-\d.]+)\),"size":Vector2\(([-\d.]+),([-\d.]+)\)\}', profile)]
    assert len(rectangles) == 6
    mass = float(re.search(r'const MASS: float = ([\d.]+)', profile)[1])
    areas = [w * h for x, y, w, h in rectangles]
    area = math.fsum(areas)
    centroid = [math.fsum(r[k] * a for r, a in zip(rectangles, areas)) / area for k in (0, 1)]
    origin_second = math.fsum(a * (x*x + y*y + (w*w+h*h)/12)
                             for (x,y,w,h), a in zip(rectangles, areas))
    inertia = mass / area * (origin_second - area * math.fsum(c*c for c in centroid))
    assert math.isclose(inertia, data['hull_reference']['inertia'], rel_tol=1e-14)
    checks = []
    max_area_error = max_first_moment = max_inertia_error = 0.0
    for case in data['cargo_cases']:
        com = case['centre_of_mass_relative_to_default']
        if case['cargo_mass'] is not None:
            mc, r = case['cargo_mass'], case['cargo_position_relative_to_default']
            expected_com = [mc*x/(mass+mc) for x in r]
            expected_inertia = inertia + mass*mc/(mass+mc)*math.fsum(x*x for x in r)
            assert max(abs(a-b) for a,b in zip(com, expected_com)) < 1e-13
            assert abs(case['mass']-(mass+mc)) < 1e-13
        elif case['id'] == 'curated_loaded':
            expected_inertia = inertia*1.6*1.4
        elif case['id'] == 'uniform_mass_1.6':
            expected_inertia = inertia*1.6
        else:
            expected_inertia = inertia
        error = abs(case['inertia']-expected_inertia)
        max_inertia_error = max(max_inertia_error, error)
        assert error < 1e-10
        roots = []
        for root in case['ideal_hydrostatic_roots']:
            if not root['found']:
                roots.append({'found': False})
                continue
            c, s = math.cos(root['angle_radians']), math.sin(root['angle_radians'])
            wet = []
            for x,y,w,h in rectangles:
                vertices = []
                for dx,dy in [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]:
                    lx,ly=x+dx-centroid[0]-com[0],y+dy-centroid[1]-com[1]
                    vertices.append((c*lx-s*ly,s*lx+c*ly+root['com_y_relative_to_waterline']))
                wet.append(area_mx(clip_water(vertices)))
            wet_area=math.fsum(a for a,mx in wet); first_moment=math.fsum(mx for a,mx in wet)
            area_error=abs(wet_area-case['mass']/data['hull_reference']['density'])
            max_area_error=max(max_area_error,area_error);max_first_moment=max(max_first_moment,abs(first_moment))
            assert area_error < 1e-9 and abs(first_moment) < 1e-8
            roots.append({'angle_radians':root['angle_radians'],'wet_area':wet_area,
                          'buoyancy_first_moment_x':first_moment,'area_error':area_error})
        checks.append({'case':case['id'],'inertia':expected_inertia,'com':com,'roots':roots})
    parser_source=sources['godot/native_extension/workbench_granular_coupling.inc']
    assert 'previous.mass != b.mass || previous.inertia != b.inertia' in parser_source
    assert '(owner.count>1 && (std::abs(mx/area)>tolerance || std::abs(my/area)>tolerance))' in parser_source
    assert 'const auto expected = com + sampled_vec(shape[0],shape[1]).rotated' in parser_source
    bridge=sources['godot/scripts/workbench_physics_bridge.gd']
    assert 'var com: Vector2 = pose * direct.center_of_mass_local' in bridge
    result={'schema':'rr002.structural.independent-hydro-vehicle-review.v1',
            'classification':'independent source and mathematical review; no backend/native execution or cargo admission',
            'source_commit':data['source_commit'],'input_sha256':hashlib.sha256(source_bytes).hexdigest(),
            'reviewer_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            'source_files_verified':len(sources),'hull_area':area,'hull_mass':mass,'hull_com':centroid,
            'hull_inertia':inertia,'cases':checks,'all_passed':True,
            'maximum_area_error':max_area_error,'maximum_first_moment_residual':max_first_moment,
            'maximum_inertia_error':max_inertia_error,
            'scope':['Public Workbench compound centroid and immutable-session contracts remain distinct from M4 Cargo',
                     'Point cargo has zero intrinsic inertia and adds no displaced solid',
                     'Published equilibrium roots independently verified; their stiffness and dynamic stability are not requalified',
                     'Full native adapter and live World transport are not executed']}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k not in ('cases','scope')}))


if __name__ == '__main__':
    main()
