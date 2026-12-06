// Independent oracle enumerates active subsets and solves dense matrices with
// pivoting. It does not reuse monotone activation or tridiagonal elimination.
#include "cybersand/object_shard_native_contact.hpp"
#include <iostream>
#include <stdexcept>
#include <vector>
namespace nc=cybersand::object_shard::native_contact;
using nc::Vec;using cybersand::object_shard::MassProperties;
namespace {
std::uint64_t checks{},cases{};
void check(bool value,const char* reason){++checks;if(!value)throw std::runtime_error(reason);}
long double tolerance(long double scale){return 512*std::numeric_limits<double>::epsilon()*std::max(1.L,std::abs(scale));}
void equal(long double actual,long double expected,long double scale,const char* reason){check(std::isfinite(actual)&&std::abs(actual-expected)<=tolerance(scale),reason);}
using Matrix=std::vector<std::vector<long double>>;
std::vector<long double> oracle(const Matrix& jacobian,const std::vector<long double>& inverse,const std::vector<long double>& velocity){
    const auto count=jacobian.size(),dimensions=velocity.size();check(count>=1&&count<=5,"bounded independent oracle");
    Matrix matrix(count,std::vector<long double>(count));std::vector<long double> gap(count);
    for(std::size_t i=0;i<count;++i)for(std::size_t k=0;k<dimensions;++k){gap[i]+=jacobian[i][k]*velocity[k];for(std::size_t j=0;j<count;++j)matrix[i][j]+=jacobian[i][k]*inverse[k]*jacobian[j][k];}
    for(unsigned subset=0;subset<(1U<<count);++subset){
        std::vector<std::size_t> selected;for(std::size_t i=0;i<count;++i)if(subset&(1U<<i))selected.push_back(i);
        const auto size=selected.size();Matrix dense(size,std::vector<long double>(size+1));
        for(std::size_t i=0;i<size;++i){for(std::size_t j=0;j<size;++j)dense[i][j]=matrix[selected[i]][selected[j]];dense[i][size]=-gap[selected[i]];}
        for(std::size_t col=0;col<size;++col){
            std::size_t pivot=col;for(std::size_t row=col+1;row<size;++row)if(std::abs(dense[row][col])>std::abs(dense[pivot][col]))pivot=row;
            check(dense[pivot][col]!=0,"SPD active principal matrix");std::swap(dense[pivot],dense[col]);
            const auto divisor=dense[col][col];for(std::size_t j=col;j<=size;++j)dense[col][j]/=divisor;
            for(std::size_t row=0;row<size;++row)if(row!=col){const auto scale=dense[row][col];for(std::size_t j=col;j<=size;++j)dense[row][j]-=scale*dense[col][j];}
        }
        std::vector<long double> impulse(count);for(std::size_t i=0;i<size;++i)impulse[selected[i]]=dense[i][size];
        bool admissible=true;for(std::size_t i=0;i<count;++i){long double value=gap[i],scale=std::abs(gap[i]);for(std::size_t j=0;j<count;++j){value+=matrix[i][j]*impulse[j];scale+=std::abs(matrix[i][j]*impulse[j]);}if(impulse[i]<-tolerance(scale)||value<-tolerance(scale)||std::abs(impulse[i]*value)>tolerance(scale*scale))admissible=false;}
        if(admissible)return impulse;
    }throw std::runtime_error("no independently feasible active subset");
}
void verify(MassProperties mass,nc::Velocity body,Vec center,Vec normal,Vec axis,std::span<const Vec> native){
    const auto count=native.size(),dimensions=3+2*count;
    const double length=cybersand::object_shard::contact::magnitude(normal.x,normal.y);normal.x/=length;normal.y/=length;
    const long double nx=normal.x,ny=normal.y,dx=axis.x,dy=axis.y,cross=static_cast<long double>(center.x)*ny-static_cast<long double>(center.y)*nx;
    std::vector<long double> inverse(dimensions,1),velocity(dimensions);inverse[0]=inverse[1]=1/static_cast<long double>(mass.mass);inverse[2]=1/static_cast<long double>(mass.inertia);velocity[0]=body.x;velocity[1]=body.y;velocity[2]=body.angular;
    Matrix jacobian(count,std::vector<long double>(dimensions));jacobian[0][0]=-nx;jacobian[0][1]=-ny;jacobian[0][2]=-cross;jacobian[0][3]=nx;jacobian[0][4]=ny;
    for(std::size_t i=0;i<count;++i){velocity[3+2*i]=native[i].x;velocity[4+2*i]=native[i].y;if(i){jacobian[i][1+2*i]=-dx;jacobian[i][2+2*i]=-dy;jacobian[i][3+2*i]=dx;jacobian[i][4+2*i]=dy;}}
    const auto expected=oracle(jacobian,inverse,velocity);const auto result=nc::chain_response_axes(mass,body,{},center,normal,axis,native);
    if(!result.valid){std::cerr<<"mass="<<mass.mass<<" inertia="<<mass.inertia<<" body="<<body.x<<','<<body.y<<','<<body.angular<<" center="<<center.x<<','<<center.y<<" normal="<<normal.x<<','<<normal.y<<" axis="<<axis.x<<','<<axis.y<<" native=";for(const auto v:native)std::cerr<<v.x<<','<<v.y<<';';std::cerr<<'\n';}
    check(result.valid,"finite coupled unilateral contact admitted");check(result.native_count==count&&result.additions<=count,"fixed bounded work");++cases;
    std::vector<long double> actual(dimensions);actual[0]=result.rigid.x;actual[1]=result.rigid.y;actual[2]=result.rigid.angular;
    for(std::size_t i=0;i<count;++i){actual[3+2*i]=result.native_velocities[i].x;actual[4+2*i]=result.native_velocities[i].y;equal(result.impulses[i],expected[i],expected[i],"impulse agrees with dense active-subset oracle");check(result.impulses[i]>=0,"compressive impulses");}
    for(std::size_t k=0;k<dimensions;++k){long double wanted=velocity[k];for(std::size_t i=0;i<count;++i)wanted+=inverse[k]*jacobian[i][k]*expected[i];equal(actual[k],wanted,wanted,"independent Jacobian response");}
    for(std::size_t i=0;i<count;++i){long double gap=0,scale=0;for(std::size_t k=0;k<dimensions;++k){gap+=jacobian[i][k]*actual[k];scale+=std::abs(jacobian[i][k]*actual[k])+std::abs(jacobian[i][k]*velocity[k]);}check(gap>=-tolerance(scale),"nonpenetration");if(std::abs(gap*result.impulses[i])>tolerance(scale*std::max(1.,result.impulses[i])))std::cerr<<"constraint="<<i<<" gap="<<double(gap)<<" impulse="<<result.impulses[i]<<" scale="<<double(scale)<<" bound="<<double(tolerance(scale*std::max(1.,result.impulses[i])))<<'\n';check(std::abs(gap*result.impulses[i])<=tolerance(scale*std::max(1.,result.impulses[i])),"complementarity");}
    long double px=mass.mass*(result.rigid.x-body.x),py=mass.mass*(result.rigid.y-body.y);for(std::size_t i=0;i<count;++i){px+=result.native_velocities[i].x-native[i].x;py+=result.native_velocities[i].y-native[i].y;}equal(px,0,mass.mass*body.x,"total x momentum");equal(py,0,mass.mass*body.y,"total y momentum");
    check(result.energy_after<=result.energy_before+tolerance(result.energy_before),"dissipation");
}
void enumerate(){
    for(double mass:{1.,7.,64.})for(double arm:{0.,2.})for(double angular:{-2.,0.,2.})for(Vec axis:std::array<Vec,2>{{{1,0},{0,-1}}})for(double cosine:{.2,.6,1.})for(double speed:{-10.,1.,10.})for(std::size_t count:{1U,2U,3U,4U}){
        const double sine=std::sqrt(1-cosine*cosine);const Vec normal{cosine*axis.x-sine*axis.y,cosine*axis.y+sine*axis.x};unsigned combinations=1;for(std::size_t i=0;i<count;++i)combinations*=3;
        for(unsigned code=0;code<combinations;++code){auto digits=code;std::array<Vec,4> native{};for(std::size_t i=0;i<count;++i){const double v=(int(digits%3)-1)*10.;digits/=3;const double tangent=(double(i)-1)*.25;native[i]={v*axis.x-tangent*axis.y,v*axis.y+tangent*axis.x};}
            verify({mass,0,0,mass*13/12},{speed*normal.x,speed*normal.y,angular},{-arm*normal.y,arm*normal.x},normal,axis,std::span(native.data(),count));}
    }
}
void edges(){
    const MassProperties mass{1,0,0,1};const std::array<Vec,2> tension{{{-10,0},{10,0}}};verify(mass,{1,0,0},{},{.6,.8},{1,0},tension);
    for(Vec bad:std::array<Vec,4>{{{0,0},{-1,0},{0,1},{.6,.8}}})check(!nc::chain_response_axes(mass,{1,0,0},{},{},{1,0},bad,tension).valid,"invalid axis/alignment rejected");
    std::array<Vec,65> excessive{};check(!nc::chain_response_axes(mass,{1,0,0},{},{},{1,0},{1,0},excessive).valid,"capacity unchanged");
    std::array<Vec,64> maximum{};for(std::size_t i=0;i<maximum.size();++i)maximum[i]={64.-double(i),.125*double(i)};
    const auto response=nc::chain_response_axes({7,0,0,13},{65,0,2},{},{0,2},{.6,.8},{1,0},maximum);check(response.valid&&response.additions<=64,"bounded maximum oblique chain");check(response.energy_after<=response.energy_before+tolerance(response.energy_before),"maximum chain dissipates");
    auto invalid=mass;invalid.inertia=std::numeric_limits<double>::quiet_NaN();check(!nc::chain_response_axes(invalid,{1,0,0},{},{},{1,0},{1,0},tension).valid,"invalid inertia rejected");
}
}
int main(){try{enumerate();edges();std::cout<<"{\"case\":\"definitive004-oblique-chain-science-v1\",\"status\":\"PASS\",\"oracle\":\"exhaustive_active_subsets_dense_pivoted_jacobian\",\"cases\":"<<cases<<",\"checks\":"<<checks<<"}\n";}
catch(const std::exception& error){std::cerr<<"OBLIQUE_CHAIN_FAILURE: "<<error.what()<<" cases="<<cases<<" checks="<<checks<<'\n';return 1;}}
