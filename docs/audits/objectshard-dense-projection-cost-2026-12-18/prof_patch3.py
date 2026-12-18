import sys
root=sys.argv[1]
h=root+"/native/include/cybersand/scratch_prof.hpp"
s=open(h).read()
s=s.replace("ReconcileMaskScan,Count","ReconcileMaskScan,ReconcileOccupancyList,ReconcileCompose,Count")
s=s.replace('"reconcile_mask_scan"}','"reconcile_mask_scan","reconcile_occupancy_list","reconcile_compose_call"}')
open(h,"w").write(s)
c=root+"/native/src/object_shard_coordinator.cpp"
s=open(c).read()
a=s.index("SCRATCH_TIMER(ReconcileMaskScan)")
i=s.index("        shard_occupancy_.clear();",a)
k=s.index("        composed = world_->compose_transient_obstacles(effective_immutable_occupancy(),",i)
e=s.index(";",k)+1
s=s[:k]+"        {SCRATCH_TIMER(ReconcileCompose);\n"+s[k:e]+"\n        }"+s[e:]
open(c,"w").write(s)
print("patched3")
