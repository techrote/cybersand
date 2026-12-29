# Disposable shadow replay (apply after patch_diag.py and patch_diag2.py). The live decision is
# unchanged: the shadow runs on a captured copy of the entry state and the real outcome is restored.
import sys
p=sys.argv[1]; s=open(p,encoding='utf-8',newline='').read()
def rep(o,n):
    global s
    assert s.count(o)==1,(o[:80],s.count(o)); s=s.replace(o,n)
rep('''        const unsigned limit=live_.size()<=64 ? 32U : 16U;''',
    '''        const unsigned limit=limit_override?limit_override:(live_.size()<=64 ? 32U : 16U);''')
# unresolved pair IDs per pass (pairs found intersecting at discovery)
rep('''                if(!contact.intersects)continue;
                ++diag_hits_;''','''                if(!contact.intersects)continue;
                ++diag_hits_;
                if(diag_pairs_.size()<256)diag_pairs_.push_back({live_[first].id,live_[second].id});''')
rep('''        diag_pass_=pass;diag_hits_=0;''','''        diag_pass_=pass;diag_hits_=0;diag_pairs_.clear();''')
rep('''         diag_hist_.push_back({diag_pass_,diag_hits_,changed?1u:0u,static_cast<unsigned>(moved),unresolved?1u:0u});}''',
'''         diag_hist_.push_back({diag_pass_,diag_hits_,changed?1u:0u,static_cast<unsigned>(moved),unresolved?1u:0u});
         if(diag_shadow_L_)diag_shadow_line(changed,moved,unresolved);}''')
rep('''            diag("wait_ok","",wait_count);''','''            diag("wait_ok","",wait_count);diag_waited_=true;''')
rep('''        std::fprintf(stderr,"P1DIAG tick=%llu site=%s''','''        std::fprintf(stderr,"P1DIAG shadow=%u tick=%llu site=%s''')
rep('''            static_cast<unsigned long long>(w_.completed_tick_index()),site,reason,diag_pass_,live_.size(),waits);''',
    '''            diag_shadow_L_,static_cast<unsigned long long>(w_.completed_tick_index()),site,reason,diag_pass_,live_.size(),waits);''')
rep('''        if(std::string_view(site)!="wait_ok") for(const auto& h:diag_hist_)''','''        if(diag_shadow_L_){std::fprintf(stderr,"P1SHADOWFINAL L=%u pass=%u hits=%u hash=%016llx pairs=",diag_shadow_L_,diag_pass_,diag_hits_,
            static_cast<unsigned long long>(diag_state_hash()));diag_print_pairs();std::fprintf(stderr,"\\n");}
        if(std::string_view(site)!="wait_ok" && !diag_shadow_L_) for(const auto& h:diag_hist_)''')
