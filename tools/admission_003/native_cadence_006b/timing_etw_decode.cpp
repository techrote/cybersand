// Read-only ETL extraction. No trace is started, stopped or reconfigured here.
// Compile on Windows: cl /nologo /std:c++17 /O2 /EHsc timing_etw_decode.cpp
//                    /Fe:timing_etw_decode.exe /link advapi32.lib tdh.lib
// Usage: timing_etw_decode.exe INPUT.etl OUTPUT.jsonl TID,BEGIN_QPC,END_QPC [...]
//        [--priority-context]  (opt-in v2 full trace scheduling context)
// TDH resolves named properties; no guessed binary payload offsets are used.
// See Microsoft Learn: Thread_V2, ReadyThread, CSwitch, TdhGetProperty,
// EVENT_TRACE_LOGFILEW and TRACE_LOGFILE_HEADER. Raw timestamps must be QPC.
#if !defined(_WIN32)
#error This read-only ETL decoder requires Windows.
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <evntrace.h>
#include <evntcons.h>
#include <tdh.h>

#include <algorithm>
#include <cerrno>
#include <climits>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cwchar>
#include <filesystem>
#include <fstream>
#include <map>
#include <string>
#include <vector>

namespace {
using u64 = std::uint64_t;
constexpr GUID kThreadGuid{0x3d6fa8d1, 0xfe05, 0x11d0, {0x9d, 0xda, 0x00, 0xc0, 0x4f, 0xd7, 0xba, 0x7c}};
struct Scope { DWORD tid = 0; u64 begin = 0, end = 0; };
struct Event {
    u64 stamp = 0;
    DWORD new_tid = 0, old_tid = 0, header_tid = 0, header_pid = 0;
    int old_state = 0, old_reason = 0, ready_flags = 0;
    int new_priority = 0, old_priority = 0, old_ideal_cpu = 0, adjust_reason = 0, adjust_increment = 0;
    unsigned opcode = 0, version = 0, cpu = 0;
};
struct Identity { u64 stamp = 0; DWORD tid = 0, pid = 0; unsigned opcode = 0; };
struct State {
    std::vector<Scope> scopes;
    std::vector<Event> events;
    std::vector<Identity> identities;
    std::map<ULONG, u64> errors;
    u64 total_events = 0, thread_events = 0, ready_events = 0, switch_events = 0;
    bool truncated = false;
    bool priority_context = false;
};

bool watched(const State& state, DWORD tid, u64 stamp) {
    for (const auto& scope : state.scopes)
        if (tid == scope.tid && stamp >= scope.begin && stamp <= scope.end) return true;
    return false;
}

template<class T>
bool property(EVENT_RECORD* event, const wchar_t* name, T& value, State& state) {
    PROPERTY_DATA_DESCRIPTOR descriptor{};
    descriptor.PropertyName = reinterpret_cast<ULONGLONG>(name);
    descriptor.ArrayIndex = ULONG_MAX;
    ULONG size = 0;
    ULONG error = TdhGetPropertySize(event, 0, nullptr, 1, &descriptor, &size);
    if (error == ERROR_SUCCESS && size != sizeof(T)) error = ERROR_BAD_LENGTH;
    if (error == ERROR_SUCCESS)
        error = TdhGetProperty(event, 0, nullptr, 1, &descriptor, sizeof(T), reinterpret_cast<PBYTE>(&value));
    if (error == ERROR_SUCCESS) return true;
    ++state.errors[error];
    return false;
}

void WINAPI event_callback(EVENT_RECORD* record) {
    auto& state = *static_cast<State*>(record->UserContext);
    ++state.total_events;
    if (!IsEqualGUID(record->EventHeader.ProviderId, kThreadGuid)) return;
    ++state.thread_events;
    const auto opcode = record->EventHeader.EventDescriptor.Opcode;
    if (state.priority_context && opcode >= 1 && opcode <= 4) {
        Identity identity;
        identity.stamp = static_cast<u64>(record->EventHeader.TimeStamp.QuadPart);
        identity.opcode = opcode;
        if (!property(record, L"TThreadId", identity.tid, state) ||
            !property(record, L"ProcessId", identity.pid, state)) return;
        if (state.events.size() + state.identities.size() >= 1'000'000) { state.truncated = true; return; }
        state.identities.push_back(identity);
        return;
    }
    if (opcode != 36 && opcode != 50) return;
    Event event;
    event.stamp = static_cast<u64>(record->EventHeader.TimeStamp.QuadPart);
    event.opcode = opcode;
    event.version = record->EventHeader.EventDescriptor.Version;
    event.cpu = record->BufferContext.ProcessorNumber;
    event.header_tid = record->EventHeader.ThreadId;
    event.header_pid = record->EventHeader.ProcessId;
    if (opcode == 50) {
        ++state.ready_events;
        if (!property(record, L"TThreadId", event.new_tid, state)) return;
        if (!state.priority_context && !watched(state, event.new_tid, event.stamp)) return;
        std::int8_t flags = 0;
        if (!property(record, L"Flag", flags, state)) return;
        event.ready_flags = flags;
        if (state.priority_context) {
            std::int8_t reason = 0, increment = 0;
            if (!property(record, L"AdjustReason", reason, state) ||
                !property(record, L"AdjustIncrement", increment, state)) return;
            event.adjust_reason = reason;
            event.adjust_increment = increment;
        }
    } else {
        ++state.switch_events;
        if (!property(record, L"NewThreadId", event.new_tid, state) ||
            !property(record, L"OldThreadId", event.old_tid, state)) return;
        if (!state.priority_context && !watched(state, event.new_tid, event.stamp) &&
            !watched(state, event.old_tid, event.stamp)) return;
        std::int8_t old_state = 0, old_reason = 0;
        if (!property(record, L"OldThreadState", old_state, state) ||
            !property(record, L"OldThreadWaitReason", old_reason, state)) return;
        event.old_state = old_state;
        event.old_reason = old_reason;
        if (state.priority_context) {
            std::int8_t new_priority = 0, old_priority = 0, old_ideal_cpu = 0;
            if (!property(record, L"NewThreadPriority", new_priority, state) ||
                !property(record, L"OldThreadPriority", old_priority, state) ||
                !property(record, L"OldThreadWaitIdealProcessor", old_ideal_cpu, state)) return;
            event.new_priority = new_priority;
            event.old_priority = old_priority;
            event.old_ideal_cpu = old_ideal_cpu;
        }
    }
    if (state.events.size() + state.identities.size() >= 1'000'000) { state.truncated = true; return; }
    state.events.push_back(event);
}

ULONG WINAPI buffer_callback(EVENT_TRACE_LOGFILEW* logfile) {
    const auto& state = *static_cast<State*>(logfile->Context);
    return state.truncated ? FALSE : TRUE;
}

bool number(const std::wstring& text, u64& value) {
    if (text.empty() || text.find_first_not_of(L"0123456789") != std::wstring::npos) return false;
    wchar_t* end = nullptr;
    errno = 0;
    value = std::wcstoull(text.c_str(), &end, 10);
    return errno == 0 && end == text.c_str() + text.size();
}

bool scope(const wchar_t* text, Scope& result) {
    const std::wstring input(text);
    const auto first = input.find(L',');
    if (first == std::wstring::npos) return false;
    const auto second = input.find(L',', first + 1);
    if (second == std::wstring::npos || input.find(L',', second + 1) != std::wstring::npos) return false;
    u64 tid = 0;
    if (!number(input.substr(0, first), tid) || tid == 0 || tid > 0xffffffffULL ||
        !number(input.substr(first + 1, second - first - 1), result.begin) ||
        !number(input.substr(second + 1), result.end) || result.begin >= result.end) return false;
    result.tid = static_cast<DWORD>(tid);
    return true;
}
}  // namespace

