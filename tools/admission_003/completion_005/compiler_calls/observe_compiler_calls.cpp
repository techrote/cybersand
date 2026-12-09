// Isolated owned-process diagnostic. Hardware breakpoints observe the original
// system D3DCompile entry/return. No instruction, compiler, or engine is replaced.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>
#pragma comment(lib,"bcrypt.lib")
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <cwctype>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <map>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace fs = std::filesystem;
struct Thread { HANDLE handle = nullptr; bool active = false; uint64_t index = 0, start = 0, user = 0, kernel = 0, process_user = 0, process_kernel = 0, pause = 0; DWORD64 return_address = 0; };
static LARGE_INTEGER frequency;
static std::ofstream journal;
static uint64_t counter = 0, retained_bytes = 0, paused_ticks = 0;
static DWORD64 compiler_entry = 0, compiler_base = 0;
static bool compiler_seen = false;
static DWORD child_pid = 0;
static HANDLE process_handle = nullptr;
static std::map<DWORD, Thread> threads;
static fs::path output;
static std::wstring compiler_path;
static uint64_t tick() { LARGE_INTEGER value; if (!QueryPerformanceCounter(&value)) throw std::runtime_error("QPC failed"); return static_cast<uint64_t>(value.QuadPart); }
static double seconds(uint64_t delta) { return static_cast<double>(delta) / static_cast<double>(frequency.QuadPart); }
static std::wstring environment(const wchar_t *key) { DWORD n = GetEnvironmentVariableW(key, nullptr, 0); if (!n || n > 32768) throw std::runtime_error("Missing bounded observer environment"); std::wstring value(n, L'\0'); if (!GetEnvironmentVariableW(key, value.data(), n)) throw std::runtime_error("Environment read failed"); value.resize(n-1); return value; }
static std::string narrow(const std::wstring &value) { if (value.empty()) return {}; int n=WideCharToMultiByte(CP_UTF8,0,value.data(),static_cast<int>(value.size()),nullptr,0,nullptr,nullptr); if (n<=0) throw std::runtime_error("UTF8 conversion failed"); std::string result(n,'\0'); WideCharToMultiByte(CP_UTF8,0,value.data(),static_cast<int>(value.size()),result.data(),n,nullptr,nullptr); return result; }
static std::string quote(const std::string &value) { std::ostringstream s;s<<'"';for (unsigned char c:value) { if(c=='"'||c=='\\') s<<'\\'<<c; else if(c<' ') {s<<"\\u"<<std::hex<<std::setw(4)<<std::setfill('0')<<static_cast<int>(c)<<std::dec;} else s<<c;}s<<'"';return s.str(); }
static std::string sha256(const std::vector<char> &raw) { BCRYPT_ALG_HANDLE algorithm=nullptr; if(BCryptOpenAlgorithmProvider(&algorithm,BCRYPT_SHA256_ALGORITHM,nullptr,0)<0)throw std::runtime_error("SHA256 provider unavailable"); UCHAR digest[32]{};NTSTATUS status=BCryptHash(algorithm,nullptr,0,reinterpret_cast<PUCHAR>(const_cast<char*>(raw.data())),static_cast<ULONG>(raw.size()),digest,32);BCryptCloseAlgorithmProvider(algorithm,0);if(status<0)throw std::runtime_error("Actual compiler input hashing failed");std::ostringstream out;for(UCHAR c:digest)out<<std::hex<<std::setw(2)<<std::setfill('0')<<static_cast<unsigned>(c);return out.str(); }
static std::wstring command_quote(const std::wstring &value) { std::wstring result=L"\""; size_t slashes=0; for(wchar_t c:value) { if(c==L'\\') {slashes++;continue;} if(c==L'"') {result.append(slashes*2+1,L'\\');result.push_back(c);} else {result.append(slashes,L'\\');result.push_back(c);} slashes=0;}result.append(slashes*2,L'\\');result.push_back(L'"');return result; }
static std::wstring lower(std::wstring value) { std::transform(value.begin(),value.end(),value.begin(),[](wchar_t c){return static_cast<wchar_t>(towlower(c));});return value; }
static std::wstring final_path(HANDLE file) { DWORD n=GetFinalPathNameByHandleW(file,nullptr,0,FILE_NAME_NORMALIZED);if(!n||n>32768)throw std::runtime_error("Loaded module path unavailable");std::wstring value(n,L'\0');DWORD got=GetFinalPathNameByHandleW(file,value.data(),n,FILE_NAME_NORMALIZED);if(!got||got>=n)throw std::runtime_error("Loaded module path changed");value.resize(got);if(value.rfind(L"\\\\?\\",0)==0)value.erase(0,4);return value; }
static std::vector<char> read_memory(DWORD64 address, size_t count) { if(!address||count>16*1024*1024)throw std::runtime_error("Remote read outside diagnostic bounds");std::vector<char> value(count);SIZE_T read=0;if(!ReadProcessMemory(process_handle,reinterpret_cast<void*>(address),value.data(),count,&read)||read!=count)throw std::runtime_error("Exact owned-process read failed");return value; }
template<class T> static T scalar(DWORD64 address) { auto raw=read_memory(address,sizeof(T));T value;memcpy(&value,raw.data(),sizeof(T));return value; }
static std::string remote_string(DWORD64 address) { if(!address)return {};std::string value;for(size_t i=0;i<256;i++){char c=scalar<char>(address+i);if(!c)return value;value.push_back(c);}throw std::runtime_error("Remote string exceeded diagnostic bound"); }
static uint64_t filetime(FILETIME value) { ULARGE_INTEGER out;out.LowPart=value.dwLowDateTime;out.HighPart=value.dwHighDateTime;return out.QuadPart; }
static void cpu(HANDLE handle,bool thread,uint64_t &user,uint64_t &kernel) { FILETIME created,exited,k,u;BOOL ok=thread?GetThreadTimes(handle,&created,&exited,&k,&u):GetProcessTimes(handle,&created,&exited,&k,&u);if(!ok)throw std::runtime_error("CPU observation failed");user=filetime(u);kernel=filetime(k); }
static CONTEXT context(HANDLE handle) { CONTEXT c{};c.ContextFlags=CONTEXT_CONTROL|CONTEXT_INTEGER|CONTEXT_DEBUG_REGISTERS;if(!GetThreadContext(handle,&c))throw std::runtime_error("Owned thread context unavailable");return c; }
static void arm(Thread &thread,bool resume=false) { CONTEXT c=context(thread.handle);c.Dr0=compiler_entry;c.Dr1=thread.active?thread.return_address:0;c.Dr2=0;c.Dr3=0;c.Dr6=0;c.Dr7=compiler_entry?(thread.active?0x405:0x401):0x400;if(resume)c.EFlags|=0x10000;c.ContextFlags=CONTEXT_CONTROL|CONTEXT_DEBUG_REGISTERS;if(!SetThreadContext(thread.handle,&c))throw std::runtime_error("Hardware breakpoint arm failed"); }
static void add_thread(DWORD id) { if(threads.count(id))throw std::runtime_error("Duplicate live thread");Thread thread;thread.handle=OpenThread(THREAD_GET_CONTEXT|THREAD_SET_CONTEXT|THREAD_QUERY_INFORMATION,FALSE,id);if(!thread.handle)throw std::runtime_error("Owned thread could not be opened");CONTEXT c=context(thread.handle);if(c.Dr0||c.Dr1||c.Dr2||c.Dr3||(c.Dr7&0xff))throw std::runtime_error("Unexpected pre-existing debug-register owner");threads[id]=thread;if(compiler_entry)arm(threads[id]); }
static void begin_call(DWORD id,CONTEXT &c,uint64_t at) { auto &thread=threads.at(id);if(thread.active||counter>=256)throw std::runtime_error("Nested or excessive compiler calls");size_t count=static_cast<size_t>(c.Rdx);if(!count||count>16*1024*1024||retained_bytes+count>64*1024*1024)throw std::runtime_error("Compiler input exceeds retained bounds");auto raw=read_memory(c.Rcx,count);std::string input_sha256=sha256(raw);retained_bytes+=count;std::ostringstream name;name<<"call-"<<std::setw(3)<<std::setfill('0')<<counter<<".hlsl";fs::path path=output/name.str();std::ofstream input(path,std::ios::binary);input.write(raw.data(),static_cast<std::streamsize>(raw.size()));input.close();if(!input)throw std::runtime_error("Compiler input retention failed");std::string entry=remote_string(scalar<DWORD64>(c.Rsp+48));std::string profile=remote_string(scalar<DWORD64>(c.Rsp+56));UINT flags=scalar<UINT>(c.Rsp+64);UINT flags2=scalar<UINT>(c.Rsp+72);std::string source_name=remote_string(c.R8);std::ostringstream macros;macros<<'[';if(c.R9){for(unsigned i=0;i<32;i++){DWORD64 name_pointer=scalar<DWORD64>(c.R9+i*16);if(!name_pointer)break;if(i)macros<<',';macros<<"{\"name\":"<<quote(remote_string(name_pointer))<<",\"definition\":"<<quote(remote_string(scalar<DWORD64>(c.R9+i*16+8)))<<'}';if(i==31)throw std::runtime_error("Macro population exceeds bound");}}macros<<']';thread.active=true;thread.index=counter++;thread.return_address=scalar<DWORD64>(c.Rsp);if(!thread.return_address)throw std::runtime_error("Missing compiler return address");cpu(thread.handle,true,thread.user,thread.kernel);cpu(process_handle,false,thread.process_user,thread.process_kernel);thread.start=tick();thread.pause=paused_ticks+(thread.start-at);journal<<"{\"event\":\"compile_begin\",\"index\":"<<thread.index<<",\"thread\":"<<id<<",\"input\":"<<quote(name.str())<<",\"input_bytes\":"<<count<<",\"input_sha256\":"<<quote(input_sha256)<<",\"entry\":"<<quote(entry)<<",\"profile\":"<<quote(profile)<<",\"source_name\":"<<quote(source_name)<<",\"flags\":"<<flags<<",\"flags2\":"<<flags2<<",\"macros\":"<<macros.str()<<",\"qpc\":"<<thread.start<<"}\n";journal.flush();arm(thread,true); }
static void end_call(DWORD id,CONTEXT &c,uint64_t at) { auto &thread=threads.at(id);uint64_t user,kernel,pu,pk;cpu(thread.handle,true,user,kernel);cpu(process_handle,false,pu,pk);journal<<std::setprecision(12)<<"{\"event\":\"compile_end\",\"index\":"<<thread.index<<",\"thread\":"<<id<<",\"qpc\":"<<at<<",\"hresult\":"<<static_cast<uint32_t>(c.Rax)<<",\"wall_seconds\":"<<seconds(at-thread.start)<<",\"compiler_thread_user_seconds\":"<<static_cast<double>(user-thread.user)/1e7<<",\"compiler_thread_kernel_seconds\":"<<static_cast<double>(kernel-thread.kernel)/1e7<<",\"process_user_seconds\":"<<static_cast<double>(pu-thread.process_user)/1e7<<",\"process_kernel_seconds\":"<<static_cast<double>(pk-thread.process_kernel)/1e7<<",\"observed_debug_event_handler_seconds\":"<<seconds(paused_ticks-thread.pause)<<"}\n";journal.flush();thread.active=false;thread.return_address=0;arm(thread,true); }
// Failure cleanup is independently bounded and joins the actual owned child.
// Windows debug exit events must be continued before its process handle signals.
static void cleanup(PROCESS_INFORMATION &pi,DEBUG_EVENT &event,bool pending) {
 if(!pi.hProcess)return;
 ULONGLONG start=GetTickCount64();DWORD code=STILL_ACTIVE;GetExitCodeProcess(pi.hProcess,&code);
 bool requested=code!=STILL_ACTIVE||TerminateProcess(pi.hProcess,127)!=FALSE;
 bool continued=true,exit_seen=false;
 if(pending){exit_seen=event.dwDebugEventCode==EXIT_PROCESS_DEBUG_EVENT;continued=ContinueDebugEvent(event.dwProcessId,event.dwThreadId,DBG_CONTINUE)!=FALSE;}
 while(!exit_seen&&GetTickCount64()-start<5000&&WaitForSingleObject(pi.hProcess,0)!=WAIT_OBJECT_0) {
  DEBUG_EVENT next{};
  if(!WaitForDebugEvent(&next,50))continue;
  if(next.dwDebugEventCode==LOAD_DLL_DEBUG_EVENT&&next.u.LoadDll.hFile)CloseHandle(next.u.LoadDll.hFile);
  if(next.dwDebugEventCode==CREATE_PROCESS_DEBUG_EVENT&&next.u.CreateProcessInfo.hFile)CloseHandle(next.u.CreateProcessInfo.hFile);
  if(next.dwDebugEventCode==EXIT_PROCESS_DEBUG_EVENT&&next.dwProcessId==pi.dwProcessId)exit_seen=true;
  continued=ContinueDebugEvent(next.dwProcessId,next.dwThreadId,DBG_CONTINUE)!=FALSE&&continued;
 }
 bool joined=WaitForSingleObject(pi.hProcess,1000)==WAIT_OBJECT_0;GetExitCodeProcess(pi.hProcess,&code);
 if(journal){journal<<"{\"event\":\"cleanup\",\"termination_requested\":"<<(requested?"true":"false")<<",\"exit_event_observed\":"<<(exit_seen?"true":"false")<<",\"events_continued\":"<<(continued?"true":"false")<<",\"process_joined\":"<<(joined?"true":"false")<<",\"exit_code\":"<<code<<",\"milliseconds\":"<<(GetTickCount64()-start)<<"}\n";journal.flush();}
 for(auto &item:threads)CloseHandle(item.second.handle);threads.clear();
 CloseHandle(pi.hThread);CloseHandle(pi.hProcess);pi.hThread=nullptr;pi.hProcess=nullptr;
}
int wmain(int argc,wchar_t **argv) {
 PROCESS_INFORMATION pi{};DEBUG_EVENT event{};bool pending=false;bool natural=false;DWORD child_exit=127;uint64_t began=0;
 try {
  if(!QueryPerformanceFrequency(&frequency)||frequency.QuadPart<=0)throw std::runtime_error("QPC frequency unavailable");output=fs::path(environment(L"C005_COMPILER_EVENT_OUTPUT"));if(fs::exists(output))throw std::runtime_error("Observer destination already exists");fs::create_directories(output);journal.open(output/L"events.jsonl",std::ios::binary);if(!journal)throw std::runtime_error("Observer journal unavailable");if(environment(L"_NO_DEBUG_HEAP")!=L"1")throw std::runtime_error("Standard heap diagnostic policy missing");compiler_path=environment(L"C005_SYSTEM_COMPILER");std::wstring engine=environment(L"C005_OBSERVED_EXECUTABLE");unsigned long timeout=std::stoul(environment(L"C005_OBSERVER_WATCHDOG_SECONDS"));if(timeout==0||timeout>1200)throw std::runtime_error("Original watchdog outside bound");std::wstring command=command_quote(engine);for(int i=1;i<argc;i++)command+=L" "+command_quote(argv[i]);STARTUPINFOW si{};si.cb=sizeof(si);si.dwFlags=STARTF_USESTDHANDLES;si.hStdOutput=GetStdHandle(STD_OUTPUT_HANDLE);si.hStdError=GetStdHandle(STD_ERROR_HANDLE);si.hStdInput=GetStdHandle(STD_INPUT_HANDLE);began=tick();if(!CreateProcessW(engine.c_str(),command.data(),nullptr,nullptr,TRUE,DEBUG_ONLY_THIS_PROCESS|CREATE_UNICODE_ENVIRONMENT,nullptr,nullptr,&si,&pi))throw std::runtime_error("Owned debug process creation failed");process_handle=pi.hProcess;child_pid=pi.dwProcessId;if(!DebugSetProcessKillOnExit(TRUE))throw std::runtime_error("Owned debugger kill-on-exit could not be established");journal<<"{\"event\":\"process_begin\",\"pid\":"<<child_pid<<",\"qpc\":"<<began<<",\"qpc_frequency\":"<<frequency.QuadPart<<",\"executable\":"<<quote(narrow(engine))<<",\"debug_heap_policy\":\"_NO_DEBUG_HEAP=1\",\"watchdog_seconds\":"<<timeout<<",\"scope\":\"Hardware execution breakpoints in owned child; no code-byte writes; diagnostic not admission\"}\n";journal.flush();bool initial_break=false;
  while(!natural) {
   if(seconds(tick()-began)>timeout)throw std::runtime_error("Original process watchdog reached");
   if(!WaitForDebugEvent(&event,50)){if(GetLastError()==ERROR_SEM_TIMEOUT)continue;throw std::runtime_error("Debug event wait failed");}
   pending=true;uint64_t at=tick();if(event.dwProcessId!=child_pid)throw std::runtime_error("Unexpected foreign process event");DWORD status=DBG_CONTINUE;
   switch(event.dwDebugEventCode) {
    case CREATE_PROCESS_DEBUG_EVENT: add_thread(event.dwThreadId);if(event.u.CreateProcessInfo.hFile)CloseHandle(event.u.CreateProcessInfo.hFile);break;
    case CREATE_THREAD_DEBUG_EVENT: add_thread(event.dwThreadId);break;
    case EXIT_THREAD_DEBUG_EVENT: {auto found=threads.find(event.dwThreadId);if(found!=threads.end()){if(found->second.active)throw std::runtime_error("Compiler thread exited before return");CloseHandle(found->second.handle);threads.erase(found);}break;}
    case LOAD_DLL_DEBUG_EVENT: {HANDLE file=event.u.LoadDll.hFile;if(file){std::wstring path=final_path(file);CloseHandle(file);if(lower(path).find(L"d3dcompiler_47.dll")!=std::wstring::npos){if(compiler_seen||lower(path)!=lower(compiler_path))throw std::runtime_error("Unexpected or duplicate actual compiler module");HMODULE local=LoadLibraryExW(path.c_str(),nullptr,DONT_RESOLVE_DLL_REFERENCES);if(!local)throw std::runtime_error("Exact compiler export mapping failed");auto entry=GetProcAddress(local,"D3DCompile");if(!entry){FreeLibrary(local);throw std::runtime_error("Actual compiler export unavailable");}DWORD64 rva=reinterpret_cast<DWORD64>(entry)-reinterpret_cast<DWORD64>(local);if(rva>16*1024*1024){FreeLibrary(local);throw std::runtime_error("Forwarded/out-of-range compiler export");}FreeLibrary(local);compiler_seen=true;compiler_base=reinterpret_cast<DWORD64>(event.u.LoadDll.lpBaseOfDll);compiler_entry=compiler_base+rva;journal<<"{\"event\":\"compiler_loaded\",\"path\":"<<quote(narrow(path))<<",\"entry_rva\":"<<rva<<",\"qpc\":"<<at<<"}\n";journal.flush();for(auto &item:threads)arm(item.second);}}break;}
    case UNLOAD_DLL_DEBUG_EVENT: if(compiler_entry&&reinterpret_cast<DWORD64>(event.u.UnloadDll.lpBaseOfDll)==compiler_base){bool active=false;for(const auto &item:threads)active|=item.second.active;if(active)throw std::runtime_error("Compiler unloaded inside active call");compiler_entry=0;compiler_base=0;for(auto &item:threads)arm(item.second);journal<<"{\"event\":\"compiler_unloaded\",\"qpc\":"<<at<<"}\n";journal.flush();}break;
    case EXCEPTION_DEBUG_EVENT: {DWORD code=event.u.Exception.ExceptionRecord.ExceptionCode;if(code==EXCEPTION_SINGLE_STEP&&threads.count(event.dwThreadId)){CONTEXT c=context(threads.at(event.dwThreadId).handle);auto &thread=threads.at(event.dwThreadId);if((c.Dr6&1)&&c.Rip==compiler_entry){begin_call(event.dwThreadId,c,at);}else if((c.Dr6&2)&&thread.active&&c.Rip==thread.return_address){end_call(event.dwThreadId,c,at);}else status=DBG_EXCEPTION_NOT_HANDLED;}else if(code==EXCEPTION_BREAKPOINT&&!initial_break){initial_break=true;}else status=DBG_EXCEPTION_NOT_HANDLED;break;}
    case EXIT_PROCESS_DEBUG_EVENT: child_exit=event.u.ExitProcess.dwExitCode;natural=true;break;
    default:break;
   }
   paused_ticks+=tick()-at;if(!ContinueDebugEvent(event.dwProcessId,event.dwThreadId,status))throw std::runtime_error("Debug event continuation failed");pending=false;
  }
  if(WaitForSingleObject(pi.hProcess,5000)!=WAIT_OBJECT_0)throw std::runtime_error("Natural process did not signal after exit event continuation");
  for(auto &item:threads)if(item.second.active)throw std::runtime_error("Incomplete compiler call at natural process exit");
  journal<<std::setprecision(12)<<"{\"event\":\"process_end\",\"pid\":"<<child_pid<<",\"natural_exit\":true,\"exit_code\":"<<child_exit<<",\"compiler_calls\":"<<counter<<",\"retained_input_bytes\":"<<retained_bytes<<",\"wall_seconds\":"<<seconds(tick()-began)<<",\"debug_event_handler_seconds\":"<<seconds(paused_ticks)<<"}\n";journal.flush();for(auto &item:threads)CloseHandle(item.second.handle);CloseHandle(pi.hThread);CloseHandle(pi.hProcess);return static_cast<int>(child_exit);
 } catch(const std::exception &error) {if(journal){journal<<"{\"event\":\"observer_failure\",\"reason\":"<<quote(error.what())<<"}\n";journal.flush();}std::cerr<<"C005_COMPILER_OBSERVER_FAILED "<<error.what()<<"\n";cleanup(pi,event,pending);return 127;}
}
