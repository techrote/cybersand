# restcmp.sh : every Wave test on the water before, the water now, and the water that solves rested columns anyway and stops if one moved
W=/mnt/c/Users/_/.codex/worktrees/ww26w; R=~/ww26; mkdir -p $R/cand $R/base; rsync -a --delete $W/native/ $R/cand/native/; rsync -a --delete $W/native/ $R/base/native/
rm -rf $R/base/native; mkdir -p $R/base/native; rsync -a --delete /mnt/c/Users/_/.codex/worktrees/ww26w-main/native/ $R/base/native/
lib(){ d=$1; o=$R/obj-$2; mkdir -p $o; shift 2; cd $R/$d/native; ls src/*.cpp | grep -v object_shard | xargs -P 4 -I{} sh -c "o=$o/\$(basename {}).o; [ -f \$o ] && [ \$o -nt {} ] && [ -z \"\$(find include src \\( -name '*.hpp' -o -name '*.inc' \\) -newer \$o | head -1)\" ] || g++ -std=c++20 -O2 $* -Iinclude -I.. -pthread -c {} -o \$o" 2>&1 | grep -m5 error; }
lib base base & lib cand cand & lib cand verify -DCYBERSAND_WAVE_VERIFY_REST -DCYBERSAND_WAVE_VERIFY_DRY_SKIP & wait
one(){ t=$1; v=$2; f=; cd $R/$([ $v = base ] && echo base || echo cand)/native; [ $v = verify ] && f="-DCYBERSAND_WAVE_VERIFY_REST -DCYBERSAND_WAVE_VERIFY_DRY_SKIP"; g++ -std=c++20 -O2 $f -Iinclude -I.. -Isrc -pthread tests/$t.cpp $R/obj-$v/*.o -o $R/$t-$v 2>$R/$t-$v.err && timeout 200 $R/$t-$v > $R/$t-$v.out 2>&1; echo "$t $v exit $? $(tail -1 $R/$t-$v.out | cut -c1-90) $(grep -m1 error $R/$t-$v.err | cut -c1-140)"; }; export -f one; export R
cd $R/cand/native
for t in $(ls tests/test_wave_*.cpp | xargs -n1 basename | sed 's/.cpp//'); do for v in base cand verify; do echo $t $v; done; done | xargs -P 8 -L1 bash -c 'one $0 $1' | sort
c(){ sed -E 's/"?[a-z_]*(ns|nanoseconds|_ms|usec|seconds|elapsed|storage_bytes)"?[:= ]+[0-9.e+-]+//g' $R/$1-$2.out | cksum; }
for t in $(ls tests/test_wave_*.cpp | xargs -n1 basename | sed 's/.cpp//'); do [ "$(c $t base)" = "$(c $t cand)" ] && a=SAME || a=DIFFERENT; [ "$(c $t base)" = "$(c $t verify)" ] && b=same || b=different; echo "   $t: now vs before $a, checked vs before $b"; done
