#!/bin/bash
H=/home/i/air-001; A=$H/fix/docs/audits/pixelflyers-pelican-float-attitude-001
mkdir -p $A/tools; cd $H/runs
python3 /mnt/c/cs-hydro-003/tools/air_hist.py D-base/report.json D-ho-ids/report.json D-nht/report.json D-dym4/report.json D-dym2/report.json D-dym1/report.json D-dyp1/report.json D-dyp2/report.json D-dyp4/report.json L-off/report.json L-excl/report.json L-excl-dym2/report.json L-excl-dyp2/report.json L-excl-dyp4/report.json D-v2/report.json F-base/report.json F-dym4/report.json F-dym2/report.json F-dym1/report.json F-dyp2/report.json F-dyp4/report.json > $A/histories.txt
python3 /mnt/c/cs-hydro-003/tools/air_witness.py D-base/report.json > $A/witness-python.txt
for L in W-src W-fix; do echo "## $L"; grep -a "PIXELFLYERS_HYDROSTATIC_WITNESS" $L/log.txt; done > $A/witness-gdscript.txt
( for L in A-committed A-ee90-r1 A-ee90-r2 D-base L-off L-excl D-v2 F-base; do
  f=$L/report.json; if [ -f $f ]; then python3 -c "import json,sys;r=json.load(open(sys.argv[1]));print(sys.argv[2],'checks',r['checks'],'failures',r['failures'],'native',r['native_sha256'])" $f $L; else echo "$L no report: $(grep -a 'ERROR' $L/log.txt | head -1)"; fi; done
  echo; echo "## focused suites (exact src vs candidate fix)"; echo "# src"; cat suite2-src.txt; echo "# fix"; cat suite2-fix.txt
  echo "# rejected global v1 exclusion (fix1 native)"; cat suite-fix.txt ) > $A/results.txt
for f in air.sh air_setup.sh air_mkdiag.py air_diag.sh air_batch1.sh air_batch2.sh air_batch3.sh air_lab.sh air_fix.sh air_fix2.sh air_hist.py air_sum.py air_witness.py air_suite.sh air_suite2.sh air_witness_run.sh air_export.sh; do tr -d '\r' < /mnt/c/cs-hydro-003/tools/$f > $A/tools/$f; done
sha256sum $H/builds/*/libcybersand_native.linux.x86_64.so $H/src/godot/addons/godot-rapier2d/bin/*.so > $A/natives.txt
git -C $H/src show -s --format='%H' >> $A/natives.txt
du -sh $A $H/runs; ls $A
