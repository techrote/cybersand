// The places that ship, in the notation a recipe uses. Nothing here has a privilege: a recipe can change, extend or replace any
// of it, and `describe_catalogue` prints it back. The first eight kinds keep the order of `Family`.
namespace {
const std::vector<std::pair<const char*, Paint>>& paint_names() {
    using namespace ink;
    static const std::vector<std::pair<const char*, Paint>> n{{"brick", BRICK}, {"engineering-brick", BLUE}, {"red-brick", RED}, {"brick-soot", KILN}, {"brick-limewash", LIME}, {"brick-glazed", GLAZE}, {"plaster", PLASTER}, {"tile", TILE}, {"slate", SLATE},
        {"cobble", COBBLE}, {"granite-dressed", DRESS}, {"granite-dark", DEEP}, {"concrete", CONC}, {"concrete-soot", SOOT}, {"concrete-worn", PALE}, {"concrete-boards", BOARD}, {"oak", OAK}, {"oak-tarred", TAR}, {"oak-silver", SILVER}, {"oak-painted", FLAKE},
        {"iron", IRON}, {"lead", LEAD}, {"bronze", BRONZE}, {"copper", COPPER}, {"verdigris", VERDI}, {"steel-plate", PLATE}, {"steel-matte", MATTE}, {"steel-scored", SCORED}, {"steel-pale", EDGE}, {"painted-steel", PAINT}, {"paint-oxide", OXIDE}, {"paint-bone", BONE}, {"paint-banded", BAND},
        {"paint-midnight", NAVY}, {"paint-signal", SIGNAL}, {"corrugated", CORR}, {"rusted-steel", RUST}, {"grating", GRATE}, {"pipe", PIPE}, {"copper-pipe", CUPIPE}, {"rubber", RUBBER}, {"cable", CABLE}, {"zinc", ZINC}, {"bare-steel", BARE}, {"brass", BRASS}, {"hazard", HAZARD}, {"lamp", LAMP}, {"lamp-white", WHITE}};
    return n;
}
constexpr std::string_view kShippedParts = R"json({
"services":{"power":{"body":"cable","thick":1,"slung":true},"steam":{"body":"zinc","thick":3},"water":{"body":"copper-pipe","thick":3},"air":{"body":"bare-steel","thick":3}},
"styles":{
 "salvage":{"base":"concrete","wall":"corrugated","trim":"rusted-steel","frame":"rusted-steel","roof":"corrugated","dado":"oak-tarred","accent":"paint-signal"},
 "yard-steel":{"base":"civic","wall":"painted-steel","frame":"paint-oxide","trim":"rusted-steel","roof":"lead"},
 "dressed-brick":{"base":"masonry","wall":"brick","plinth":"granite-dressed","trim":"granite-dressed","cap":"granite-dressed","roof":"slate","ridge":"lead","metal":"copper","accent":"brass"},
 "verdigris":{"base":"civic","wall":"brick-limewash","plinth":"granite-dressed","trim":"verdigris","cap":"verdigris","dado":"tile","frame":"bronze","roof":"verdigris","ridge":"brass","metal":"bronze","accent":"brass"},
 "painted-panel":{"base":"concrete","wall":"concrete-worn","trim":"concrete-soot","panel":"paint-bone","frame":"paint-oxide","roof":"zinc"}},
"modules":{
 "lodging":{"what":"Rooms on a deck, some two or three high, and what collects around them","on":["deck","ground","roof"],"width":[60,220],"parts":[
  {"id":"room","module":"pod","on":"deck","take":"pack","dense":0.8,"gap":[2,14]},{"id":"room-on-ground","module":"pod","on":"ground","take":"pack","dense":0.8,"gap":[2,14]},{"id":"room-on-roof","module":"pod","on":"roof","take":"pack","dense":0.8,"gap":[2,14]},
  {"id":"second","module":"pod","on":"roof","of":["room","room-on-ground"],"take":"each","chance":0.5,"width":[34,66]},{"id":"third","module":"pod","on":"roof","of":"second","take":"each","chance":0.35,"width":[30,52]},
  {"id":"things","module":"plant","on":"deck","take":"pack","dense":0.5,"gap":[4,30]}]},
 "works-stack":{"what":"An old hold with a later frame standing on its piers","on":["ground","deck"],"width":[180,460],"parts":[
  {"id":"base","module":"hold","on":"ground","take":"fill"},{"id":"base-up","module":"hold","on":"deck","take":"fill"},
  {"id":"frame","module":"cage","on":"pier","share":[0.5,1],"style":"later","set":{"jetty":[-80,80]}}]},
 "belt-tower":{"what":"A hopper and the frame that feeds it","on":["ground"],"width":[130,220],"parts":[
  {"id":"bin","module":"hopper","on":"ground","align":"start","width":[60,84]},{"id":"tower","module":"cage","on":"ground","take":"fill","style":"later","set":{"storeys":[3,4],"plant":0.2}}]}}
})json";
constexpr std::string_view kShippedKindsA = R"json({"kinds":{
"waterworks":{"title":"Waterworks","weight":1,"landform":"basins","variants":{
 "dam":{"title":"Dam","shape":"dam","rules":[
  {"id":"skimmer","module":"gantry","on":"span","of":"basin","take":"each","chance":0.6,"style":"mixed","set":{"clear":[70,104],"deep":[20,26],"stance":10,"load":0.3}},
  {"id":"rooms","module":"pod","on":"deck","of":"skimmer","take":"pack","chance":0.6,"dense":0.4},
  {"id":"under","module":"pod","on":"under","of":"skimmer","take":"pack","chance":0.4,"dense":0.4},
  {"id":"keepers","module":"pod","on":"slope","of":["far","crest"],"take":"pack","chance":0.5,"dense":0.35,"gap":[8,60]},
  {"id":"mast","module":"pylon","on":"slope","take":"each","chance":0.5},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.55,"gap":[2,30]}]},
 "aqueduct":{"title":"Aqueduct","extends":"waterworks/dam","shape":"aqueduct"},
 "tower":{"title":"Water tower","extends":"waterworks/dam","shape":"tower"}}},
