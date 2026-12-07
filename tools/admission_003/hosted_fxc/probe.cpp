#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <psapi.h>
#include <powrprof.h>
#include <powerbase.h>
#include <d3dcompiler.h>
#include <d3d11shader.h>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

// Diagnostic only: documented APIs in this process, never an application gate.
// Compile-only; no device, renderer or application is created.
namespace {
std::string utf8(const std::wstring &s) {
    if (s.empty()) return {};
    const int n = WideCharToMultiByte(CP_UTF8, 0, s.data(), int(s.size()), nullptr, 0, nullptr, nullptr);
    std::string result(size_t(n), '\0');
    WideCharToMultiByte(CP_UTF8, 0, s.data(), int(s.size()), result.data(), n, nullptr, nullptr);
    return result;
}
std::string quote(const std::string &s) {
    std::string r = "\"";
    for (unsigned char c : s) {
        if (c == '\\' || c == '"') { r += '\\'; r += char(c); }
        else if (c == '\n') r += "\\n";
        else if (c == '\r') r += "\\r";
        else if (c == '\t') r += "\\t";
        else if (c < 32) r += '?';
        else r += char(c);
    }
    return r + '"';
}
std::string module_path(HMODULE m) {
    if (!m) return {};
    std::vector<wchar_t> name(32768);
    const DWORD n = GetModuleFileNameW(m, name.data(), DWORD(name.size()));
    if (!n || n >= name.size()) throw std::runtime_error("GetModuleFileNameW failed");
    return utf8(std::wstring(name.data(), n));
}
std::vector<char> read(const std::filesystem::path &p) {
    std::ifstream f(p, std::ios::binary | std::ios::ate);
    if (!f) throw std::runtime_error("input open failed");
    const auto n = f.tellg();
    if (n <= 0 || n > 16 * 1024 * 1024) throw std::runtime_error("input size outside diagnostic bound");
    std::vector<char> data(static_cast<size_t>(n));
    f.seekg(0); f.read(data.data(), n);
    if (!f) throw std::runtime_error("input read failed");
    return data;
}
uint64_t ticks(FILETIME f) { return (uint64_t(f.dwHighDateTime) << 32) | f.dwLowDateTime; }
struct Stamp { LONGLONG qpc; uint64_t user, kernel; };
Stamp stamp() {
    LARGE_INTEGER qpc{}; FILETIME created{}, exited{}, kernel{}, user{};
    if (!QueryPerformanceCounter(&qpc) || !GetProcessTimes(GetCurrentProcess(), &created, &exited, &kernel, &user))
        throw std::runtime_error("own-process timing failed");
    return {qpc.QuadPart, ticks(user), ticks(kernel)};
}
double frequency() {
    LARGE_INTEGER f{}; if (!QueryPerformanceFrequency(&f)) throw std::runtime_error("QPC frequency failed");
    return double(f.QuadPart);
}
Stamp start(const char *phase) {
    const auto t = stamp();
    std::cout << "{\"event\":\"phase_start\",\"phase\":" << quote(phase) << ",\"event_qpc\":" << t.qpc << "}" << std::endl;
    // Keep console emission outside the measured API interval.
    return stamp();
}
void end(const char *phase, Stamp a, HRESULT hr) {
    const auto b = stamp();
    std::cout << std::setprecision(12) << "{\"event\":\"phase_end\",\"phase\":" << quote(phase)
              << ",\"hresult\":" << uint32_t(hr) << ",\"qpc_start\":" << a.qpc << ",\"qpc_end\":" << b.qpc
              << ",\"wall_seconds\":" << (b.qpc-a.qpc)/frequency()
              << ",\"own_user_seconds\":" << (b.user-a.user)/10000000.0
              << ",\"own_kernel_seconds\":" << (b.kernel-a.kernel)/10000000.0 << "}" << std::endl;
}
void require(HRESULT hr, const char *where) {
    if (FAILED(hr)) throw std::runtime_error(std::string(where) + " HRESULT=" + std::to_string(uint32_t(hr)));
}

// Documented read-only ProcessorInformation result layout. The Windows SDK
// omits its typedef; Microsoft documents these six ULONG fields explicitly.
struct ProbeProcessorPowerInfo { ULONG Number, MaxMhz, CurrentMhz, MhzLimit, MaxIdleState, CurrentIdleState; };
void observe(const char *when) {
    const auto q=stamp();
    SYSTEM_INFO info{}; GetSystemInfo(&info);
    MEMORYSTATUSEX memory{}; memory.dwLength=sizeof(memory);
    const BOOL memory_ok=GlobalMemoryStatusEx(&memory);
    PROCESS_MEMORY_COUNTERS_EX process_memory{}; process_memory.cb=sizeof(process_memory);
    const BOOL process_memory_ok=GetProcessMemoryInfo(GetCurrentProcess(), reinterpret_cast<PROCESS_MEMORY_COUNTERS *>(&process_memory), sizeof(process_memory));
    DWORD_PTR process_mask=0,system_mask=0; const BOOL affinity_ok=GetProcessAffinityMask(GetCurrentProcess(),&process_mask,&system_mask);
    PROCESS_POWER_THROTTLING_STATE throttling{}; throttling.Version=PROCESS_POWER_THROTTLING_CURRENT_VERSION;
    const BOOL throttling_ok=GetProcessInformation(GetCurrentProcess(),ProcessPowerThrottling,&throttling,sizeof(throttling));
    const DWORD throttling_error=throttling_ok?0:GetLastError();
    FILETIME idle{},kernel{},user{}; const BOOL system_cpu_ok=GetSystemTimes(&idle,&kernel,&user);
    std::vector<ProbeProcessorPowerInfo> processors(info.dwNumberOfProcessors);
    const ULONG processor_status=CallNtPowerInformation(ProcessorInformation,nullptr,0,processors.data(),ULONG(processors.size()*sizeof(processors[0])));
    GUID *scheme=nullptr; const DWORD scheme_status=PowerGetActiveScheme(nullptr,&scheme);
    std::ostringstream scheme_text;
    if (scheme_status==ERROR_SUCCESS && scheme) {
        scheme_text<<std::hex<<std::setfill('0')<<std::setw(8)<<scheme->Data1<<'-'<<std::setw(4)<<scheme->Data2<<'-'<<std::setw(4)<<scheme->Data3<<'-';
        for(int i=0;i<8;i++) {if(i==2) scheme_text<<'-';scheme_text<<std::setw(2)<<unsigned(scheme->Data4[i]);}
        LocalFree(scheme);
    }
    std::cout<<"{\"event\":\"environment_observation\",\"when\":"<<quote(when)<<",\"event_qpc\":"<<q.qpc
        <<",\"logical_processors\":"<<info.dwNumberOfProcessors
        <<",\"priority_class\":"<<GetPriorityClass(GetCurrentProcess())<<",\"thread_priority\":"<<GetThreadPriority(GetCurrentThread())
        <<",\"affinity_ok\":"<<(affinity_ok?"true":"false")<<",\"process_affinity_mask\":"<<uint64_t(process_mask)<<",\"system_affinity_mask\":"<<uint64_t(system_mask)
        <<",\"process_power_throttling_ok\":"<<(throttling_ok?"true":"false")<<",\"process_power_throttling_error\":"<<throttling_error
        <<",\"throttling_control_mask\":"<<throttling.ControlMask<<",\"throttling_state_mask\":"<<throttling.StateMask
        <<",\"memory_ok\":"<<(memory_ok?"true":"false")<<",\"total_physical_bytes\":"<<memory.ullTotalPhys<<",\"available_physical_bytes\":"<<memory.ullAvailPhys
        <<",\"available_pagefile_bytes\":"<<memory.ullAvailPageFile<<",\"memory_load_percent\":"<<memory.dwMemoryLoad
        <<",\"own_process_memory_ok\":"<<(process_memory_ok?"true":"false")<<",\"own_working_set_bytes\":"<<process_memory.WorkingSetSize
        <<",\"own_peak_working_set_bytes\":"<<process_memory.PeakWorkingSetSize<<",\"own_private_commit_bytes\":"<<process_memory.PrivateUsage
        <<",\"own_peak_pagefile_bytes\":"<<process_memory.PeakPagefileUsage
        <<",\"system_cpu_ok\":"<<(system_cpu_ok?"true":"false")<<",\"system_idle_100ns\":"<<ticks(idle)<<",\"system_kernel_including_idle_100ns\":"<<ticks(kernel)<<",\"system_user_100ns\":"<<ticks(user)
        <<",\"active_power_scheme_status\":"<<scheme_status<<",\"active_power_scheme\":"<<quote(scheme_text.str())
        <<",\"processor_information_status\":"<<processor_status<<",\"reported_frequency_boundary_only\":true,\"processor_information\":[";
    if(processor_status==0) for(size_t i=0;i<processors.size();i++) {
        if(i) std::cout<<',';const auto &p=processors[i];
        std::cout<<"{\"number\":"<<p.Number<<",\"reported_current_mhz\":"<<p.CurrentMhz<<",\"max_specified_mhz\":"<<p.MaxMhz<<",\"reported_limit_mhz\":"<<p.MhzLimit<<'}';
    }
    std::cout<<"]}"<<std::endl;
}

int compile(const wchar_t *source, const wchar_t *expected_path, const wchar_t *output, const wchar_t *compiler) {
    const auto original = read(source), expected = read(expected_path);
    std::string text(original.begin(), original.end());
    const std::string stub = "@@ PIXEL OUTPUT @@";
    const auto pos = text.find(stub);
    if (pos == std::string::npos || text.find(stub, pos+stub.size()) != std::string::npos)
        throw std::runtime_error("expected exactly one retained output-signature marker");
    text.replace(pos, stub.size(), "struct PS_OUTPUT { float4 out_frag_color : SV_TARGET0; };\nPS_OUTPUT generateOutput() { PS_OUTPUT output; output.out_frag_color=out_frag_color; return output; }\n");
    HMODULE dll = LoadLibraryExW(compiler, nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!dll) throw std::runtime_error("explicit compiler load failed");
    const auto compiler_path = module_path(dll);
    using Reflect = HRESULT(WINAPI *)(LPCVOID,SIZE_T,REFIID,void **);
    auto reflect = reinterpret_cast<Reflect>(GetProcAddress(dll, "D3DReflect"));
    auto compile_shader = reinterpret_cast<pD3DCompile>(GetProcAddress(dll, "D3DCompile"));
    if (!reflect || !compile_shader) throw std::runtime_error("compiler entrypoint missing");
    ID3D11ShaderReflection *reflection = nullptr;
    require(reflect(expected.data(), expected.size(), __uuidof(ID3D11ShaderReflection), reinterpret_cast<void **>(&reflection)), "D3DReflect");
    D3D11_SHADER_DESC desc{}; require(reflection->GetDesc(&desc), "GetDesc"); reflection->Release();
    const UINT flags = D3DCOMPILE_OPTIMIZATION_LEVEL2; // Pinned Renderer11.cpp default, not reflected metadata flags.
    std::cout << "{\"event\":\"compiler_configuration\",\"module\":" << quote(compiler_path)
              << ",\"reflected_dxbc_flags\":" << desc.Flags << ",\"flags1_pinned_angle_default\":" << flags << ",\"flags2\":0,\"shader_version\":" << desc.Version
              << ",\"entry\":\"main\",\"target\":\"ps_5_0\",\"loop_flatten_macro\":\"1\",\"template_bytes\":" << original.size()
              << ",\"generated_source_bytes\":" << text.size() << "}" << std::endl;
    D3D_SHADER_MACRO macros[] = {{"ANGLE_ENABLE_LOOP_FLATTEN", "1"}, {nullptr, nullptr}};
    ID3DBlob *binary=nullptr, *errors=nullptr;
    observe("before_D3DCompile");
    const auto t = start("D3DCompile");
    const HRESULT hr = compile_shader(text.data(), text.size(), "fakepath", macros, nullptr, "main", "ps_5_0", flags, 0, &binary, &errors);
    end("D3DCompile", t, hr);
    observe("after_D3DCompile");
    if (errors) {
        std::string diagnostic(static_cast<const char *>(errors->GetBufferPointer()), errors->GetBufferSize());
        std::cout << "{\"event\":\"compiler_diagnostics\",\"text\":" << quote(diagnostic) << "}" << std::endl;
        errors->Release();
    }
    require(hr, "D3DCompile");
    if (!binary) throw std::runtime_error("successful compile omitted binary");
    const size_t bytes=binary->GetBufferSize();
    const bool equal=bytes==expected.size() && std::memcmp(binary->GetBufferPointer(), expected.data(), bytes)==0;
    std::ofstream f(output,std::ios::binary); f.write(static_cast<const char *>(binary->GetBufferPointer()), bytes); f.close();
    if (!f) throw std::runtime_error("compiled output write failed");
    std::cout << "{\"event\":\"binary_result\",\"bytes\":" << bytes << ",\"actual_retained_dxbc_byte_equal\":" << (equal?"true":"false") << "}" << std::endl;
    binary->Release(); FreeLibrary(dll);
    return equal?0:2;
}

}
int wmain(int argc,wchar_t **argv) {
    try {
        std::cout << "{\"event\":\"start\",\"pid\":" << GetCurrentProcessId() << ",\"qpc_frequency\":" << std::setprecision(15) << frequency() << "}" << std::endl;
        if (argc==6 && std::wstring(argv[1])==L"compile") return compile(argv[2],argv[3],argv[4],argv[5]);
        throw std::runtime_error("usage: probe compile template expected-dxbc output compiler-dll");
    } catch (const std::exception &e) {
        std::cout << "{\"event\":\"error\",\"message\":" << quote(e.what()) << "}" << std::endl;
        return 1;
    }
}
