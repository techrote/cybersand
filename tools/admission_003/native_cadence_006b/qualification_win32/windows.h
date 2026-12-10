#pragma once

// Explicit Linux-only API-contract shim. This directory must never enter a
// production, GDExtension or real Windows compiler include path.
#include <cstdint>
using DWORD = std::uint32_t;
using BOOL = int;
using LONGLONG = std::int64_t;
struct QualificationWaitHandle;
using HANDLE = QualificationWaitHandle*;
struct LARGE_INTEGER { LONGLONG QuadPart; };
inline constexpr BOOL FALSE = 0;
inline constexpr DWORD TIMER_ALL_ACCESS = 0x001f0003U;
inline constexpr DWORD INFINITE = 0xffffffffU;
inline constexpr DWORD WAIT_OBJECT_0 = 0;
inline constexpr DWORD WAIT_FAILED = 0xffffffffU;
HANDLE CreateEventW(void*, BOOL, BOOL, const wchar_t*);
BOOL SetEvent(HANDLE);
DWORD GetLastError();
HANDLE CreateWaitableTimerExW(void*, const wchar_t*, DWORD, DWORD);
BOOL SetWaitableTimer(HANDLE, const LARGE_INTEGER*, long, void*, void*, BOOL);
DWORD WaitForSingleObject(HANDLE, DWORD);
DWORD WaitForMultipleObjects(DWORD, const HANDLE*, BOOL, DWORD);
BOOL CancelWaitableTimer(HANDLE);
BOOL CloseHandle(HANDLE);
