// Geometry controls only; these do not supply physical admission evidence.
namespace micro_cover_test {
// Frozen R2 row-run algorithm: preserve every previously accepted cover exactly.
Outcome original(const FragmentCapture& capture,
        std::array<Rect,kMicrofragmentShapes>& result,std::uint32_t& count) noexcept {
    count=0;result={};
    if (!microfragment_detail::eligible(capture)) return Outcome::Unsupported;
    std::array<std::uint32_t,kMicrofragmentAtoms> occupied{};
    for (std::size_t i=0;i<capture.atoms.size();++i) occupied[i]=capture.atoms[i].local_index;
    std::sort(occupied.begin(),occupied.begin()+static_cast<std::ptrdiff_t>(capture.atoms.size()));
    for (std::size_t i=1;i<capture.atoms.size();++i)
        if (occupied[i]==occupied[i-1]) return Outcome::Invalid;
    const auto width=static_cast<std::uint32_t>(capture.bounds.width);
    std::size_t cursor=0;
    while (cursor<capture.atoms.size()) {
        const auto y=occupied[cursor]/width;
        const auto x=occupied[cursor]%width;
        auto end=x+1; ++cursor;
        while (cursor<capture.atoms.size() && occupied[cursor]/width==y &&
               occupied[cursor]%width==end) {++end;++cursor;}
        std::uint32_t previous=count;
        for (std::uint32_t i=0;i<count;++i)
            if (result[i].x==x && result[i].width==end-x &&
                static_cast<std::uint32_t>(result[i].y)+result[i].height==y) {
                previous=i;break;
            }
        if (previous<count) {
            if (result[previous].height==UINT16_MAX) return Outcome::Capacity;
            ++result[previous].height;
        } else {
            if (count==kMicrofragmentShapes) return Outcome::Capacity;
            result[count++]={static_cast<std::uint16_t>(x),static_cast<std::uint16_t>(y),
                static_cast<std::uint16_t>(end-x),1};
        }
    }
    return Outcome::Accepted;
}
FragmentCapture capture(std::uint16_t width,std::uint16_t height,const std::vector<std::uint32_t>& cells) {
    FragmentCapture result;result.bounds={0,0,width,height};result.component_digest=1;
    for (const auto local:cells) {
        FragmentAtom atom;atom.local_index=local;atom.source_index=local;
        atom.role=Role::Structural;atom.payload={Material::RedBrick};result.atoms.push_back(atom);
        result.mass.com_x+=local%width+.5;result.mass.com_y+=local/width+.5;
    }
    result.mass.mass=cells.size();
    if (!cells.empty()) {
        result.mass.com_x/=cells.size();result.mass.com_y/=cells.size();
        for (const auto local:cells) {
            const auto dx=local%width+.5-result.mass.com_x,dy=local/width+.5-result.mass.com_y;
            result.mass.inertia+=dx*dx+dy*dy+1./6.;
        }
    }
    return result;
}
bool exact(const FragmentCapture& capture,const std::array<Rect,kMicrofragmentShapes>& rectangles,std::uint32_t count) {
    if (!count || count>16) return false;
    std::vector<std::uint32_t> expected,actual;
    for (const auto& atom:capture.atoms) expected.push_back(atom.local_index);
    for (std::uint32_t i=0;i<count;++i) {
        const auto r=rectangles[i];
        if (!r.width || !r.height || static_cast<std::uint32_t>(r.x)+r.width>capture.bounds.width ||
            static_cast<std::uint32_t>(r.y)+r.height>capture.bounds.height ||
            static_cast<std::uint32_t>(r.width)*r.height>capture.atoms.size()) return false;
        for (std::uint32_t y=r.y;y<static_cast<std::uint32_t>(r.y)+r.height;++y)
            for (std::uint32_t x=r.x;x<static_cast<std::uint32_t>(r.x)+r.width;++x)
                actual.push_back(y*capture.bounds.width+x);
    }
    std::sort(expected.begin(),expected.end());std::sort(actual.begin(),actual.end());
    return actual==expected && std::adjacent_find(actual.begin(),actual.end())==actual.end();
}
void compare(const FragmentCapture& capture) {
    std::array<Rect,kMicrofragmentShapes> before{},after{};std::uint32_t bc=0,ac=0;
    const auto old=original(capture,before,bc),now=microfragment_detail::cover(capture,after,ac);
    if (old!=Outcome::Capacity || now!=Outcome::Accepted) {
        CHECK(now==old);CHECK(ac==bc && after==before);
    }
    if (now==Outcome::Accepted) {
        CHECK(exact(capture,after,ac));
        MicrofragmentInstallation installed;installed.shapes=after;installed.shape_count=ac;installed.mass=capture.mass;
        CHECK(microfragment_detail::exact_geometry(capture,installed));
        CHECK(microfragment_detail::canonical_geometry(capture,installed)==(old==Outcome::Accepted));
        if (ac>1) {
            std::swap(installed.shapes[0],installed.shapes[1]);
            CHECK(microfragment_detail::exact_geometry(capture,installed));
            CHECK(!microfragment_detail::canonical_geometry(capture,installed));
            std::swap(installed.shapes[0],installed.shapes[1]);
        }
        ++installed.shapes[0].width;CHECK(!microfragment_detail::exact_geometry(capture,installed));
    }
}
} // namespace micro_cover_test

