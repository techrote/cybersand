"""Reproduce the 16 historical Wave Spill pins on Linux in disposable copies.

Run from the repository root with full Git history and g++ 13. This is a
one-off audit, independent of production hash computation and normal CI.
"""
from pathlib import Path
import subprocess
import tempfile
import hashlib

REVISIONS = (
    "c7386cfb33721e9294d0ec82bbeed9b97bd12414",
    "68e0db19531b1b699e99a7fd564d0dc632c0e6c8",
    "a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726",
    "ee7e5cc317d4e57347685c323c47e22d1d5961a1",
)
OLD = bytes.fromhex("4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a")
CURRENT = bytes.fromhex("a278664c10302a61f6b564344ef36e085a8ccdc77e4907e40629d9af4e9cccb8")


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def fnv(data):
    value = 1469598103934665603
    for byte in data:
        value = ((value ^ byte) * 1099511628211) & 0xffffffffffffffff
    return value


def fixture(s, rev):
    head = s[:s.index("// Every unit")].replace('#include "cybersand/prepared_world.hpp"','')
    observe = r'''
template<class T> unsigned grace(const T &p) {
 if constexpr(requires{p.coyote_left;})return p.coyote_left;
 return 0;
}
void observe(World& w, int width,int height, int tick, const char* mode,int a,int b,int c){
 unsigned long long h=14695981039346656037ULL, f=h;
 auto mix=[](unsigned long long &v,unsigned long long x){v^=x;v*=1099511628211ULL;};
 for(int y=0;y<height;++y)for(int x=0;x<width;++x){
  mix(h,(unsigned)w.stored_material(x,y));mix(h,w.stored_state_a(x,y));mix(h,w.stored_state_b(x,y));mix(h,w.stored_temperature(x,y));
 }
 std::vector<BallisticParcel> ps(w.ballistic_parcel_count());
 if(w.copy_ballistic_parcels(ps)!=ps.size())throw std::runtime_error("parcel copy");
 for(auto p:ps){mix(f,p.x);mix(f,p.y);mix(f,p.vx);mix(f,p.vy);mix(f,p.quantity);mix(f,p.age);mix(f,p.source_body);mix(f,p.contacts);mix(f,p.deferrals);mix(f,grace(p));}
 std::printf("%s %d %d %d %d %016llx %016llx %zu %llu %llu\n",mode,a,b,c,tick,h,f,ps.size(),(unsigned long long)w.water_quantity({0,0,width,height}),(unsigned long long)w.ballistic_water_snapshot().in_flight_quantity);
}
'''
    base = s[s.index('struct Golden'):s.index('        for (int t = 0; t < 400; ++t)',s.index('struct Golden'))]+r'''
 for(int i=0;i<=400;++i){
 if(i==0||i==1||i%20==0)observe(w,n,n,i,"base",golden.scene,golden.substeps,golden.workers);
 if(i!=400)(void)w.tick();
 }
 printf("pin base %d %d %d %d %d %d\n",golden.scene,golden.substeps,golden.workers,w.physical_state_hash()==golden.physical,w.state_hash()==golden.state,w.content_hash()==golden.content);
 }}
'''
    spill = s[s.index("void stream_draw_zero_is_the_earlier"):s.index('        for (int t = 0; t < 120;',s.index("void stream_draw_zero_is_the_earlier"))]+r'''
 for(int i=0;i<=120;++i){
 if(i==0||i==1||i%10==0)observe(*world,384,320,i,"spill",pin.ballistic,pin.share,0);
 if(i!=120)(void)world->tick();
 }
 printf("pin spill %d %d 0 %d %d\n",pin.ballistic,pin.share,world->physical_state_hash()==pin.physical,world->state_hash()==pin.state);
 }}
'''

    h = head
    if rev == REVISIONS[0]:
        h = "\n".join(x for x in h.splitlines() if "wave_flow.spill" not in x)
        base = base[:base.index("        if (golden.workers")] + base[base.index("        World w(cfg)"):]
        spill = ""
    if rev == REVISIONS[1]:
        base = ""
        spill = spill.replace("cfg.wave_flow.spill.stream_draw = draw;", "")
    code = h + observe + base + spill + "\n}\nint main(){"
    if base:
        code += "disabled_spill_reproduces_the_base_law();"
    if spill:
        code += "stream_draw_zero_is_the_earlier_spill_world();"
    return code + "}\n"