"hillside":{"title":"Hillside works","weight":1,"landform":"benches","variants":{
 "sheds":{"title":"Stepped frames","shape":"walls","rules":[
  {"id":"winding","module":"headframe","on":"ground","of":"shaft"},
  {"id":"great-frame","module":"cage","on":"ground","of":"great","take":"fill","style":"mixed","set":{"storeys":[3,5],"plant":0.65,"jetty":[-88,-40],"use":["press","vats","forge"]}},
  {"id":"road","module":"skipway","on":"deck","of":"great-frame","order":"last","to":"ground","to_of":"yard","chance":0.8,"set":{"clear":16,"clear_to":[58,76]}},
  {"id":"tip","module":"hopper","on":"ground","of":"yard","align":"start","width":[60,76],"set":{"height":92}},
  {"id":"frame","module":"cage","on":"ground","of":"bench","take":"fill","style":"mixed","chance":0.85,"set":{"storeys":[2,5],"plant":0.55,"jetty":[0,88],"use":["press","vats","work","forge"]}},
  {"id":"drum","module":"tank","on":"ground","of":"bench","chance":0.7,"width":[50,74],"set":{"height":[84,130],"legs":[0,34]}},
  {"id":"rooms","module":"pod","on":"deck","of":["frame","great-frame"],"take":"pack","chance":0.7,"dense":0.7},
  {"id":"upper","module":"pod","on":"roof","of":"rooms","take":"each","chance":0.3},
  {"id":"cover","module":"canopy","on":"deck","of":["frame","great-frame"],"take":"fill","chance":0.6},
  {"id":"side-rooms","module":"pod","on":"face","take":"pack","chance":0.55,"dense":0.7},
  {"id":"things","module":"plant","on":"deck","take":"pack","dense":0.5,"gap":[8,40]},
  {"id":"stacks","module":"chimney","on":"slope","of":"crest","take":"pack","count":[1,3],"dense":0.7,"gap":[8,26]},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.4,"gap":[6,40]}]},
 "terraces":{"title":"Lived-in terraces","extends":"hillside/sheds","shape":"rooms","drop":["road","tip","stacks","great-frame"],
  "tune":{"frame":{"chance":0.75,"share":[0.4,0.7],"take":"each","align":"start","set":{"storeys":[2,4],"plant":0.15,"jetty":[0,60],"use":"auto"}},"rooms":{"dense":0.85},"upper":{"chance":0.5}},
  "rules":[{"id":"lane","module":"lodging","on":"ground","of":"bench","take":"fill","chance":0.75},{"id":"lights","module":"lamp","on":"ground","of":"bench","take":"pack","dense":0.4,"gap":[20,70]}]},
 "mill":{"title":"Great mill","extends":"hillside/sheds","ground":{"step":[64,92],"great":[2.4,3]},"drop":["great-frame"],
  "tune":{"road":{"of":"mass"},"rooms":{"of":["frame","crown"]},"cover":{"of":["frame","crown"]}},
  "rules":[{"id":"mass","before":"road","module":"hold","on":"ground","of":"great","take":"fill","set":{"height":[110,180],"bay":[72,108]}},
   {"id":"crown","before":"tip","module":"cage","on":"pier","of":"mass","share":[0.5,0.8],"align":"start","style":"later","set":{"storeys":[3,5],"plant":0.65,"jetty":[-80,-40]}},
   {"id":"crown-rooms","module":"lodging","on":"deck","of":["mass","crown"],"take":"fill","chance":0.6}]},
 "old-mill":{"title":"Old mill","shape":"walls","ground":{"great":[2,2.8]},"rules":[
  {"id":"winding","module":"headframe","on":"ground","of":"shaft"},
  {"id":"mill","module":"house","on":"ground","of":"great","take":"fill","style":"dressed-brick","set":{"storeys":5,"mass":["nave","court"],"roof":["lantern","gable","mansard"]}},
  {"id":"shops","module":"house","on":"ground","of":"bench","take":"fill","style":"dressed-brick","chance":0.8,"set":{"storeys":[1,3],"mass":["slab","podium","steps"],"roof":["gable","saw","mansard"]}},
  {"id":"bin","module":"hopper","on":"ground","of":"bench","width":[60,110]},
  {"id":"stack","module":"chimney","on":"slope","of":"crest","count":[1,3],"take":"one"},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.7,"gap":[2,20],"set":{"dead":0.1}}],"weight":0.35},
 "garden-terraces":{"title":"Garden terraces","shape":"rooms","rules":[
  {"id":"winding","module":"headframe","on":"ground","of":"shaft"},
  {"id":"houses","module":"house","on":"ground","of":"bench","take":"each","share":[0.5,0.8],"align":"end","style":"verdigris","set":{"storeys":[1,3],"mass":["row","row","steps"]}},
  {"id":"gardens","module":"scrub","on":"ground","of":"bench","take":"pack","dense":0.8,"gap":[2,12],"set":{"dead":0,"height":[18,34]}},
  {"id":"train","module":"wagons","on":"ground","of":"yard","take":"fill"}],"weight":0.35}}},
