// Separately registered supplementary window. The production engine, authored
// recipe, full semantic interval and original 600-second apparatus are intact.
#define main retained_megaflora_scale_main
#include "megaflora_scale.cpp"
#undef main

int main(int argc,char**argv){
 try{
  require(argc==3,"usage: megaflora_extended_window NEW_OUTPUT SOURCE_LABEL");
  Options o;o.output=argv[1];o.source_label=argv[2];o.workers=1;o.seconds=3600;o.captures=false;
  require(safe_label(o.source_label),"invalid supplementary source label");
  require(!std::filesystem::exists(o.output),"supplementary output must be new");
  std::filesystem::create_directories(o.output);
  const auto population=cases();const auto found=std::find_if(population.begin(),population.end(),[](const Case&c){
   return c.name=="botanical-forest-8192x1024";
  });
  require(found!=population.end(),"original largest forest case is absent");
  require(found->width==8192&&found->height==1024&&found->ticks==32768&&found->cut_tick==0,
          "original largest forest scientific window changed");
  std::ofstream registration(o.output/"supplementary-contract.json");
  registration<<"{\"schema\":\"cybersand.material-closure-003.extended-window.v1\","
              <<"\"case\":\"botanical-forest-8192x1024\",\"planned_ticks\":32768,\"workers\":1,"
              <<"\"original_native_budget_seconds\":600,\"supplementary_native_budget_seconds\":3600,"
              <<"\"original_requirement_replaced\":false,\"owner_adjudication_required\":true}\n";
  registration.flush();require(bool(registration),"supplementary registration write failed");
  return run(o,*found)?0:2;
 }catch(const std::exception&e){std::cerr<<"EXTENDED_SUPPLEMENT_FAIL "<<e.what()<<'\n';return 1;}
}
