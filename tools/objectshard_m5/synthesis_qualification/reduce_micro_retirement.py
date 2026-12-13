"""Independent actual compact-to-native material and resource retirement oracle."""
from collections import Counter
import math
from canonical import digest_value, integer, require, verify_exact_rectangles
from reduce_engine import atoms, close, grid_integer, mass_properties, vector


def physical(record, captured, width, resource, space, installed):
    require(record.get('verified') is True and record.get('installed') is installed,
            'Missing actual compact resource observation')
    require(digest_value(record['resource_id']) == resource and resource > 0 and
            digest_value(record['space_id']) == (space if installed else 0) and
            digest_value(record['admitted_space_id']) == space, 'Compact resource/space mismatch')
    expected = mass_properties(captured, width)
    for actual, wanted in zip([record['mass'], *vector(record['com'], 2, 'COM'), record['inertia']], expected):
        close(actual, wanted, 'independent unit-cell installed mass/COM/inertia')
    if installed:
        close(record['effective_inverse_mass'], 1/expected[0], 'effective inverse mass')
        close(record['effective_inverse_inertia'], 1/expected[3], 'effective inverse inertia')
    rectangles, shared = [], {}
    require(isinstance(record['shapes'], list) and 0 < len(record['shapes']) <= 16, 'Compact shape budget')
    for row in record['shapes']:
        rid = digest_value(row['resource_id'])
        rectangle = [grid_integer(v, 'installed rectangle') for v in vector(row['rectangle'], 4, 'rectangle')]
        require(rid > 0 and rectangle[2] > 0 and rectangle[3] > 0, 'Invalid actual compact shape')
        require(rid not in shared or shared[rid] == rectangle[2:], 'Shared shape changed dimensions')
        shared[rid] = rectangle[2:]; rectangles.append(rectangle)
    verify_exact_rectangles(captured, width, rectangles)
    return vector(record['pose'], 6, 'actual compact pose')


