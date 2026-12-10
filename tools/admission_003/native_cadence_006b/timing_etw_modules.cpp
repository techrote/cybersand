// Read-only addendum for a retained ETL. No capture or scheduling API writes.
// cl /nologo /std:c++17 /O2 /EHsc timing_etw_modules.cpp /Fe:modules.exe
//    /link advapi32.lib tdh.lib
// modules.exe INPUT.etl OUTPUT.jsonl PID BEGIN_QPC END_QPC
// Named TDH properties only; no guessed payload offsets or symbol downloads.
#if !defined(_WIN32)
#error Windows ETW/TDH is required.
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
#include <cstring>
#include <cwchar>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <initializer_list>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <tuple>
#include <utility>
#include <vector>

namespace {
using u64 = std::uint64_t;
constexpr GUID kThread{0x3d6fa8d1,0xfe05,0x11d0,{0x9d,0xda,0x00,0xc0,0x4f,0xd7,0xba,0x7c}};
constexpr GUID kImage{0x2cb15d1d,0x5fc1,0x11d2,{0xab,0xe1,0x00,0xa0,0xc9,0x11,0xf5,0x18}};
constexpr GUID kPerf{0xce1dbfb4,0x137e,0x4da6,{0x87,0xb0,0x3f,0x59,0xaa,0x10,0x2c,0xbc}};
struct Schema { bool okay=false; std::set<std::wstring> properties; };
struct State {
    DWORD pid=0; u64 begin=0,end=0,total=0,selected=0,thread=0,image=0,sample=0,name=0;
    bool truncated=false; std::ofstream* out=nullptr;
    std::map<ULONG,u64> errors;
    std::map<std::pair<std::string,ULONG>,u64> optional_errors;
    std::map<std::tuple<unsigned,unsigned,unsigned>,Schema> schemas;
};
std::string json_quote(const std::string& input) {
    std::ostringstream out;out << '"';
    for (unsigned char ch:input) {
        if (ch=='"' || ch=='\\') out << '\\' << ch;
        else if (ch<32) out << "\\u" << std::hex << std::setw(4) << std::setfill('0') << unsigned(ch) << std::dec;
        else out << ch;
    }
    out << '"';return out.str();
}
const Schema& schema(EVENT_RECORD* event, unsigned provider, State& state) {
    const auto key=std::make_tuple(provider,event->EventHeader.EventDescriptor.Opcode,event->EventHeader.EventDescriptor.Version);
    const auto found=state.schemas.find(key);if(found!=state.schemas.end()) return found->second;
    Schema result;ULONG size=0;
    ULONG error=TdhGetEventInformation(event,0,nullptr,nullptr,&size);
    if(error==ERROR_INSUFFICIENT_BUFFER && size>=sizeof(TRACE_EVENT_INFO) && size<=1'048'576) {
        std::vector<unsigned char> bytes(size);
        auto* info=reinterpret_cast<TRACE_EVENT_INFO*>(bytes.data());
        error=TdhGetEventInformation(event,0,nullptr,info,&size);
        if(error==ERROR_SUCCESS) {
            const auto max_count=(size-FIELD_OFFSET(TRACE_EVENT_INFO,EventPropertyInfoArray))/sizeof(EVENT_PROPERTY_INFO);
            if(info->TopLevelPropertyCount>max_count) error=ERROR_BAD_LENGTH;
            else {
                for(ULONG i=0;i<info->TopLevelPropertyCount;++i) {
                    const ULONG offset=info->EventPropertyInfoArray[i].NameOffset;
                    if(offset>=size || offset%sizeof(wchar_t)) {error=ERROR_BAD_LENGTH;break;}
                    const auto* begin=reinterpret_cast<const wchar_t*>(bytes.data()+offset);
                    const auto count=(size-offset)/sizeof(wchar_t);
                    const auto* end=std::find(begin,begin+count,L'\0');
                    if(end==begin+count) {error=ERROR_BAD_LENGTH;break;}
                    result.properties.emplace(begin,end);
                }
                result.okay=error==ERROR_SUCCESS;
            }
        }
    } else if(error==ERROR_INSUFFICIENT_BUFFER) error=ERROR_BAD_LENGTH;
    if(!result.okay) ++state.errors[error];
    return state.schemas.emplace(key,std::move(result)).first->second;
}
void property_error(State& state,const wchar_t* name,ULONG error,bool required) {
    if(required)++state.errors[error];
    else {const std::wstring field(name);++state.optional_errors[{std::string(field.begin(),field.end()),error}];}
}
bool bytes_property(EVENT_RECORD* event,const wchar_t* name,std::vector<unsigned char>& bytes,State& state,bool required) {
    PROPERTY_DATA_DESCRIPTOR descriptor{};
    descriptor.PropertyName=reinterpret_cast<ULONGLONG>(name);descriptor.ArrayIndex=ULONG_MAX;
    ULONG size=0,error=TdhGetPropertySize(event,0,nullptr,1,&descriptor,&size);
    if(error==ERROR_SUCCESS && (size==0 || size>131'072)) error=ERROR_BAD_LENGTH;
    if(error==ERROR_SUCCESS) {
        bytes.resize(size);error=TdhGetProperty(event,0,nullptr,1,&descriptor,size,bytes.data());
    }
    if(error==ERROR_SUCCESS) return true;
    property_error(state,name,error,required);return false;
}
bool number_property(EVENT_RECORD* event,const wchar_t* name,u64& value,State& state,std::initializer_list<std::size_t> sizes,bool required=true) {
    std::vector<unsigned char> bytes;
    if(!bytes_property(event,name,bytes,state,required)) return false;
    if(std::find(sizes.begin(),sizes.end(),bytes.size())==sizes.end()) {property_error(state,name,ERROR_BAD_LENGTH,required);return false;}
    value=0;std::memcpy(&value,bytes.data(),bytes.size());return true;
}
bool string_property(EVENT_RECORD* event,const wchar_t* name,std::string& value,State& state,bool required=true) {
    std::vector<unsigned char> bytes;
    if(!bytes_property(event,name,bytes,state,required)) return false;
    if(bytes.size()%sizeof(wchar_t)) {property_error(state,name,ERROR_BAD_LENGTH,required);return false;}
    const auto* begin=reinterpret_cast<const wchar_t*>(bytes.data());
    const auto count=bytes.size()/sizeof(wchar_t);
    const auto* end=std::find(begin,begin+count,L'\0');
    if(end==begin+count || !std::all_of(end,begin+count,[](wchar_t ch){return ch==0;})) {
        property_error(state,name,ERROR_INVALID_DATA,required);return false;
    }
    if(end==begin) {value.clear();return true;}
    const int length=static_cast<int>(end-begin);
    const int needed=WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,begin,length,nullptr,0,nullptr,nullptr);
    if(needed<=0) {property_error(state,name,GetLastError(),required);return false;}
    value.resize(needed);
    if(WideCharToMultiByte(CP_UTF8,WC_ERR_INVALID_CHARS,begin,length,&value[0],needed,nullptr,nullptr)!=needed) {
        property_error(state,name,GetLastError(),required);return false;
    }
    return true;
}
bool selected(State& state) {
    if(state.selected>=1'000'000) {state.truncated=true;return false;}
    ++state.selected;return true;
}
void WINAPI callback(EVENT_RECORD* event) {
    auto& state=*static_cast<State*>(event->UserContext);++state.total;
    const unsigned opcode=event->EventHeader.EventDescriptor.Opcode;
    const unsigned version=event->EventHeader.EventDescriptor.Version;
    const u64 stamp=static_cast<u64>(event->EventHeader.TimeStamp.QuadPart);
    auto& out=*state.out;
    if(IsEqualGUID(event->EventHeader.ProviderId,kThread) && ((opcode>=1 && opcode<=4) || opcode==72)) {
        const bool named=opcode==72;const auto& info=schema(event,1,state);if(!info.okay)return;
        u64 pid=0,tid=0;
        if(!number_property(event,L"ProcessId",pid,state,{4}) ||
           !number_property(event,named?L"ThreadId":L"TThreadId",tid,state,{4}))return;
        if(named && pid!=state.pid)return;
        std::string name;
        const bool has_name=info.properties.count(L"ThreadName")!=0;
        if(named && !has_name) {++state.errors[ERROR_NOT_FOUND];return;}
        const bool observed_name=has_name && string_property(event,L"ThreadName",name,state,named);
        if(named && !observed_name)return;
        std::map<std::string,u64> numbers;
        if(!named && pid==state.pid) {
            for(const auto& field:std::vector<std::pair<const wchar_t*,const char*>>{
                {L"BasePriority","base_priority"},{L"PagePriority","page_priority"},
                {L"IoPriority","io_priority"},{L"ThreadFlags","thread_flags"},
                {L"StartAddr","start_address"},{L"Win32StartAddr","win32_start_address"}}) {
                if(!info.properties.count(field.first))continue;
                u64 value=0;
                const bool address=std::wstring(field.first).find(L"Addr")!=std::wstring::npos;
                if(!number_property(event,field.first,value,state,address?std::initializer_list<std::size_t>{4,8}:std::initializer_list<std::size_t>{1,4},false))continue;
                numbers[field.second]=value;
            }
        }
        if(!selected(state))return;
        if(named)++state.name;else ++state.thread;
        out << "{\"kind\":" << json_quote(named?"thread_name":"thread") << ",\"timestamp\":" << stamp
            << ",\"opcode\":" << opcode << ",\"version\":" << version << ",\"process_id\":" << pid << ",\"thread_id\":" << tid
            << ",\"thread_name\":" << (observed_name && pid==state.pid?json_quote(name):"null");
        for(const auto& field:numbers)out << "," << json_quote(field.first) << ':' << field.second;
        out << "}\n";return;
    }
    if(IsEqualGUID(event->EventHeader.ProviderId,kImage) && (opcode==10 || opcode==2 || opcode==3 || opcode==4)) {
        u64 pid=0,base=0,size=0;std::string path;
        if(!number_property(event,L"ProcessId",pid,state,{4}))return;
        if(pid!=state.pid && pid!=0 && pid!=4)return;
        if(!number_property(event,L"ImageBase",base,state,{4,8}) || !number_property(event,L"ImageSize",size,state,{4,8}) ||
           !string_property(event,L"FileName",path,state))return;
        if(!selected(state))return;++state.image;
        out << "{\"kind\":\"image\",\"timestamp\":" << stamp << ",\"opcode\":" << opcode << ",\"version\":" << version
            << ",\"process_id\":" << pid << ",\"base\":" << base << ",\"size\":" << size << ",\"path\":" << json_quote(path) << "}\n";return;
    }
    if(IsEqualGUID(event->EventHeader.ProviderId,kPerf) && opcode==46 && stamp>=state.begin && stamp<=state.end) {
        u64 tid=0,ip=0;
        if(!number_property(event,L"ThreadId",tid,state,{4}) || !number_property(event,L"InstructionPointer",ip,state,{4,8}))return;
        if(!selected(state))return;++state.sample;
        out << "{\"kind\":\"sample\",\"timestamp\":" << stamp << ",\"version\":" << version
            << ",\"thread_id\":" << tid << ",\"instruction_pointer\":" << ip
            << ",\"cpu\":" << unsigned(event->BufferContext.ProcessorNumber) << "}\n";
    }
}
ULONG WINAPI buffer(EVENT_TRACE_LOGFILEW* logfile) {return static_cast<State*>(logfile->Context)->truncated?FALSE:TRUE;}
bool decimal(const wchar_t* input,u64& value) {
    const std::wstring text(input);if(text.empty() || text.find_first_not_of(L"0123456789")!=std::wstring::npos)return false;
    wchar_t* end=nullptr;errno=0;value=std::wcstoull(input,&end,10);return errno==0 && end==input+text.size();
}
}
int wmain(int argc,wchar_t** argv) {
    if(argc!=6)return 2;State state;u64 pid=0;
    if(!decimal(argv[3],pid) || !pid || pid>0xffffffffULL || !decimal(argv[4],state.begin) ||
       !decimal(argv[5],state.end) || !state.begin || state.begin>=state.end)return 2;
    state.pid=static_cast<DWORD>(pid);
    EVENT_TRACE_LOGFILEW logfile{};logfile.LogFileName=argv[1];logfile.Context=&state;
    logfile.ProcessTraceMode=PROCESS_TRACE_MODE_EVENT_RECORD|PROCESS_TRACE_MODE_RAW_TIMESTAMP;
    logfile.EventRecordCallback=callback;logfile.BufferCallback=buffer;
    const TRACEHANDLE handle=OpenTraceW(&logfile);if(handle==INVALID_PROCESSTRACE_HANDLE)return 1;
    std::ofstream out{std::filesystem::path(argv[2])};if(!out){CloseTrace(handle);return 1;}state.out=&out;
    const auto header=logfile.LogfileHeader;
    out << "{\"kind\":\"header\",\"schema\":\"cybersand.006b.etw-modules.v1\",\"clock_type\":" << header.ReservedFlags
        << ",\"frequency\":" << header.PerfFreq.QuadPart << ",\"events_lost\":" << header.EventsLost << ",\"buffers_lost\":" << header.BuffersLost
        << ",\"processors\":" << header.NumberOfProcessors << ",\"target_pid\":" << state.pid
        << ",\"begin_qpc\":" << state.begin << ",\"end_qpc\":" << state.end << ",\"raw_timestamps\":true}\n";
    TRACEHANDLE handles[]{handle};const ULONG result=ProcessTrace(handles,1,nullptr,nullptr);const ULONG closed=CloseTrace(handle);
    out << "{\"kind\":\"terminal\",\"process_trace_result\":" << result << ",\"close_trace_result\":" << closed
        << ",\"total_events\":" << state.total << ",\"selected_records\":" << state.selected
        << ",\"thread_records\":" << state.thread << ",\"image_records\":" << state.image
        << ",\"sample_records\":" << state.sample << ",\"name_records\":" << state.name
        << ",\"truncated\":" << (state.truncated?"true":"false") << ",\"property_errors\":[";
    bool first=true;for(const auto& error:state.errors){if(!first)out<<',';out<<"{\"error\":"<<error.first<<",\"count\":"<<error.second<<'}';first=false;}
    out << "],\"optional_property_errors\":[";
    first=true;for(const auto& error:state.optional_errors){if(!first)out<<',';
        out<<"{\"property\":"<<json_quote(error.first.first)<<",\"error\":"<<error.first.second<<",\"count\":"<<error.second<<'}';first=false;}
    out << "]}\n";out.close();
    return out && result==ERROR_SUCCESS && closed==ERROR_SUCCESS && !state.truncated && state.errors.empty() &&
        header.ReservedFlags==1 && header.PerfFreq.QuadPart>0 && !header.EventsLost && !header.BuffersLost?0:1;
}
