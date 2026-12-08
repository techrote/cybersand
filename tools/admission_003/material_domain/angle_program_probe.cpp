// Supplemental own-process attribution, never engine/startup admission.
// Build with the actual Windows SDK: cl /std:c++17 /EHsc /O2 /W4
//   angle_program_probe.cpp /link d3d11.lib dxgi.lib
// The caller binds every input/compiler/probe hash and owns a literal180s child.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <dxgi.h>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

template<class T> struct Owner {
    T *value = nullptr;
    ~Owner() { if (value) value->Release(); }
    Owner() = default;
    Owner(const Owner &) = delete;
    Owner &operator=(const Owner &) = delete;
};

struct Module {
    HMODULE value = nullptr;
    ~Module() { if (value) FreeLibrary(value); }
};

static std::string utf8(const wchar_t *value) {
    const int n = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, value, -1,
                                     nullptr, 0, nullptr, nullptr);
    if (!n) throw std::runtime_error("UTF8 conversion failed");
    std::string result(static_cast<size_t>(n), '\0');
    if (!WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, value, -1,
                            result.data(), n, nullptr, nullptr))
        throw std::runtime_error("UTF8 conversion failed");
    result.pop_back();
    return result;
}

// Do not call this `quoted`: argument-dependent lookup also finds std::quoted
// from <iomanip>, whose mutable-string overload does not escape JSON controls.
static std::string json_quoted(const std::string &value) {
    const char *hex = "0123456789abcdef";
    std::string result = "\"";
    for (const unsigned char c : value) {
        if (c == '\\' || c == '"') { result += '\\'; result += static_cast<char>(c); }
        else if (c < 32) { result += "\\u00"; result += hex[c >> 4]; result += hex[c & 15]; }
        else result += static_cast<char>(c);
    }
    return result + "\"";
}

static std::vector<char> read(const wchar_t *path) {
    std::ifstream stream(std::filesystem::path(path), std::ios::binary | std::ios::ate);
    if (!stream) throw std::runtime_error("Input cannot be opened");
    const auto size = stream.tellg();
    if (size <= 0 || size > 16 * 1024 * 1024) throw std::runtime_error("Input capacity exceeded");
    std::vector<char> result(static_cast<size_t>(size));
    stream.seekg(0);
    if (!stream.read(result.data(), static_cast<std::streamsize>(result.size())))
        throw std::runtime_error("Input truncated");
    return result;
}

static uint64_t ticks(FILETIME value) {
    return (static_cast<uint64_t>(value.dwHighDateTime) << 32) | value.dwLowDateTime;
}

struct Sample {
    LARGE_INTEGER qpc{};
    FILETIME process_user{}, process_kernel{}, thread_user{}, thread_kernel{};
};

static Sample sample() {
    Sample result;
    FILETIME created{}, exited{};
    if (!GetProcessTimes(GetCurrentProcess(), &created, &exited,
                         &result.process_kernel, &result.process_user) ||
        !GetThreadTimes(GetCurrentThread(), &created, &exited,
                        &result.thread_kernel, &result.thread_user) ||
        !QueryPerformanceCounter(&result.qpc))
        throw std::runtime_error("API timing boundary unavailable");
    return result;
}

static void phase(const char *name, const Sample &begin, const Sample &end,
                  LARGE_INTEGER frequency, HRESULT result) {
    std::cout << std::setprecision(17)
        << "{\"event\":\"phase_end\",\"phase\":" << json_quoted(name)
        << ",\"hresult\":" << static_cast<int64_t>(result)
        << ",\"wall_seconds\":" << static_cast<double>(end.qpc.QuadPart - begin.qpc.QuadPart) / frequency.QuadPart
        << ",\"process_user_seconds\":" << (ticks(end.process_user)-ticks(begin.process_user))/10000000.0
        << ",\"process_kernel_seconds\":" << (ticks(end.process_kernel)-ticks(begin.process_kernel))/10000000.0
        << ",\"thread_user_seconds\":" << (ticks(end.thread_user)-ticks(begin.thread_user))/10000000.0
        << ",\"thread_kernel_seconds\":" << (ticks(end.thread_kernel)-ticks(begin.thread_kernel))/10000000.0
        << "}\n" << std::flush;
}

