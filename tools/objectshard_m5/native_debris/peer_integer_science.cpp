#include "peer_contact.hpp"
#include <array>
#include <vector>
#include <cstdio>
#include <limits>
using namespace m5_debris::world_v2;
enum AuditFailure : unsigned { WrongOrder=1,WrongBoundaryVelocity=2,WrongMomentum=4,
 WrongBoundaryReaction=8,TensileContact=16,IncreasedEnergy=32 };
struct Audit {unsigned failures{};std::int64_t energy{};};
// Reconstruct every impulse from returned velocities independently of pooling.
// For left-to-right cells, delta p[0..i] = lambda_left - lambda_i.
Audit audit(std::span<const std::int64_t> input,std::span<const std::int64_t> output,
        bool left,bool right) {
 Audit result;std::int64_t total=0,maximum_prefix=0,before_energy=0;
 for(std::size_t i=0;i<input.size();++i){
  if(i&&output[i]<output[i-1])result.failures|=WrongOrder;
  total+=output[i]-input[i];maximum_prefix=std::max(maximum_prefix,total);
  before_energy+=input[i]*input[i];result.energy+=output[i]*output[i];
 }
 if((left&&output.front()<0)||(right&&output.back()>0))result.failures|=WrongBoundaryVelocity;
 if(!left&&!right&&total)result.failures|=WrongMomentum;
 // With both walls, choosing this left reaction proves compressive feasibility.
 const auto left_reaction=left?(right?maximum_prefix:total):0;
 const auto right_reaction=left_reaction-total;
 if(left_reaction<0||right_reaction<0||(!left&&left_reaction)||(!right&&right_reaction))
  result.failures|=WrongBoundaryReaction;
 std::int64_t prefix=0;
 for(std::size_t i=0;i+1<input.size();++i){
  prefix+=output[i]-input[i];if(left_reaction-prefix<0)result.failures|=TensileContact;
 }
 if(result.energy>before_energy)result.failures|=IncreasedEnergy;
 return result;
}
struct Candidate{std::array<std::int64_t,6> v;std::int64_t sum,energy;};
int main(){std::uint64_t cases=0,checks=0,adverse=0;
 // All faulty outputs have the same energy as their already lawful inputs:
 // an energy-only output predicate would incorrectly accept every one.
 const auto reject_equal_energy=[&](std::span<const std::int64_t> input,
        std::span<const std::int64_t> bad,bool left,bool right,unsigned why){
  const auto good=audit(input,input,left,right),wrong=audit(input,bad,left,right);
  checks+=3;++adverse;
  return !good.failures&&wrong.energy==good.energy&&(wrong.failures&why);
 };
 const std::array<std::int64_t,2> oi{-1,1},ob{1,-1},mi{1,1},mb{-1,-1};
 const std::array<std::int64_t,3> pi{-3,0,0},pb{-2,-2,1};
 const std::array<std::int64_t,3> li{0,3,4},lb{0,0,5},ri{-4,-3,0},rb{-5,0,0};
 const std::array<std::int64_t,1> lvi{1},lvb{-1},rvi{-1},rvb{1};
 if(!reject_equal_energy(oi,ob,false,false,WrongOrder)||
    !reject_equal_energy(mi,mb,false,false,WrongMomentum)||
    !reject_equal_energy(pi,pb,false,false,TensileContact)||
    !reject_equal_energy(li,lb,true,false,WrongBoundaryReaction)||
    !reject_equal_energy(ri,rb,false,true,WrongBoundaryReaction)||
    !reject_equal_energy(lvi,lvb,true,false,WrongBoundaryVelocity)||
    !reject_equal_energy(rvi,rvb,false,true,WrongBoundaryVelocity)){
  std::puts("FAIL independent equal-energy adverse output audit");return 1;
 }
for(unsigned n=1;n<=6;++n){
 std::vector<Candidate> possibilities;std::array<std::int64_t,6> v{};
 auto enumerate=[&](auto&& self,unsigned at,std::int64_t floor)->void{if(at==n){Candidate c{v,0,0};for(unsigned i=0;i<n;++i){c.sum+=v[i];c.energy+=v[i]*v[i];}possibilities.push_back(c);return;}for(auto q=floor;q<=2;++q){v[at]=q;self(self,at+1,q);}};enumerate(enumerate,0,-2);
 unsigned combinations=1;for(unsigned i=0;i<n;++i)combinations*=5;
 for(unsigned code=0;code<combinations;++code){unsigned digits=code;std::array<std::int64_t,6> input{},output{};std::array<PeerVelocityBlock,6> scratch{};std::int64_t sum=0;
  for(unsigned i=0;i<n;++i){input[i]=int(digits%5)-2;digits/=5;sum+=input[i];}
  for(unsigned walls=0;walls<4;++walls){const bool left=walls&1,right=walls&2;auto best=std::numeric_limits<std::int64_t>::max();
   for(const auto& c:possibilities){if((left&&c.v[0]<0)||(right&&c.v[n-1]>0)||(!left&&!right&&c.sum!=sum))continue;
    auto impulse=c.sum-sum;std::int64_t prefix=0;bool valid=left&&!right?(impulse>=0):true;
    for(unsigned i=0;i<n&&valid;++i){prefix+=c.v[i]-input[i];if(!left&&prefix>0)valid=false;if(left&&!right&&prefix>impulse)valid=false;}
    if(!left&&right&&impulse>0)valid=false;
    if(valid)best=std::min(best,c.energy);
   }
   const auto accepted=project_peer_velocities(std::span(input.data(),n),std::span(output.data(),n),std::span(scratch.data(),n),right,left);
   const auto actual=audit(std::span(input.data(),n),std::span(output.data(),n),left,right);
   checks+=8;++cases;
   if(!accepted||actual.failures||actual.energy!=best){std::printf("FAIL n%u code%u walls%u accepted%d audit%u energy%lld best%lld\n",n,code,walls,accepted,actual.failures,(long long)actual.energy,(long long)best);return 1;}
  }
 }
}
std::printf("Independent integer-contact output oracle: %llu cases, %llu checks, %llu equal-energy adverse outputs, PASS\n",(unsigned long long)cases,(unsigned long long)checks,(unsigned long long)adverse);
}