"buried":{"title":"Buried district","weight":1,"landform":"dug","variants":{
 "box":{"title":"Braced box","shape":"box","when":{"bedrock":[250,2000]},"rules":[
  {"id":"stack","module":"works-stack","on":"deck","of":"street","take":"one","width":[180,340]},
  {"id":"frame","module":"cage","on":"ground","of":"street","take":"each","width":[90,240],"style":"mixed","chance":0.7,"set":{"storeys":[2,5],"jetty":[-60,60]}},
  {"id":"house","module":"house","on":"ground","of":"street","take":"pack","dense":0.7,"gap":[6,60],"style":"mixed","set":{"storeys":[2,5],"mass":["podium","bridge","slab","court"]}},
  {"id":"house-up","module":"house","on":"deck","of":"street","take":"pack","dense":0.6,"gap":[8,70],"style":"mixed","set":{"storeys":[2,4],"mass":["podium","slab","steps"]}},
  {"id":"rooms","module":"lodging","on":"deck","of":["frame","stack"],"take":"fill","chance":0.6},
  {"id":"side-rooms","module":"pod","on":"face","of":["frame","stack","house"],"take":"pack","chance":0.45,"dense":0.7,"style":"later"},
  {"id":"cover","module":"canopy","on":"deck","of":["frame","stack"],"take":"fill","chance":0.5},
  {"id":"way","module":"gangway","on":"deck","of":["frame","stack"],"to":"deck","to_of":["frame","stack"],"count":[1,3],"chance":0.7},
  {"id":"things","module":"plant","on":"deck","of":["frame","stack","house"],"take":"pack","dense":0.5,"gap":[8,40]},
  {"id":"street-lights","module":"lamp","on":"ground","of":"street","take":"pack","dense":0.6,"gap":[14,60]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[4,30]}]},
 "court":{"title":"Sunken court","extends":"buried/box","shape":"court","when":{"bedrock":[190,2000]},"drop":["stack","house-up"],"tune":{"house":{"set":{"mass":["steps","row","stilts","podium"]}}}},
 "well":{"title":"Round well","extends":"buried/court","shape":"well","when":{"bedrock":[0,2000]},"weight":0.5},
 "chambers":{"title":"Rock chambers","extends":"buried/court","shape":"chambers","when":{"bedrock":[-2000,250]}}}},
