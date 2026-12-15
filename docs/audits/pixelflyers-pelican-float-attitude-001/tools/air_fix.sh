#!/bin/bash
# Candidate fix worktree on my own branch, based on exact ee90cffe.
set -e
H=/home/i/air-001; B=ee90cffef15b116de2c8416861fa249ed8b7e4b3
cd $H/src
[ -d $H/fix ] || GIT_LFS_SKIP_SMUDGE=1 git worktree add -q -b claude/pelican-water-contact-001 $H/fix $B
cd $H/fix
python3 - <<'P'
def rep(p,a,b,n=1):
    s=open(p).read(); assert s.count(a)==n,(p,a[:60],s.count(a)); open(p,'w').write(s.replace(a,b))
E='godot/native_extension/'
rep(E+'workbench_granular_coupling.inc','''    const bool maritime_water=owner.hydro.enabled && owner.hydro.model_version==2;
''','''    const bool maritime_water=owner.hydro.enabled && owner.hydro.model_version==2;
    // Every hydro owner (v1 and v2) receives its Water support from the
    // displaced-volume model. Water contact/arrival impulses in the legacy
    // contact sum would support the same Water a second time, so they are
    // excluded for all hydro owners, not only maritime-v2.
    const bool hydro_water=owner.hydro.enabled;
''')
rep(E+'workbench_granular_coupling.inc','''        const auto wx=maritime_water ? world_->transient_water_contact_impulse_x(proxy) : 0;
        const auto wy=maritime_water ? world_->transient_water_contact_impulse_y(proxy) : 0;''','''        const auto wx=hydro_water ? world_->transient_water_contact_impulse_x(proxy) : 0;
        const auto wy=hydro_water ? world_->transient_water_contact_impulse_y(proxy) : 0;''',2)
rep(E+'cyber_native_cell_world.cpp','''    const bool maritime_water = workbench_ && material == cybersand::Material::Water &&
        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.enabled &&
        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.model_version == 2;''','''    // Hydro owners (v1 and v2) take Water support from displaced volume; the
    // legacy per-cell Water reaction is excluded so it is not counted twice.
    const bool maritime_water = workbench_ && material == cybersand::Material::Water &&
        workbench_->sample.owners[workbench_->sample.owner_of[body_id]].hydro.enabled;''')
P
git diff --stat
SRC=$H/fix bash /mnt/c/cs-hydro-003/tools/air.sh build fix1
[ -d godot/.godot ] || cp -a $H/src/godot/.godot godot/.godot
cp $H/src/godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so godot/addons/godot-rapier2d/bin/
cp $H/builds/fix1/libcybersand_native.linux.x86_64.so godot/addons/cybersand_native/bin/
