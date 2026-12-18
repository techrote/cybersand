# Scratch-only timers for a copy of c641a3b06 (never committed).
import re,sys
root=sys.argv[1]
hdr=root+"/native/include/cybersand/scratch_prof.hpp"
open(hdr,"w").write(r'''#pragma once
#include <atomic>
#include <chrono>
#include <cstdio>
namespace scratch_prof {
enum Slot {LaneMotion,PeerSweeps,PeerPass,PrepareInitialPeer,GroundedColumns,CoordApplyPoses,CoordRebuild,CoordReconcile,CoordPlanContact,CoordInspectContact,CoordAcceptMotion,Count};
inline const char* names[]={"lane_motion_prepare","lane_compatible_peer_sweeps","lane_peer_projection_pass","lane_prepare_initial_peer_contacts","lane_grounded_columns","coord_apply_poses","coord_rebuild_mask","coord_reconcile_overlap","coord_plan_protected_contact","coord_inspect_protected_contact","coord_accept_motion"};
struct Totals { std::atomic<unsigned long long> ns[Count]{}, calls[Count]{};
  ~Totals(){ std::fprintf(stderr,"SCRATCH_PROF {"); for(int i=0;i<Count;++i) std::fprintf(stderr,"%s\"%s\":[%llu,%llu]",i?",":"",names[i],(unsigned long long)ns[i].load(),(unsigned long long)calls[i].load()); std::fprintf(stderr,"}\n"); std::fflush(stderr);} };
inline Totals& totals(){ static Totals t; return t; }
struct Timer { Slot s; std::chrono::steady_clock::time_point t0{std::chrono::steady_clock::now()};
  explicit Timer(Slot slot):s(slot){}
  ~Timer(){ totals().ns[s]+= (unsigned long long)std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-t0).count(); totals().calls[s]+=1; } };
}
#define SCRATCH_TIMER(slot) ::scratch_prof::Timer scratch_timer_##slot(::scratch_prof::slot)
''')
lane=root+"/tools/objectshard_m5/native_debris/world_lane.hpp"
s=open(lane).read()
s=s.replace('#pragma once','#pragma once\n#include "cybersand/scratch_prof.hpp"',1)
def ins(sig,slot):
    global s
    i=s.index(sig); j=s.index('{',i)+1
    s=s[:j]+' SCRATCH_TIMER(%s);'%slot+s[j:]
ins('    bool compatible_peer_sweeps() {','PeerSweeps')
ins('    bool prepare_initial_peer_contacts(bool apply_initial_impulses=true) {','PrepareInitialPeer')
ins('    void prepare_grounded_vertical_columns() {','GroundedColumns')
s=s.replace('        bool changed=false,unresolved=false;++stats_.peer_projection_passes;','        SCRATCH_TIMER(PeerPass);bool changed=false,unresolved=false;++stats_.peer_projection_passes;',1)
open(lane,"w").write(s)
c=root+"/native/src/object_shard_coordinator.cpp"
s=open(c).read()
s=s.replace('#include "cybersand/object_shard_coordinator.hpp"','#include "cybersand/object_shard_coordinator.hpp"\n#include "cybersand/scratch_prof.hpp"',1)
for sig,slot in (("Outcome Coordinator::apply_poses(std::span<const PoseSample> poses) {","CoordApplyPoses"),
                 ("Outcome Coordinator::reconcile_overlap(bool capture_contact) {","CoordReconcile"),
                 ("Result Coordinator::accept_motion(std::span<const PoseSample> poses) {","CoordAcceptMotion")):
    i=s.index(sig); j=s.index('{',i)+1; s=s[:j]+' SCRATCH_TIMER(%s);'%slot+s[j:]
m=re.search(r"Outcome Coordinator::rebuild_mask\([^)]*\)[^{]*\{",s); j=m.end(); s=s[:j]+' SCRATCH_TIMER(CoordRebuild);'+s[j:]
m=re.search(r"Outcome Coordinator::plan_protected_contact\([^{]*\{",s); j=m.end(); s=s[:j]+' SCRATCH_TIMER(CoordPlanContact);'+s[j:]
m=re.search(r"Outcome Coordinator::inspect_protected_contact\([^{]*\{",s); j=m.end(); s=s[:j]+' SCRATCH_TIMER(CoordInspectContact);'+s[j:]
open(c,"w").write(s)
print("patched")