"wild":{"title":"Open country","weight":0.4,"landform":"wild","variants":{
 "gorge":{"title":"Gorge","shape":"gorge","rules":[
  {"id":"camp","module":"pod","on":"slope","take":"pack","chance":0.3,"dense":0.25,"gap":[20,120]},
  {"id":"mast","module":"pylon","on":"slope","chance":0.4},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.75,"gap":[0,14],"set":{"height":[46,110],"dead":0.12}}]},
 "quarry":{"title":"Quarry","extends":"wild/gorge","shape":"quarry"},
 "crag":{"title":"Crag","extends":"wild/gorge","shape":"crag"}}}
}})json";
constexpr std::string_view kShippedKindsB = R"json({"kinds":{
"power":{"title":"Power station","weight":1,"landform":"cliff","variants":{
 "pipes":{"title":"Pipes down the face","shape":"face","rules":[
  {"id":"gate","module":"cage","on":"ground","of":"brow","take":"fill","style":"mixed","set":{"storeys":[2,4],"bay":72,"jetty":[52,92],"plant":0,"clad":0.7,"use":"pumps","outline":"level"}},
  {"id":"surge","module":"tank","on":"water","of":"lake","align":"end","width":[62,88],"inset":10,"set":{"height":[170,236],"legs":[90,124]}},
  {"id":"house","module":"hold","on":"ground","of":"toe","take":"fill","set":{"use":"turbine","bay":[82,118],"height":[132,178],"cellar":42,"through":0}},
  {"id":"later-plant","module":"cage","on":"pier","of":"house","share":[0.6,1],"style":"later","set":{"storeys":[3,5],"plant":0.75,"jetty":[56,104]}},
  {"id":"climbers","module":"pod","on":"slope","of":"face","take":"pack","dense":0.75,"gap":[4,22]},
  {"id":"roof-rooms","module":"lodging","on":"deck","of":["house","later-plant","gate"],"take":"fill","chance":0.6},
  {"id":"side-rooms","module":"pod","on":"face","of":["house","later-plant","surge"],"take":"pack","chance":0.6,"dense":0.7,"style":"later"},
  {"id":"cover","module":"canopy","on":"deck","of":"later-plant","take":"fill","chance":0.6},
  {"id":"things","module":"plant","on":"deck","take":"pack","dense":0.45,"gap":[8,50]},
  {"id":"masts","module":"pylon","on":"slope","of":"plateau","take":"pack","dense":1,"gap":[90,170]},
  {"id":"wires","module":"line","on":"top","to":"top","count":[1,3]},{"id":"feeder","module":"line","on":"deck","of":"later-plant","to":"top","set":{"clear":[24,40]}},
  {"id":"growth","module":"scrub","on":"slope","of":["plateau","far"],"take":"pack","dense":0.4,"gap":[4,40]}]},
 "mountain":{"title":"Inside the mountain","extends":"power/pipes","shape":"mountain","when":{"bedrock":[-2000,210]},"weight":2,"tune":{"house":{"set":{"use":"switch"}},"later-plant":{"set":{"storeys":2}}}},
 "two-stations":{"title":"Old and new","extends":"power/pipes","shape":"ledge","rules":[
  {"id":"first-house","module":"hold","on":"ground","of":"ledge","take":"fill","style":"later","set":{"use":"turbine","height":84,"bay":46,"open":0.4}},
  {"id":"first-roof","module":"lodging","on":"deck","of":"first-house","take":"fill"}]},
 "cascade":{"title":"Flood stair","extends":"power/pipes","shape":"stair","drop":["gate","climbers"]},
 "old-hall":{"title":"Turbine hall","shape":"face","rules":[
  {"id":"screens","module":"house","on":"ground","of":"brow","take":"fill","style":"verdigris","set":{"storeys":2,"mass":"slab","roof":"mansard","use":"pumps"}},
  {"id":"surge","module":"tank","on":"water","of":"lake","align":"end","width":[40,48],"inset":10,"set":{"height":[130,180],"legs":[80,110]}},
  {"id":"offices","module":"house","on":"ground","of":"toe","align":"end","width":[60,72],"style":"verdigris","set":{"storeys":[5,6],"mass":"slab","roof":["dome","mansard","flat"],"use":"office","cellars":0}},
  {"id":"hall","module":"house","on":"ground","of":"toe","take":"fill","style":"verdigris","set":{"storeys":[3,4],"mass":"nave","use":"turbine","cellars":0}},
  {"id":"masts","module":"pylon","on":"slope","of":"plateau","take":"pack","dense":1,"gap":[90,170]},{"id":"wires","module":"line","on":"top","to":"top","count":[1,3]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.7,"gap":[2,20],"set":{"dead":0.1}}],"weight":0.35}}},