int wmain(int argc, wchar_t** argv) {
    if (argc < 4 || argc > 68) return 2;
    State state;
    for (int i = 3; i < argc; ++i) {
        if (std::wstring(argv[i]) == L"--priority-context") {
            if (state.priority_context) return 2;
            state.priority_context = true;
            continue;
        }
        Scope parsed;
        if (!scope(argv[i], parsed)) return 2;
        state.scopes.push_back(parsed);
    }
    if (state.scopes.empty()) return 2;
    state.events.reserve(200'000);
    EVENT_TRACE_LOGFILEW logfile{};
    logfile.LogFileName = argv[1];
    logfile.ProcessTraceMode = PROCESS_TRACE_MODE_EVENT_RECORD | PROCESS_TRACE_MODE_RAW_TIMESTAMP;
    logfile.EventRecordCallback = event_callback;
    logfile.BufferCallback = buffer_callback;
    logfile.Context = &state;
    const TRACEHANDLE handle = OpenTraceW(&logfile);
    if (handle == INVALID_PROCESSTRACE_HANDLE) {
        std::fprintf(stderr, "OpenTraceW failed: %lu\n", static_cast<unsigned long>(GetLastError()));
        return 1;
    }
    std::ofstream out{std::filesystem::path(argv[2])};
    if (!out) { CloseTrace(handle); return 1; }
    const auto header = logfile.LogfileHeader;
    out << "{\"kind\":\"header\",\"schema\":" << (state.priority_context ? 2 : 1)
        << ",\"raw_timestamps\":true,\"clock_type\":" << header.ReservedFlags
        << ",\"frequency\":" << header.PerfFreq.QuadPart << ",\"events_lost\":" << header.EventsLost
        << ",\"buffers_lost\":" << header.BuffersLost << ",\"processors\":" << header.NumberOfProcessors
        << ",\"provider_version\":" << header.ProviderVersion << ",\"timer_expiration_observed\":false";
    if (state.priority_context) out << ",\"priority_context\":true";
    out << "}\n";
    TRACEHANDLE handles[]{handle};
    const ULONG result = ProcessTrace(handles, 1, nullptr, nullptr);
    const ULONG close_result = CloseTrace(handle);
    // Retain callback delivery order. Readers must explicitly handle equal or
    // inverted timestamps rather than assuming callback order is causal order.
    for (const auto& event : state.events) {
        out << "{\"kind\":\"event\",\"timestamp\":" << event.stamp << ",\"opcode\":" << event.opcode
            << ",\"version\":" << event.version << ",\"cpu\":" << event.cpu
            << ",\"new_tid\":" << event.new_tid << ",\"old_tid\":" << event.old_tid
            << ",\"header_tid\":" << event.header_tid << ",\"header_pid\":" << event.header_pid
            << ",\"old_state\":" << event.old_state << ",\"old_reason\":" << event.old_reason
            << ",\"ready_flags\":" << event.ready_flags;
        if (state.priority_context)
            out << ",\"new_priority\":" << event.new_priority << ",\"old_priority\":" << event.old_priority
                << ",\"old_ideal_cpu\":" << event.old_ideal_cpu
                << ",\"adjust_reason\":" << event.adjust_reason << ",\"adjust_increment\":" << event.adjust_increment;
        out << "}\n";
    }
    for (const auto& identity : state.identities)
        out << "{\"kind\":\"thread_identity\",\"timestamp\":" << identity.stamp << ",\"opcode\":" << identity.opcode
            << ",\"thread_id\":" << identity.tid << ",\"process_id\":" << identity.pid << "}\n";
    out << "{\"kind\":\"terminal\",\"process_trace_result\":" << result
        << ",\"close_trace_result\":" << close_result << ",\"total_events\":" << state.total_events
        << ",\"thread_events\":" << state.thread_events << ",\"ready_events\":" << state.ready_events
        << ",\"switch_events\":" << state.switch_events << ",\"selected_events\":" << state.events.size()
        << ",\"truncated\":" << (state.truncated ? "true" : "false");
    if (state.priority_context) out << ",\"selected_identities\":" << state.identities.size();
    out << ",\"property_errors\":[";
    bool first = true;
    for (const auto& error : state.errors) {
        if (!first) out << ',';
        out << "{\"error\":" << error.first << ",\"count\":" << error.second << '}';
        first = false;
    }
    out << "]}\n";
    out.close();
    return out && result == ERROR_SUCCESS && close_result == ERROR_SUCCESS && !state.truncated &&
           state.errors.empty() && header.ReservedFlags == 1 && header.PerfFreq.QuadPart > 0 ? 0 : 1;
}
