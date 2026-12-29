# Disposable print-only diagnostic for compatible_peer_sweeps (08 world_lane.hpp). No decision changes.
import sys
p=sys.argv[1]; s=open(p,encoding='utf-8',newline='').read()
def rep(o,n,count=1):
    global s
    assert s.count(o)==count,(o[:70],s.count(o)); s=s.replace(o,n)
# record first unresolved pair seen at pass==limit and the current pass
rep('''                if(pass==limit){
                    unresolved=true;''','''                if(pass==limit){
                    if(diag_i_==SIZE_MAX){diag_i_=i;diag_j_=j;}
                    unresolved=true;''')
rep('''        const unsigned limit=live_.size()<=64 ? 32U : 16U;
        for(unsigned pass=0;pass<=limit;++pass){''','''        const unsigned limit=live_.size()<=64 ? 32U : 16U;
        diag_i_=diag_j_=SIZE_MAX;
        for(unsigned pass=0;pass<=limit;++pass){
        diag_pass_=pass;''')
rep('''            if(reason[0]!='o'){++stats_.peer_sweep_holds;return false;}
            if(wait_count>262144/live_.size()){++stats_.peer_sweep_holds;return false;}''','''            if(reason[0]!='o'){diag("prove",reason,wait_count);++stats_.peer_sweep_holds;return false;}
            if(wait_count>262144/live_.size()){diag("wait_budget","",wait_count);++stats_.peer_sweep_holds;return false;}''')
rep('''                    if(contact_for(i,j,from,to).intersects){
                        ++stats_.peer_sweep_holds;return false;''','''                    if(contact_for(i,j,from,to).intersects){
                        diag_i_=i;diag_j_=j;diag("recheck","",wait_count);
                        ++stats_.peer_sweep_holds;return false;''')
rep('''            return true;
        }
        std::sort(peer_events_.begin(),peer_events_.end(),earlier);''','''            diag("wait_ok","",wait_count);
            return true;
        }
        std::sort(peer_events_.begin(),peer_events_.end(),earlier);''')
rep('''            if(project_swept_pair(event.first,event.second,contact,from,to))changed=true;
            else unresolved=true;''','''            if(project_swept_pair(event.first,event.second,contact,from,to))changed=true;
            else {unresolved=true;if(diag_i_==SIZE_MAX){diag_i_=event.first;diag_j_=event.second;}}''')
rep('''        if(!changed){if(unresolved)++stats_.peer_sweep_holds;return !unresolved;}''','''        if(!changed){if(unresolved){diag(pass==limit?"limit_unresolved":"projection_unresolved","",0);++stats_.peer_sweep_holds;}return !unresolved;}''')
rep('''        if(!prepare_initial_peer_contacts(false))return false;
        prepare_grounded_vertical_columns();
        }
        ++stats_.peer_sweep_holds;return false;''','''        if(!prepare_initial_peer_contacts(false)){diag("reprepare","",0);return false;}
        prepare_grounded_vertical_columns();
        }
        diag("pass_cap","",0);
        ++stats_.peer_sweep_holds;return false;''')
# helper members, inserted before compatible_peer_sweeps
rep('''    bool compatible_peer_sweeps() {''','''    std::size_t diag_i_=SIZE_MAX,diag_j_=SIZE_MAX;unsigned diag_pass_=0;
    void diag_piece(std::size_t k) {
        if(k>=live_.size()){std::fprintf(stderr," none");return;}
        const auto a=floor_cell(live_[k].q),t=floor_cell(prepared_pieces_[k].target);
        const bool in=inside(t);
        const auto f=in?claims_.find(key(t)):claims_.end();
        const int claim=(f==claims_.end())?-1:(f->second.index==k?-2:static_cast<int>(f->second.index));
        std::fprintf(stderr," [serial=%llu chip=%d cell=%d,%d target=%d,%d v=%d,%d target_inside=%d target_masked=%d target_solid=%d target_material=%d target_claim=%d source_masked=%d]",
            static_cast<unsigned long long>(live_[k].id),int(live_[k].inertial_chip),a.x,a.y,t.x,t.y,live_[k].v.x,live_[k].v.y,
            int(in),in?int(masked(t)):-1,in?int(static_native_boundary(t)):-1,
            in?int(w_.stored_material(t.x,t.y)):-1,claim,int(masked(a)));
    }
    void diag(const char* site,const char* reason,std::size_t waits) {
        std::fprintf(stderr,"P1DIAG tick=%llu site=%s reason=%s pass=%u live=%zu waits=%zu pair",
            static_cast<unsigned long long>(w_.completed_tick_index()),site,reason,diag_pass_,live_.size(),waits);
        diag_piece(diag_i_);diag_piece(diag_j_);std::fprintf(stderr,"\\n");std::fflush(stderr);
    }
    bool compatible_peer_sweeps() {''')
if '#include <cstdio>' not in s: s=s.replace('#pragma once','#pragma once\n#include <cstdio>',1)
open(p,'w',encoding='utf-8',newline='\n').write(s); print('patched')
