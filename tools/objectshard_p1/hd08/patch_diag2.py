# Disposable print-only extension of patch_diag.py (apply after it). No decision changes.
import sys
p=sys.argv[1]; s=open(p,encoding='utf-8',newline='').read()
def rep(o,n):
    global s
    assert s.count(o)==1,(o[:80],s.count(o)); s=s.replace(o,n)
# per-pass snapshot of candidate destinations and an intersection counter
rep('''        diag_i_=diag_j_=SIZE_MAX;
        for(unsigned pass=0;pass<=limit;++pass){
        diag_pass_=pass;''','''        diag_i_=diag_j_=SIZE_MAX;diag_long_=SIZE_MAX;diag_hist_.clear();
        for(unsigned pass=0;pass<=limit;++pass){
        diag_pass_=pass;diag_hits_=0;
        diag_snap_.resize(live_.size());
        for(std::size_t q=0;q<live_.size();++q)diag_snap_[q]=floor_cell(prepared_pieces_[q].target);''')
rep('''                if(!contact.intersects)continue;
                if(pass==limit){
                    if(diag_i_==SIZE_MAX){diag_i_=i;diag_j_=j;}''','''                if(!contact.intersects)continue;
                ++diag_hits_;
                if(pass==limit){
                    if(diag_i_==SIZE_MAX){diag_i_=i;diag_j_=j;}''')
rep('''        if(!changed){if(unresolved){diag(''','''        {std::size_t moved=0;for(std::size_t q=0;q<live_.size();++q)if(!(floor_cell(prepared_pieces_[q].target)==diag_snap_[q]))++moved;
         diag_hist_.push_back({diag_pass_,diag_hits_,changed?1u:0u,static_cast<unsigned>(moved),unresolved?1u:0u});}
        if(!changed){if(unresolved){diag(''')
rep('''                    if(std::abs(p.x-r.x)>1||std::abs(p.y-r.y)>1)return "long";''','''                    if(std::abs(p.x-r.x)>1||std::abs(p.y-r.y)>1){diag_long_=i;return "long";}''')
rep('''    std::size_t diag_i_=SIZE_MAX,diag_j_=SIZE_MAX;unsigned diag_pass_=0;''','''    std::size_t diag_i_=SIZE_MAX,diag_j_=SIZE_MAX,diag_long_=SIZE_MAX;unsigned diag_pass_=0,diag_hits_=0;
    std::vector<Pos> diag_snap_;
    std::vector<std::array<unsigned,5>> diag_hist_;''')
rep('''        diag_piece(diag_i_);diag_piece(diag_j_);std::fprintf(stderr,"\\n");std::fflush(stderr);''','''        diag_piece(diag_i_);diag_piece(diag_j_);
        const bool waiting_list=std::string_view(site)!="limit_unresolved" && std::string_view(site)!="pass_cap";
        std::fprintf(stderr," final_pass_hits=%u",diag_hits_);
        if(waiting_list && diag_i_<peer_events_.size() && diag_j_<peer_events_.size())
            std::fprintf(stderr," pair_marked=%d,%d",int(peer_events_[diag_i_].first!=SIZE_MAX),int(peer_events_[diag_j_].first!=SIZE_MAX));
        if(diag_long_!=SIZE_MAX){std::fprintf(stderr," long_is_pair=%d long",int(diag_long_==diag_i_||diag_long_==diag_j_));diag_piece(diag_long_);}
        std::fprintf(stderr,"\\n");
        if(std::string_view(site)!="wait_ok") for(const auto& h:diag_hist_)
            std::fprintf(stderr,"P1DIAGPASS tick=%llu pass=%u intersecting=%u changed=%u targets_moved=%u unresolved=%u\\n",
                static_cast<unsigned long long>(w_.completed_tick_index()),h[0],h[1],h[2],h[3],h[4]);
        std::fflush(stderr);''')
for inc in ('#include <array>','#include <string_view>','#include <vector>'):
    if inc not in s: s=s.replace('#include <cstdio>','#include <cstdio>\n'+inc,1)
open(p,'w',encoding='utf-8',newline='\n').write(s); print('patched2')