"crossing":{"title":"Valley crossing","weight":0.8,"landform":"valley","variants":{
 "arches":{"title":"Arches","shape":"arches","when":{"era":["masonry"]},"rules":[
  {"id":"town","module":"house","on":"deck","of":"piers","take":"pack","chance":0.7,"dense":0.45,"width":[60,120],"gap":[2,44],"style":"mixed","set":{"storeys":[2,4],"mass":["row","slab"]}},
  {"id":"frame","module":"cage","on":"deck","of":"bridge","count":[2,4],"width":[70,190],"style":"later","set":{"storeys":[2,4],"jetty":[-50,50]}},
  {"id":"rooms","module":"lodging","on":"deck","of":["bridge","frame"],"take":"fill","chance":0.7},
  {"id":"under","module":"pod","on":"under","take":"pack","chance":0.8,"dense":0.6,"gap":[6,60]},
  {"id":"mill","module":"works-stack","on":"ground","of":"shelf","take":"fill","width":[56,200]},
  {"id":"shelf-rooms","module":"lodging","on":"ground","of":"shelf","take":"fill"},
  {"id":"side-rooms","module":"pod","on":"face","take":"pack","chance":0.4,"dense":0.6},
  {"id":"slope-rooms","module":"pod","on":"slope","of":["side","bank"],"take":"pack","chance":0.6,"dense":0.4,"gap":[8,50]},
  {"id":"lights","module":"lamp","on":"deck","of":"bridge","take":"pack","dense":0.7,"gap":[40,90]},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[4,30]}]},
 "rib":{"title":"Steel rib","extends":"crossing/arches","shape":"rib","when":{"era":["civic"]}},
 "cantilever":{"title":"Cantilevers","extends":"crossing/arches","shape":"cantilever","when":{"era":["civic","concrete"]}},
 "stayed":{"title":"Cable-stayed","extends":"crossing/arches","shape":"stayed","when":{"era":["concrete"]}}}},
