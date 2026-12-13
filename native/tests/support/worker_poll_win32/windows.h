#pragma once

// Test-only Win32 boundary. The production wait header is compiled unchanged on
// Linux; these declarations are never on a GDExtension or Windows include path.
#include <cstdint>

using DWORD = std::uint32_t;
using BOOL = int;
using LONGLONG = std::int64_t;
struct FakeWorkerPollTimer;
using HANDLE = FakeWorkerPollTimer*;
struct LARGE_INTEGER { LONGLONG QuadPart; };
inline constexpr BOOL FALSE = 0;
inline constexpr DWORD TIMER_ALL_ACCESS = 0x001f0003U;
inline constexpr DWORD INFINITE = 0xffffffffU;
inline constexpr DWORD WAIT_OBJECT_0 = 0;
inline constexpr DWORD WAIT_FAILED = 0xffffffffU;

HANDLE CreateWaitableTimerExW(void*, const wchar_t*, DWORD, DWORD);
BOOL SetWaitableTimer(HANDLE, const LARGE_INTEGER*, long, void*, void*, BOOL);
DWORD WaitForSingleObject(HANDLE, DWORD);
BOOL CloseHandle(HANDLE);
