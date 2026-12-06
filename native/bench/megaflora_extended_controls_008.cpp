// Explicit 008 supplement: all original forest worker groups, including the
// newly recovered censored four/six-worker controls. Both original executables
// and their historical outcomes remain unchanged.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main

int main(int argc,char** argv) {
 try {
  require(argc==4,"usage: megaflora_extended_controls_008 OUTPUT SOURCE WORKERS");
  Options o;o.output=argv[1];o.source_label=argv[2];o.workers=static_cast<unsigned>(std::stoul(argv[3]));
  o.seconds=3600;o.captures=false;
  require(o.workers==1||o.workers==2||o.workers==4||o.workers==6,
          "008 extended control worker is outside its registered population");
  require(safe_label(o.source_label),"invalid extended source label");
  require(!std::filesystem::exists(o.output),"extended output must be new");
  std::filesystem::create_directories(o.output);
  const auto population=cases();
  const auto found=std::find_if(population.begin(),population.end(),[](const Case& c){return c.name=="botanical-forest-8192x1024";});
  require(found!=population.end(),"largest original forest absent");
  require(found->width==8192&&found->height==1024&&found->ticks==32768&&found->cut_tick==0,
          "largest original forest window changed");
  std::ofstream registration(o.output/"supplementary-contract.json");
  registration<<"{\"schema\":\"cybersand.megaflora-008.extended-control.v1\","
              <<"\"case\":\"botanical-forest-8192x1024\",\"ticks\":32768,\"workers\":"<<o.workers
              <<",\"original_native_budget_seconds\":600,\"supplementary_native_budget_seconds\":3600,"
              <<"\"original_requirement_changed\":false,\"owner_adjudication_required\":true,"
              <<"\"registered_workers\":[1,2,4,6]}\n";
  registration.flush();require(bool(registration),"extended registration write failed");
  return run(o,*found)?0:2;
 }catch(const std::exception& error){std::cerr<<"EXTENDED_CONTROL_008_FAIL "<<error.what()<<'\n';return 1;}
}