"harbour":{"title":"Harbour","weight":0.8,"landform":"quay","variants":{
 "dry-dock":{"title":"Dry dock","shape":"dock","ground":{"edge":[0.6,0.68]},"rules":[
  {"id":"hull","module":"ship","on":"dock","take":"fill"},
  {"id":"crane","module":"gantry","on":"span","take":"fill","set":{"clear":[168,226]}},
  {"id":"bulwark","module":"hold","on":"ground","of":"land","share":[0.7,1],"align":"end","set":{"bay":[74,112],"use":["forge","pumps","press","engine"]}},
  {"id":"later-works","module":"cage","on":"pier","of":"bulwark","share":[0.5,1],"style":"later","set":{"storeys":[3,5],"plant":0.35,"jetty":[-84,84]}},
  {"id":"crane-rooms","module":"pod","on":"deck","of":"crane","take":"pack","dense":0.45,"gap":[14,80]},{"id":"crane-under","module":"pod","on":"under","of":"crane","take":"pack","dense":0.3,"gap":[20,90]},
  {"id":"roof-rooms","module":"lodging","on":"deck","of":["bulwark","later-works"],"take":"fill","chance":0.65},
  {"id":"side-rooms","module":"pod","on":"face","take":"pack","chance":0.6,"dense":0.75,"style":"later"},
  {"id":"cover","module":"canopy","on":"deck","of":"later-works","take":"fill","chance":0.5},
  {"id":"tank","module":"tank","on":"ground","of":"land","chance":0.6,"width":[62,88],"set":{"height":[120,176],"legs":[0,60]}},
  {"id":"freight","module":"boxes","on":"ground","of":["land","quayside"],"take":"pack","dense":0.7,"gap":[2,30]},
  {"id":"things","module":"plant","on":"deck","take":"pack","dense":0.4,"gap":[8,50]},
  {"id":"inland-rooms","module":"pod","on":"slope","of":"inland","take":"pack","chance":0.5,"dense":0.4,"gap":[8,60]},{"id":"edge","module":"margin","on":"slope","take":"each","share":1,"chance":0.5},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.35,"gap":[6,40]}]},
 "pier":{"title":"Offshore platform","extends":"harbour/dry-dock","shape":"open","ground":{"edge":[0.42,0.54]},"drop":["hull","crane","crane-rooms","crane-under"],"rules":[
  {"id":"jacket","module":"jacket","on":"water","of":"sea","align":"start","inset":60,"width":[290,390]},
  {"id":"modules","module":"cage","on":"pier","of":"jacket","style":"later","set":{"storeys":[3,5],"plant":0.6,"jetty":[60,96]}},
  {"id":"deck-rooms","module":"lodging","on":"deck","of":["jacket","modules"],"take":"fill","chance":0.7},
  {"id":"spray-rooms","module":"pod","on":"under","of":"jacket","take":"each","chance":0.55,"set":{"drop":3,"height":28}},
  {"id":"way","module":"gangway","on":"ground","of":"quayside","to":"deck","to_of":"jacket"},
  {"id":"visitor","module":"ship","on":"water","of":"sea","align":"end","chance":0.8}]},
 "slip":{"title":"Breaking yard","extends":"harbour/dry-dock","shape":"open","ground":{"edge":[0.42,0.54]},"drop":["hull","crane","crane-rooms","crane-under"],"rules":[
  {"id":"arm","before":"bulwark","module":"tower-crane","on":"ground","of":"quayside","align":"start"},
  {"id":"arm-rooms","module":"pod","on":"deck","of":"arm","take":"each","chance":0.75,"width":[44,48],"set":{"height":[32,36]}},
  {"id":"wreck","module":"ship","on":"water","of":"sea","align":"start"},{"id":"wreck-rooms","module":"lodging","on":"deck","of":"wreck","chance":0.6,"width":[60,140]}]},
 "old-port":{"title":"Warehouses","shape":"open","rules":[
  {"id":"cranes","module":"quay-crane","on":"ground","of":"quayside","set":{"reach":[120,160]}},
  {"id":"bins","module":"silos","on":"ground","of":"land","chance":0.35},
  {"id":"warehouses","module":"house","on":"ground","of":"land","take":"pack","dense":1,"width":[130,250],"gap":[5,46],"style":"dressed-brick","set":{"storeys":[3,5],"mass":["row","nave","row","court"],"use":["store","auto"],"cellars":[0,1]}},
  {"id":"ship","module":"ship","on":"water","of":"sea","align":"start","set":{"type":["sail","tramp","liner"]}},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.7,"gap":[2,20],"set":{"dead":0.1}}],"weight":0.35}}},
"colliery":{"title":"Colliery","weight":0.8,"landform":"pithead","variants":{
 "pit":{"title":"Twin shafts","shape":"pit","rules":[
  {"id":"rows","module":"pod","on":"slope","take":"pack","chance":0.8,"dense":0.7,"gap":[4,30]},
  {"id":"upper","module":"pod","on":"roof","of":"rows","take":"each","chance":0.35},
  {"id":"mast","module":"pylon","on":"slope","chance":0.6},
  {"id":"growth","module":"scrub","on":"slope","take":"pack","dense":0.5,"gap":[4,30]}]},
 "drift":{"title":"Drift and silos","extends":"colliery/pit","shape":"drift"},
 "engine-house":{"title":"Engine house","extends":"colliery/pit","shape":"engine-house"}}}
}})json";
} // namespace
std::shared_ptr<const Catalogue> shipped_catalogue() {
    static const std::shared_ptr<const Catalogue> all = [] {
        std::shared_ptr<const Catalogue> c = std::make_shared<const Catalogue>(bare_catalogue());
        for (const auto part : {kShippedParts, kShippedKindsA, kShippedKindsB, kCalderaShipped, kShelterShipped, kCampusShipped}) c = extend_catalogue(c, part);
        return c;
    }();
    return all;
}