void m5_microfragment_alternate_cover_is_exact_and_compatible() {
    m5_microfragment_canonical_capacity_retains_source();
    using namespace micro_cover_test;
    for (auto slots:{0U,3U,4U,5U,8U,15U,16U,17U,UINT32_MAX}) {
        Limits limits;
        limits.compact_slots=slots;
        const bool allowed=slots==4 || slots==8 || slots==16;
        try {
            Registry registry(limits,1,1);
            CHECK(allowed && registry.microfragments().size()==slots && registry.microfragment_count()==0);
        } catch (const std::invalid_argument&) {
            CHECK(!allowed);
        }
    }
    CHECK(Limits{}.compact_slots==4 && kMicrofragmentSlots==16 && kMicrofragmentAtoms==64 && kMicrofragmentShapes==16);
    for (std::uint32_t mask=1;mask<65536;++mask) {
        std::vector<std::uint32_t> cells;
        for (std::uint32_t at=0;at<16;++at) if (mask&(1U<<at)) cells.push_back(at);
        compare(capture(4,4,cells));
    }
    for (const std::uint32_t columns:{16U,32U}) {
        std::vector<std::uint32_t> cells;
        for (std::uint32_t x=0;x<columns;++x) {
            cells.push_back(columns+x);cells.push_back((x%2?2:0)*columns+x);
        }
        const auto value=capture(static_cast<std::uint16_t>(columns),3,cells);
        std::array<Rect,kMicrofragmentShapes> result{},before{};std::uint32_t count=0,bc=0;
        CHECK(original(value,before,bc)==Outcome::Capacity);
        CHECK(microfragment_detail::cover(value,result,count)==(columns==16?Outcome::Accepted:Outcome::Capacity));
        if (columns==16) {
            CHECK(count==16 && exact(value,result,count));
            for (const auto rectangle:result) CHECK(rectangle.width==1 && rectangle.height==2);
        } else CHECK(result==before && count==bc);
        compare(value);
    }
    std::uint32_t random=0x54b314f1U;
    for (unsigned sample=0;sample<1024;++sample) {
        std::vector<std::uint32_t> cells;
        for (unsigned i=0;i<64;++i) {
            random=1664525U*random+1013904223U;
            if (random&(1U<<31)) cells.push_back(i);
        }
        compare(capture(8,8,cells));
    }
    compare(capture(65535,65535,{0,65534U,4294836224U}));
    auto bad=capture(4,4,{0,1});bad.atoms.push_back(bad.atoms[0]);compare(bad);
    for (const auto material:{Material::Wood,Material::SteelPlate,Material::Water,Material::Sand,
            Material::Acid,Material::Lava,Material::Fire,Material::Smoke}) {
        bad=capture(4,4,{0,1});bad.atoms[0].payload.material=material;compare(bad);
    }
    bad=capture(4,4,{0,1});bad.atoms[0].payload.state_a=1;compare(bad);
    bad=capture(4,4,{0,1});bad.atoms[0].payload.state_b=1;compare(bad);
    bad=capture(4,4,{0,1});bad.atoms[0].payload.temperature=201;compare(bad);
    bad=capture(4,4,{0,16});compare(bad);
    bad=capture(65,1,{});for (std::uint32_t at=0;at<65;++at) {
        FragmentAtom atom;atom.local_index=at;atom.role=Role::Structural;atom.payload={Material::RedBrick};bad.atoms.push_back(atom);
    }
    compare(bad);
    std::printf("M5_MICROFRAGMENT_COVER masks=65535 random=1024 original_32_comb=16 original_64_comb=CAPACITY exact_union=true physical_receipts=NONE\n");
}