static void write_new(const wchar_t *path, const void *data, size_t size) {
    HANDLE file = CreateFileW(path, GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
    if (file == INVALID_HANDLE_VALUE) throw std::runtime_error("Output must be a new file");
    DWORD written = 0;
    const bool ok = size <= MAXDWORD && WriteFile(file, data, static_cast<DWORD>(size), &written, nullptr)
                    && written == size && FlushFileBuffers(file);
    const bool closed = CloseHandle(file) != 0;
    if (!ok || !closed) throw std::runtime_error("Output could not be sealed");
}

int wmain(int argc, wchar_t **argv) {
    try {
        if (argc != 6) throw std::runtime_error("Arguments: input.hlsl expected.dxbc output.dxbc exact-compiler.dll WARP|HARDWARE");
        const std::wstring requested = argv[5];
        if (requested != L"WARP" && requested != L"HARDWARE")
            throw std::runtime_error("Explicit WARP or HARDWARE required");
        const auto source = read(argv[1]);
        const auto expected = read(argv[2]);
        constexpr char stub_marker[] = "@@";
        if (std::search(source.begin(), source.end(), stub_marker, stub_marker + 2) != source.end())
            throw std::runtime_error("Unresolved ANGLE HLSL stub");
        LARGE_INTEGER frequency{};
        if (!QueryPerformanceFrequency(&frequency)) throw std::runtime_error("QPC unavailable");
        Module compiler;
        compiler.value = LoadLibraryExW(argv[4], nullptr,
            LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        if (!compiler.value) throw std::runtime_error("Exact requested compiler could not load");
        const auto compile = reinterpret_cast<pD3DCompile>(GetProcAddress(compiler.value, "D3DCompile"));
        if (!compile) throw std::runtime_error("Requested compiler has no D3DCompile");
        wchar_t module_path[32768]{};
        const DWORD path_size = GetModuleFileNameW(compiler.value, module_path, 32768);
        if (!path_size || path_size >= 32768) throw std::runtime_error("Loaded compiler path unavailable");
        std::cout << "{\"event\":\"configuration\",\"scope\":\"separate own-process API observations, no Main/cold/GPU timing credit\","
            "\"loaded_compiler\":" << json_quoted(utf8(module_path))
            << ",\"source_bytes\":" << source.size() << ",\"expected_bytes\":" << expected.size()
            << ",\"source_name\":\"fakepath\",\"entry\":\"main\",\"target\":\"ps_5_0\","
            "\"flags1\":49152,\"flags2\":0,\"loop_flatten_macro\":\"1\","
            "\"driver_type\":" << json_quoted(utf8(argv[5])) << ",\"device_flags\":0}\n" << std::flush;
        const D3D_SHADER_MACRO macros[] = {{"ANGLE_ENABLE_LOOP_FLATTEN", "1"}, {nullptr, nullptr}};
        Owner<ID3DBlob> binary, errors;
        auto begin = sample();
        const HRESULT compiled = compile(source.data(), source.size(), "fakepath", macros, nullptr,
            "main", "ps_5_0", D3DCOMPILE_OPTIMIZATION_LEVEL2, 0, &binary.value, &errors.value);
        auto end = sample();
        phase("D3DCompile", begin, end, frequency, compiled);
        if (errors.value) {
            std::string message(static_cast<const char *>(errors.value->GetBufferPointer()), errors.value->GetBufferSize());
            if (message.size() > 32768) message.resize(32768);
            std::cout << "{\"event\":\"compiler_message\",\"message\":" << json_quoted(message) << "}\n" << std::flush;
        }
        if (FAILED(compiled) || !binary.value) throw std::runtime_error("Compilation failed; no alternative flags attempted");
        write_new(argv[3], binary.value->GetBufferPointer(), binary.value->GetBufferSize());
        const bool equal = binary.value->GetBufferSize() == expected.size() &&
            std::memcmp(binary.value->GetBufferPointer(), expected.data(), expected.size()) == 0;
        std::cout << "{\"event\":\"entire_dxbc_identity\",\"equal\":" << (equal ? "true" : "false")
            << ",\"bytes\":" << binary.value->GetBufferSize() << "}\n" << std::flush;
        if (!equal) throw std::runtime_error("Compiler did not reproduce entire actual cache DXBC");
        Owner<ID3D11Device> device;
        Owner<ID3D11DeviceContext> context;
        D3D_FEATURE_LEVEL actual{};
        const D3D_FEATURE_LEVEL levels[] = {D3D_FEATURE_LEVEL_11_1, D3D_FEATURE_LEVEL_11_0};
        begin = sample();
        const HRESULT created = D3D11CreateDevice(nullptr,
            requested == L"WARP" ? D3D_DRIVER_TYPE_WARP : D3D_DRIVER_TYPE_HARDWARE,
            nullptr, 0, levels, 2, D3D11_SDK_VERSION, &device.value, &actual, &context.value);
        end = sample();
        phase("D3D11CreateDevice", begin, end, frequency, created);
        if (FAILED(created) || !device.value) throw std::runtime_error("Requested D3D11 device failed; no fallback attempted");
        Owner<IDXGIDevice> dxgi;
        Owner<IDXGIAdapter> adapter;
        DXGI_ADAPTER_DESC description{};
        if (FAILED(device.value->QueryInterface(__uuidof(IDXGIDevice), reinterpret_cast<void **>(&dxgi.value))) ||
            FAILED(dxgi.value->GetAdapter(&adapter.value)) || FAILED(adapter.value->GetDesc(&description)))
            throw std::runtime_error("Actual adapter identity unavailable");
        std::cout << "{\"event\":\"adapter\",\"description\":" << json_quoted(utf8(description.Description))
            << ",\"vendor_id\":" << description.VendorId << ",\"device_id\":" << description.DeviceId
            << ",\"subsystem_id\":" << description.SubSysId << ",\"revision\":" << description.Revision
            << ",\"luid_high\":" << description.AdapterLuid.HighPart << ",\"luid_low\":" << description.AdapterLuid.LowPart
            << ",\"feature_level\":" << static_cast<unsigned int>(actual) << "}\n" << std::flush;
        Owner<ID3D11PixelShader> pixel;
        begin = sample();
        const HRESULT shader = device.value->CreatePixelShader(binary.value->GetBufferPointer(),
            binary.value->GetBufferSize(), nullptr, &pixel.value);
        end = sample();
        phase("CreatePixelShader", begin, end, frequency, shader);
        if (FAILED(shader) || !pixel.value) throw std::runtime_error("Actual pixel shader creation failed");
        if (FAILED(device.value->GetDeviceRemovedReason())) throw std::runtime_error("Created device was removed");
        std::cout << "{\"event\":\"complete\",\"exact_dxbc\":true,\"gpu_execution_measured\":false}\n" << std::flush;
        return 0;
    } catch (const std::exception &error) {
        std::cout << "{\"event\":\"failure\",\"reason\":" << json_quoted(error.what()) << "}\n" << std::flush;
        return 1;
    }
}