def run(rev, original, directory):
    directory.mkdir()
    # Extract only tracked native files from the four fixed trusted revisions.
    archive = directory / "source.tar"
    subprocess.run(["git", "archive", "-o", str(archive), rev, "native/src", "native/include"],
                   check=True, timeout=120)
    subprocess.run(["tar", "xf", archive.name], cwd=directory, check=True, timeout=60)
    world = directory / "native/src/world.cpp"
    key = "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {"
    text = world.read_text()
    require(text.count(key) == 1, "serial hash observer target changed")
    world.write_text("#include <cstdio>\nextern FILE* observer;\n" + text.replace(
        key, key + "\n    if (::observer) std::fputc(byte,::observer);"))
    code = "#include <cstdio>\nFILE* observer=nullptr;\n" + fixture(original, rev)
    for mode, name, fields in (("base", "w.", "golden.scene,golden.substeps,golden.workers"),
                                ("spill", "world->", "pin.ballistic,pin.share")):
        marker = f' printf("pin {mode}'
        fmt = "%d" * len(fields.split(","))
        code = code.replace(marker, f' char path[80];sprintf(path,"{mode}{fmt}.bin",{fields});'
                            f'observer=fopen(path,"wb");if(!observer)throw std::runtime_error("open");'
                            f'(void){name}physical_state_hash();fclose(observer);observer=nullptr;\n' + marker)
    (directory / "probe.cpp").write_text(code)
    sources = ["world", "material_rules", "scheduler_geometry", "settled_world_discovery", "render_snapshot", "c_api"]
    subprocess.run(["g++", "-DCYBERSAND_PHYSICAL_HASH_ORACLE", "-O2", "-std=c++20", "-pthread",
                    "-Inative/include", *[f"native/src/{src}.cpp" for src in sources],
                    "probe.cpp", "-o", "probe"], cwd=directory, check=True, timeout=600)
    rows = subprocess.check_output(["./probe"], cwd=directory, text=True, timeout=600).splitlines()
    return [row for row in rows if not row.startswith("pin ")]


def main():
    original = subprocess.check_output(["git", "show", REVISIONS[2] + ":native/tests/test_wave_spill.cpp"],
                                       text=True, timeout=60)
    successor = Path("native/tests/test_wave_spill.cpp").read_text()
    with tempfile.TemporaryDirectory() as tmp:
        paths = [Path(tmp) / rev for rev in REVISIONS]
        samples = [run(rev, original, path) for rev, path in zip(REVISIONS, paths)]
        require(len(samples[2]) == 320 and samples[0] + samples[1] == samples[2] == samples[3],
                "stored cell, parcel or quantity comparison differs")
        files = sorted(paths[0].glob("*.bin")) + sorted(paths[1].glob("*.bin"))
        require(len(files) == len(set(p.name for p in files)) == 16, "incomplete inventory")
        for path in files:
            raw = path.read_bytes()
            require(raw.count(OLD) == 1, path.name)
            current = raw.replace(OLD, CURRENT)
            for parent in paths[2:]:
                require((parent / path.name).read_bytes() == current, f"{parent.name} {path.name}")
            old, new = fnv(raw), fnv(current)
            require(f"0x{old:016x}ULL" in original, "unknown frozen pin")
            require(f"case 0x{old:016x}ULL: return 0x{new:016x}ULL;" in successor, "mapping mismatch")
            print(path.name, len(raw), raw.index(OLD), hashlib.sha256(raw).hexdigest(),
                  hashlib.sha256(current).hexdigest(), flush=True)


if __name__ == "__main__":
    main()
