"""Read the room survey and the shipped maps. No simulation or map generation.

Area is a union in canvas cells. Built footprint includes the solid shell
up to 8 cells from a surveyed space. A cell counts once if it has construction
on Play, Rear or Effects. Rock, dirt, fluid, sky and the FAR layer do not count.
"""
import json
from pathlib import Path
import zlib

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / 'godot/data'
CLASSIC = Path(__file__).with_name('classic-survey.json')
# Only construction stock. No terrain or wet fill, even under labs.
STOCK = {7, 31, 38, 43, 44, 46, 49, 50, 51, 52, 53, 54, 57, 58, 59, 62, 63,
         64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 76, 77, 78, 79, 80, 81,
         83, 84, 90, 98, 104, 111, 112, 113, 114, 117, 119, 120, 231, 262,
         267, 269, 270, 271, 272, 273, 274, 276, 302, 303, 304, 305, 306,
         307, 308, 309, 310, 311, 312, 313, 314}


def survey(key, rooms):
    root = DATA/'exemplar_maps'
    spec = json.loads((root/f'{key}.json').read_text('utf8'))
    w, h = spec['extent']
    n = w*h
    play = zlib.decompress((root/f'{key}.play').read_bytes())
    assert len(play) == 3*n
    stock = bytearray((lo | hi << 8) in STOCK for lo, hi in zip(play[::3], play[1::3]))
    for plane in ('scripted', 'effects'):
        layer = bytearray(n)
        for x, y, width, height, paint in spec['planes'][plane]:
            line = bytes([(paint & 65535) in STOCK])*width
            for i in range(y*w+x, (y+height)*w+x, w):
                layer[i:i+width] = line
        stock = bytearray(a | b for a, b in zip(stock, layer))
    area, near = bytearray(n), bytearray(n)
    for role, x, y, width, height in rooms:
        assert role and width > 0 and height > 0 and 0 <= x <= w-width and 0 <= y <= h-height
        for mask, pad in ((area, 0), (near, 8)):
            lo, end = max(0, x-pad), min(w, x+width+pad)
            for j in range(max(0, y-pad), min(h, y+height+pad)):
                mask[j*w+lo:j*w+end] = bytes([1])*(end-lo)
    return len(rooms), len({r[0] for r in rooms}), sum(area), sum(a & b for a, b in zip(near, stock))


if __name__ == '__main__':
    print('Map,Spaces,Labels,Survey union,Built footprint,Spaces ratio,Footprint ratio')
    for name, control in json.loads(CLASSIC.read_text('utf8')).items():
        for suffix in ('', '-l', '-xl'):
            key = name+suffix
            rooms = json.loads((DATA/f'places/{key}.json').read_text('utf8')) if suffix else control
            row = survey(key, rooms)
            if not suffix:
                base = row
            print(key, *row, round(row[0]/base[0], 2), round(row[3]/base[3], 2), sep=',')