rep('''    bool compatible_peer_sweeps() {''','''    unsigned diag_shadow_L_=0;bool diag_waited_=false;
    std::vector<std::array<std::uint64_t,2>> diag_pairs_;
    struct DiagSnap {
        std::vector<Piece> live;std::unordered_map<std::uint64_t,ClaimEntry> claims;
        std::vector<PreparedPiece> prepared;std::vector<SweptPeerEvent> events;
        std::vector<std::size_t> order,chain;std::vector<std::int64_t> incoming,outgoing;
        std::vector<PeerVelocityBlock> blocks;std::vector<std::uint32_t> bucket;std::vector<std::size_t> scratch;Stats stats;
    };
    DiagSnap diag_capture()const{return {live_,claims_,prepared_pieces_,peer_events_,preparation_order_,peer_chain_,
        peer_incoming_,peer_outgoing_,peer_blocks_,settle_bucket_,settle_scratch_,stats_};}
    void diag_restore(const DiagSnap& d){live_=d.live;claims_=d.claims;prepared_pieces_=d.prepared;peer_events_=d.events;
        preparation_order_=d.order;peer_chain_=d.chain;peer_incoming_=d.incoming;peer_outgoing_=d.outgoing;
        peer_blocks_=d.blocks;settle_bucket_=d.bucket;settle_scratch_=d.scratch;stats_=d.stats;}
    static void diag_mix(std::uint64_t& h,std::int64_t v){h^=static_cast<std::uint64_t>(v);h*=1099511628211ULL;}
    std::uint64_t diag_state_hash()const{
        std::uint64_t h=1469598103934665603ULL;
        for(std::size_t i=0;i<prepared_pieces_.size();++i){const auto& p=prepared_pieces_[i];
            for(std::int64_t v:{std::int64_t(live_[i].id),std::int64_t(p.proposal.q.x),std::int64_t(p.proposal.q.y),std::int64_t(p.proposal.v.x),
                std::int64_t(p.proposal.v.y),std::int64_t(p.proposal.residual.velocity),std::int64_t(p.proposal.residual.position),
                std::int64_t(p.target.x),std::int64_t(p.target.y),std::int64_t(p.previous_y),std::int64_t(p.accelerated),std::int64_t(p.contact_x),
                std::int64_t(p.contact_y),std::int64_t(p.floor_impact),std::int64_t(p.contacts),std::int64_t(p.peer_contacts),
                std::int64_t(p.order),std::int64_t(p.waiting_on==SIZE_MAX?-1:std::int64_t(p.waiting_on)),std::int64_t(p.committed),
                std::int64_t(p.adjacent_prediction),std::int64_t(p.proposal.parked)})diag_mix(h,v);}
        for(auto v:preparation_order_)diag_mix(h,std::int64_t(v));for(auto v:peer_chain_)diag_mix(h,std::int64_t(v));
        for(auto v:peer_incoming_)diag_mix(h,v);for(auto v:peer_outgoing_)diag_mix(h,v);
        return h;}
    void diag_print_pairs(){std::fprintf(stderr,"[");for(const auto& q:diag_pairs_)std::fprintf(stderr,"%llu-%llu,",
        static_cast<unsigned long long>(q[0]),static_cast<unsigned long long>(q[1]));std::fprintf(stderr,"]");}
    void diag_shadow_line(bool changed,std::size_t moved,bool unresolved){
        std::fprintf(stderr,"P1SHADOW L=%u tick=%llu pass=%u hits=%u changed=%d moved=%zu unresolved=%d hash=%016llx pairs=",
            diag_shadow_L_,static_cast<unsigned long long>(w_.completed_tick_index()),diag_pass_,diag_hits_,int(changed),moved,int(unresolved),
            static_cast<unsigned long long>(diag_state_hash()));
        if(diag_hits_<=64)diag_print_pairs();else std::fprintf(stderr,"(%u)",diag_hits_);std::fprintf(stderr,"\\n");}
    void diag_dump_inputs(){
        std::uint64_t h=diag_state_hash();
        std::fprintf(stderr,"P1INPUT tick=%llu live=%zu claims=%zu entry_hash=%016llx\\n",static_cast<unsigned long long>(w_.completed_tick_index()),
            live_.size(),claims_.size(),static_cast<unsigned long long>(h));
        for(std::size_t i=0;i<live_.size();++i){const auto& L=live_[i];const auto& p=prepared_pieces_[i];
            std::fprintf(stderr,"P1IN %llu %d %d %d %d %d %d %d %d %d %d\\n",static_cast<unsigned long long>(L.id),L.q.x,L.q.y,L.v.x,L.v.y,
                int(L.residual.velocity),int(L.residual.position),p.target.x,p.target.y,int(L.inertial_chip),int(L.parked));}
        std::fflush(stderr);}
    bool compatible_peer_sweeps() {
        if(diag_shadow_L_)return compatible_peer_sweeps_impl(diag_shadow_L_);
        const auto entry=diag_capture();diag_waited_=false;
        const bool real=compatible_peer_sweeps_impl(0);
        if(!real||diag_waited_){
            const bool waited=diag_waited_;
            const auto after=diag_capture();
            diag_restore(entry);diag_dump_inputs();
            for(unsigned L:{16u,32u,64u}){
                diag_restore(entry);diag_shadow_L_=L;diag_waited_=false;
                const bool r=compatible_peer_sweeps_impl(L);
                std::fprintf(stderr,"P1SHADOWEND L=%u result=%d waited=%d\\n",L,int(r),int(diag_waited_));std::fflush(stderr);
                diag_shadow_L_=0;
            }
            diag_restore(after);diag_waited_=waited;
        }
        return real;
    }
    bool compatible_peer_sweeps_impl(unsigned limit_override) {''')
if '#include <unordered_map>' not in s: s=s.replace('#include <cstdio>','#include <cstdio>\n#include <unordered_map>',1)
open(p,'w',encoding='utf-8',newline='\n').write(s); print('patched3')