def occupied_square_overlaps_cell(atom, width, pose, point):
    """Independent vertex projection on separating axes; no candidate imports."""
    x, y, angle = pose[:3]; cs, sn = math.cos(angle), math.sin(angle)
    lx, ly = atom['local_index'] % width, atom['local_index'] // width
    square = [(x+cs*(lx+dx)-sn*(ly+dy), y+sn*(lx+dx)+cs*(ly+dy))
              for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
    cell = [(point[0]+dx, point[1]+dy) for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
    for ax, ay in ((1., 0.), (0., 1.), (cs, sn), (-sn, cs)):
        projected = [px*ax+py*ay for px, py in square]
        native = [px*ax+py*ay for px, py in cell]
        if min(max(projected), max(native))-max(min(projected), min(native)) <= 1e-9:
            return False
    return True


def native_support_witnesses(record, captured, width, pose, required):
    # Protected source contract: 4096 native obstacle IDs, ordinary full IDs
    # 4081..4096, four compact IDs 4080..4077. These own no additional matter.
    slot = integer(record['slot'], 'retiring compact slot', 0, 3)
    own_id = 4080-slot
    prepared, current = {}, {}
    for field, destination, final in (('native_support_prepared', prepared, False),
                                      ('native_support', current, True)):
        require(isinstance(record[field], list), 'Missing native support witness cohort')
        for row in record[field]:
            point = (grid_integer(row['x'], 'support x'), grid_integer(row['y'], 'support y'))
            require(point in required and point not in destination, 'Missing or duplicated exact lower-edge support')
            for key in ('valid', 'composition_current', 'resident', 'hard'):
                require(row.get(key) is True, 'Unsupported native support boundary: '+key)
            for key in ('immutable', 'full', 'other_compact', 'pending'):
                require(row.get(key) is False, 'Retirement overlaps foreign support owner/event: '+key)
            mask = integer(row['occupancy_id'], 'actual native support occupancy ID', 0, 4096)
            require(integer(row['retiring_occupancy_id'], 'retiring derived mask ID', 1, 4096) == own_id and
                    row['native_occupancy'] is bool(mask), 'Support mask identity or Boolean differs')
            require(row['material'] in (1, 43), 'Support is outside existing dry hard native materials')
            overlap = any(occupied_square_overlaps_cell(a, width, pose, point) for a in captured)
            require(mask == (0 if final or not overlap else own_id),
                    'Prepared support mask is not exact own-cell overlap, or final mask was not removed')
            destination[point] = row
        require(set(destination) == required, 'Incomplete exact lower-edge native support')
    for point in required:
        require(all(prepared[point][key] == current[point][key]
                    for key in ('material', 'state_a', 'state_b', 'temperature')),
                'Native hard support payload changed across held retirement')
    return sum(row['occupancy_id'] != 0 for row in prepared.values())


def reduce_retirement(record, capture, original_observation):
    require(record.get('phase') == 'Complete' and record.get('pending') is False,
            'Complete acknowledged compact retirement required')
    source = record['source_observation']; captured = atoms(record['captured_atoms'])
    require(captured == capture['atoms'], 'Retirement lost exact captured payload/schedule')
    for key in ('resource_id', 'space_id', 'owner_generation', 'destination_generation', 'transaction',
                'reservation_generation', 'component_digest', 'geometry_revision'):
        require(digest_value(source[key]) == digest_value(original_observation[key]), 'Wrong compact incarnation: '+key)
    require(all(a['material'] == 43 and a['state_a'] == a['state_b'] == 0 and a['temperature'] == 200 and
                a['role'] == 1 for a in captured), 'Retirement outside ambient RedBrick domain')
    width = grid_integer(record['bounds'][2], 'retirement width')
    require(width == capture['bounds'][2], 'Retirement local material coordinates changed')
    resource, space = (digest_value(source[k]) for k in ('resource_id', 'space_id'))
    before = physical(record['physical_before'], captured, width, resource, space, True)
    frozen = physical(record['physical_frozen'], captured, width, resource, space, False)
    require(record['physical_before'].get('sleeping') is True and source.get('sleeping') is True,
            'Actual resting observation absent')
    require(all(v == 0 for v in before[3:]) and all(v == 0 for v in frozen[3:]), 'Retirement discards live motion')
    for actual, wanted in zip(frozen[:3], before[:3]): close(actual, wanted, 'frozen compact pose')
    for actual, wanted in zip(before, vector(source['pose'], 6, 'retained compact pose')):
        close(actual, wanted, 'retained actual retirement pose')
    px, py = (grid_integer(v, 'projected origin') for v in vector(record['projected_origin'], 2, 'projected origin'))
    x, y, angle = before[:3]; cs, sn = math.cos(angle), math.sin(angle)
    maximum, positions = 0., {}
    for atom in captured:
        lx, ly = atom['local_index'] % width, atom['local_index'] // width
        positions[(px+lx, py+ly)] = atom
        for dx in (0, 1):
            for dy in (0, 1):
                maximum = max(maximum, math.hypot(x+cs*(lx+dx)-sn*(ly+dy)-(px+lx+dx),
                                                  y+sn*(lx+dx)+cs*(ly+dy)-(py+ly+dy)))
    close(record['maximum_projection_residual'], maximum, 'recomputed occupied-corner projection residual')
    require(record['projection_residual_limit'] == .05 and maximum <= .05 and
            abs(math.remainder(angle, 2*math.pi)) <= .005, 'Unqualified lattice projection')
    require(len(positions) == len(captured), 'Projection drops overlapping matter')
    credits = record['native_credit']; seen = set()
    require(isinstance(credits, list) and len(credits) == len(captured) ==
            record['world_credited_atoms'] == record['total_atoms'], 'Incomplete native credit prefix')
    for credit in credits:
        point = (grid_integer(credit['x'], 'native x'), grid_integer(credit['y'], 'native y'))
        require(point in positions and point not in seen and credit['native_occupancy'] is False,
                'Duplicate, misplaced or still-protected native credit')
        expected = positions[point]
        require(all(credit[k] == expected[k] for k in ('material', 'state_a', 'state_b', 'temperature',
                                                      'source_index', 'local_index', 'role', 'incarnation')),
                'Native payload/source partition mismatch'); seen.add(point)
    required_support = {(x, y+1) for x, y in positions if (x, y+1) not in positions}
    own_support_masks = native_support_witnesses(record, captured, width, before, required_support)
    coverage = Counter(); terrain_resources = set()
    for chunk in record['installed_terrain']:
        rid = digest_value(chunk['resource_id'])
        require(chunk.get('verified') is True and rid > 0 and rid not in terrain_resources and rid != resource and
                digest_value(chunk['space_id']) == space and digest_value(chunk['instance_id']) > 0,
                'Wrong actual native terrain identity/space')
        terrain_resources.add(rid)
        for shape in chunk['shapes']:
            require(digest_value(shape['shape_rid']) > 0, 'Missing actual terrain shape')
            tx, ty, tw, th = (grid_integer(v, 'terrain rectangle') for v in vector(shape['rectangle'], 4, 'terrain rectangle'))
            require(tw > 0 and th > 0, 'Invalid actual terrain rectangle')
            for point in positions:
                if tx <= point[0] < tx+tw and ty <= point[1] < ty+th: coverage[point] += 1
    require(all(coverage[p] == 1 for p in positions), 'Actual terrain fails credited-cell coverage')
    receipt = record['receipt']
    require(all(receipt.get(k) is True for k in ('body_freed', 'native_material_committed', 'terrain_acknowledged', 'slot_released')) and
            receipt.get('natural_material_retirement') is True, 'Physical retirement/capacity acknowledgement incomplete')
    for key in ('resource_id', 'space_id', 'owner_generation', 'destination_generation', 'transaction'):
        require(digest_value(receipt[key]) == digest_value(source[key]), 'Retirement receipt incarnation mismatch: '+key)
    require(digest_value(receipt['retirement_transaction']) == digest_value(record['transaction']) and
            digest_value(receipt['completed_tick']) == digest_value(record['completed_tick']) and
            receipt['slot'] == record['slot'], 'Retirement receipt transaction/frontier mismatch')
    return {'atoms': len(captured), 'resource': str(resource), 'generation': str(digest_value(source['destination_generation'])),
            'native_tick': str(digest_value(record['completed_tick'])), 'projection_residual': maximum,
            'prepared_own_mask_support_cells': own_support_masks, 'foreign_support_owner_observations': 'PASS_NONE',
            'final_native_support_masks': 'PASS_REMOVED',
            'exact_native_payload': 'PASS', 'actual_terrain_geometry': 'PASS', 'acknowledged_physical_retirement': 'PASS',
            'physical_scope': 'Resting near-grid ambient RedBrick; <=0.05 cell corner projection residual'}
