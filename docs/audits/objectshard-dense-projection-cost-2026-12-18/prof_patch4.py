import sys
root=sys.argv[1]
h=root+"/native/include/cybersand/scratch_prof.hpp"
s=open(h).read()
s=s.replace("ReconcileCompose,Count","ReconcileCompose,CohortStatic,CohortChanged,BodyStatic,BodyMoved,Count")
s=s.replace('"reconcile_compose_call"}','"reconcile_compose_call","cohort_all_static","cohort_changed","body_static","body_moved"}')
open(h,"w").write(s)
c=root+"/native/src/object_shard_coordinator.cpp"
s=open(c).read()
a=s.index("Outcome Coordinator::rebuild_mask(bool capture_contact) {")
i=s.index("{ SCRATCH_TIMER(RebuildRaster);",a)
s=s[:i]+'''{ static double last[64][3]; static bool seen[64]; bool all_static=true;
      for (std::size_t slot=0;slot<bodies_.size()&&slot<64;++slot) { const auto& b=bodies_[slot]; if(!b.has_body) continue;
        const bool same=seen[slot]&&last[slot][0]==b.pose.x&&last[slot][1]==b.pose.y&&last[slot][2]==b.pose.rotation;
        auto& t=::scratch_prof::totals(); t.calls[same? ::scratch_prof::BodyStatic: ::scratch_prof::BodyMoved]+=1; all_static=all_static&&same;
        last[slot][0]=b.pose.x;last[slot][1]=b.pose.y;last[slot][2]=b.pose.rotation;seen[slot]=true; }
      ::scratch_prof::totals().calls[all_static? ::scratch_prof::CohortStatic: ::scratch_prof::CohortChanged]+=1; }
    '''+s[i:]
open(c,"w").write(s)
print("patched4")
