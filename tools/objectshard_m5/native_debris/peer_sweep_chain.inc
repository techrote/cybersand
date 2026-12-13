// A coupled swept impulse retains one contact fraction for the entire chain.
bool project_swept_chain(std::size_t first,std::size_t second,unsigned axis,const MaskSweepContact& contact){
 const auto n=contact.entry.numerator,d=contact.entry.denominator;if(d<=0||n<0||n>=d)return false;
 const auto af=floor_cell(live_[first].q),bf=floor_cell(live_[second].q);
 const auto at=floor_cell(prepared_pieces_[first].target),bt=floor_cell(prepared_pieces_[second].target);
 if((axis?(af.x!=bf.x||at.x!=bt.x):(af.y!=bf.y||at.y!=bt.y)))return false;
 auto adjacent=[&](Pos p){return claims_.contains(key({p.x-(axis?0:1),p.y-(axis?1:0)}))||claims_.contains(key({p.x+(axis?0:1),p.y+(axis?1:0)}));};
 if(!adjacent(af)&&!adjacent(bf))return false;
 auto coordinate=[&](std::size_t i,unsigned selected){const auto from=floor_cell(live_[i].q),to=floor_cell(prepared_pieces_[i].target);return std::int64_t(selected?from.y:from.x)*d+std::int64_t(selected?to.y-from.y:to.x-from.x)*n;};
 const auto orthogonal=coordinate(first,1-axis);
 peer_chain_.clear();for(std::size_t i=0;i<live_.size();++i)if(coordinate(i,1-axis)==orthogonal)peer_chain_.push_back(i);
 std::sort(peer_chain_.begin(),peer_chain_.end(),[&](auto a,auto b){const auto x=coordinate(a,axis),y=coordinate(b,axis);return x!=y?x<y:a<b;});
 auto a=std::find(peer_chain_.begin(),peer_chain_.end(),first),b=std::find(peer_chain_.begin(),peer_chain_.end(),second);
 if(a==peer_chain_.end()||b==peer_chain_.end())return false;
 auto lo=std::min(a,b),hi=std::max(a,b);
 if(hi-lo!=1||coordinate(*hi,axis)-coordinate(*lo,axis)!=d)return false;
 while(lo!=peer_chain_.begin()&&coordinate(*lo,axis)-coordinate(*(lo-1),axis)==d)--lo;
 while(hi+1!=peer_chain_.end()&&coordinate(*(hi+1),axis)-coordinate(*hi,axis)==d)++hi;
 if((lo!=peer_chain_.begin()&&coordinate(*lo,axis)-coordinate(*(lo-1),axis)<d)||
    (hi+1!=peer_chain_.end()&&coordinate(*(hi+1),axis)-coordinate(*hi,axis)<d))return false;
 const auto count=static_cast<std::size_t>(hi-lo+1);if(count<3)return false;
 for(std::size_t i=0;i<count;++i)peer_chain_[i]=*(lo+i);peer_chain_.resize(count);
 peer_incoming_.clear();for(auto i:peer_chain_){const auto&p=prepared_pieces_[i].proposal;peer_incoming_.push_back(axis?15*p.v.y+p.residual.velocity:p.v.x);}
 bool initial=false,terminal=false;
 const auto first_position=coordinate(peer_chain_.front(),axis),last_position=coordinate(peer_chain_.back(),axis);
 if(orthogonal%d==0&&first_position%d==0)initial=static_native_boundary(axis?Pos{int(orthogonal/d),int(first_position/d)-1}:Pos{int(first_position/d)-1,int(orthogonal/d)});
 if(orthogonal%d==0&&last_position%d==0)terminal=static_native_boundary(axis?Pos{int(orthogonal/d),int(last_position/d)+1}:Pos{int(last_position/d)+1,int(orthogonal/d)});
 peer_outgoing_.resize(count);peer_blocks_.resize(count);stats_.peer_projection_cells+=count;
 if(!project_peer_velocities(peer_incoming_,peer_outgoing_,peer_blocks_,terminal,initial))return false;
 bool changed=false;for(std::size_t i=0;i<count;++i)changed|=peer_incoming_[i]!=peer_outgoing_[i];if(!changed)return false;
 std::int64_t prefix=0,previous_displacement=0;
 for(std::size_t k=0;k<count;++k){
  auto&step=prepared_pieces_[peer_chain_[k]];auto&p=step.proposal;const auto old=p.v;
  prefix+=peer_outgoing_[k]-peer_incoming_[k];
  const auto displacement=floor_divide(prefix*(d-n)*(axis?128:1),d);
  const auto delta=displacement-previous_displacement;previous_displacement=displacement;
  if(axis){const auto q=floor_divide(peer_outgoing_[k]+7,15);p.v.y=static_cast<int>(q);p.residual.velocity=static_cast<std::int8_t>(peer_outgoing_[k]-15*q);step.contact_y+=p.v.y-old.y;const auto position=std::int64_t(step.target.y)*1920+p.residual.position+delta;const auto rounded=floor_divide(position+960,1920);step.target.y=static_cast<int>(rounded);p.residual.position=static_cast<std::int16_t>(position-rounded*1920);}
  else{p.v.x=static_cast<int>(peer_outgoing_[k]);step.contact_x+=p.v.x-old.x;step.target.x+=static_cast<int>(delta);}
  ++step.contacts;++step.peer_contacts;p.parked=false;
 }
 ++stats_.peer_sweep_impulses;return true;
}
