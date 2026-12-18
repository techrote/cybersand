import re,sys
root=sys.argv[1]
h=root+"/native/include/cybersand/scratch_prof.hpp"
s=open(h).read()
s=s.replace("CoordAcceptMotion,Count","CoordAcceptMotion,RebuildRaster,RebuildSortTail,ReconcileIngress,ReconcileContacts,ReconcileMaskScan,Count")
s=s.replace('"coord_accept_motion"}','"coord_accept_motion","rebuild_raster","rebuild_after_raster","reconcile_ingress","reconcile_contacts","reconcile_mask_scan"}')
open(h,"w").write(s)
c=root+"/native/src/object_shard_coordinator.cpp"
s=open(c).read()
def wrap_stmt(start_text,slot,within):
    """Wrap the statement beginning at start_text (first occurrence after `within`) in a timed block."""
    global s
    base=s.index(within); i=s.index(start_text,base)
    # find matching brace of the statement's first '{'
    j=s.index('{',i);depth=0;k=j
    while True:
        if s[k]=='{':depth+=1
        elif s[k]=='}':
            depth-=1
            if depth==0:break
        k+=1
    s=s[:i]+'{ SCRATCH_TIMER(%s);\n'%slot+s[i:k+1]+'\n}'+s[k+1:]
wrap_stmt("    for (std::size_t slot=0;slot<bodies_.size();++slot) {","RebuildRaster","Outcome Coordinator::rebuild_mask(bool capture_contact) {")
wrap_stmt("    for (const auto& b:bodies_) {","ReconcileIngress","Outcome Coordinator::reconcile_overlap(bool capture_contact) {")
wrap_stmt("    if(!protected_motion_claims_.empty()) {","ReconcileContacts","Outcome Coordinator::reconcile_overlap(bool capture_contact) {")
wrap_stmt("    for (std::size_t entry=0;entry<mask_entries;++entry) {","ReconcileMaskScan","Outcome Coordinator::reconcile_overlap(bool capture_contact) {")
# after-raster tail of rebuild: time from after the raster block to function end via a scoped timer placed right after it
i=s.index("{ SCRATCH_TIMER(RebuildRaster);")
k=s.index("\n}",i)+2
s=s[:k]+"\n    SCRATCH_TIMER(RebuildSortTail);"+s[k:]
open(c,"w").write(s)
print("patched2")
