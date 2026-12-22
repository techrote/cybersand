"""Real-Workbench check of the evaluator.   verify_quality.py OUT_DIR WORK [QFire QBoard QChains | ui]
Same method as verify.py: open as the launcher does, press Paint + run or Play, pause, compare every native cell with the lab."""
import sys, verify, build_quality as b
from atlas import *
import grid_quality as q
def plain():                                               # nobody pours water in this run
    g = b.grid_fire.build()
    for i in g.index: i['p'].edits = []
    return g
b.build.GRIDS['QFire'] = plain; verify.T0.update(QFire=[120, 480, 1000, 1600], QBoard=[120, 480, 1000, 1600])
TICKS = {'C1': [300, 900, 2000], 'C2': [120, 300, 700], 'C3': [70, 150, 400], 'C4': [300, 1000, 1900], 'C5': [90, 150, 400]}
def jobs(names, src):
    out = [(n, [dict(pocket=-1, name=n, ticks=verify.T0[n], shots=True)]) for n in names if n in verify.T0]
    if 'QChains' in names:
        r = [dict(pocket=k, name=i['pocket'], ticks=TICKS[i['pocket'][:2]], shots=True) for k, i in enumerate(q.chains().index)]; out += [('QChains', r[j::3]) for j in range(3)]
    return out
verify.jobs = jobs
if __name__ == '__main__':
    if sys.argv[3:] == ['ui']:
        verify.ui.__globals__['GRIDS'].update(b.build.GRIDS); sys.exit(0 if ui(*sys.argv[1:3]) else 1)
    main = verify.main(sys.argv[1], sys.argv[2], sys.argv[3:] or ['QFire', 'QBoard', 'QChains']); sys.exit(0 if main else 1)
