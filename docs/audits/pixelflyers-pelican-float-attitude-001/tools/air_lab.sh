#!/bin/bash
# Lab worktree (separate from the exact src tree) with a diagnostic-only native switch.
set -e
H=/home/i/air-001
cd $H/src
[ -d $H/lab ] || GIT_LFS_SKIP_SMUDGE=1 git worktree add -q --detach $H/lab ee90cffef15b116de2c8416861fa249ed8b7e4b3
cd $H/lab && git checkout -q -- . 
python3 - <<'P'
def rep(p,a,b):
    s=open(p).read(); assert s.count(a)==1,(p,a[:60]); open(p,'w').write(s.replace(a,b))
E='godot/native_extension/'
rep(E+'workbench_granular_coupling.inc','const bool maritime_water=owner.hydro.enabled && owner.hydro.model_version==2;',
 'const bool maritime_water=owner.hydro.enabled && (owner.hydro.model_version==2 || diagnostic_v1_water_contact_exclusion_);')
rep(E+'cyber_native_cell_world.cpp','''        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.model_version == 2;''','''        (workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.model_version == 2 ||
         diagnostic_v1_water_contact_exclusion_);''')
s=open(E+'cyber_native_cell_world.cpp').read()
a='    ClassDB::bind_method(D_METHOD("prepare_workbench_coupling"'
i=s.index(a); s=s[:i]+'    ClassDB::bind_method(D_METHOD("diagnostic_set_v1_water_contact_exclusion","enabled"), &CyberNativeCellWorld::diagnostic_set_v1_water_contact_exclusion);\n'+s[i:]
a='void CyberNativeCellWorld::accumulate_boundary_pressure()'
i=s.index(a); s=s[:i]+'''bool CyberNativeCellWorld::diagnostic_set_v1_water_contact_exclusion(bool enabled) {
    // LAB ONLY (Pelican recovery investigation): apply the maritime-v2
    // Water-contact/overlap exclusion to v1 hydro owners too.
    diagnostic_v1_water_contact_exclusion_=enabled;
    return true;
}

'''+s[i:]
open(E+'cyber_native_cell_world.cpp','w').write(s)
rep(E+'cyber_native_cell_world.hpp','    bool diagnostic_fixture_ = false;','    bool diagnostic_fixture_ = false;\n    bool diagnostic_v1_water_contact_exclusion_ = false;')
s=open(E+'cyber_native_cell_world.hpp').read()
a='    bool diagnostic_reset(const Dictionary& options);'
i=s.index(a); s=s[:i]+'    bool diagnostic_set_v1_water_contact_exclusion(bool enabled);\n'+s[i:]
open(E+'cyber_native_cell_world.hpp','w').write(s)
P
git diff --stat
SRC=$H/lab bash /mnt/c/cs-hydro-003/tools/air.sh build lab1
[ -d godot/.godot ] || cp -a $H/src/godot/.godot godot/.godot
cp $H/src/godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so godot/addons/godot-rapier2d/bin/
cp $H/builds/lab1/libcybersand_native.linux.x86_64.so godot/addons/cybersand_native/bin/
