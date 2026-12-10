#pragma once

// Linux-only API-contract shim. This directory must never enter a production
// GDExtension or real Windows compiler include path. No kernel timing is modeled.
#include <cstdint>
using DWORD = std::uint32_t;
using BOOL = int;
struct QualificationOwnerHandle;
using HANDLE = QualificationOwnerHandle*;
struct LARGE_INTEGER { std::int64_t QuadPart; };
struct FILETIME { DWORD dwLowDateTime; DWORD dwHighDateTime; };
inline constexpr BOOL FALSE = 0;
inline constexpr BOOL TRUE = 1;
inline constexpr DWORD ERROR_INVALID_DATA = 13;
inline constexpr DWORD THREAD_QUERY_LIMITED_INFORMATION = 0x0800;
inline constexpr DWORD THREAD_SET_LIMITED_INFORMATION = 0x0400;
inline constexpr int THREAD_PRIORITY_NORMAL = 0;
inline constexpr int THREAD_PRIORITY_ABOVE_NORMAL = 1;
inline constexpr int THREAD_PRIORITY_ERROR_RETURN = 0x7fffffff;
inline constexpr DWORD NORMAL_PRIORITY_CLASS = 0x20;
inline constexpr DWORD BELOW_NORMAL_PRIORITY_CLASS = 0x4000;
inline constexpr DWORD ABOVE_NORMAL_PRIORITY_CLASS = 0x8000;
inline constexpr DWORD STILL_ACTIVE = 259;
HANDLE GetCurrentProcess();
HANDLE GetCurrentThread();
DWORD GetCurrentProcessId();
DWORD GetCurrentThreadId();
DWORD GetLastError();
BOOL DuplicateHandle(HANDLE, HANDLE, HANDLE, HANDLE*, DWORD, BOOL, DWORD);
DWORD GetProcessIdOfThread(HANDLE);
DWORD GetThreadId(HANDLE);
BOOL GetThreadTimes(HANDLE, FILETIME*, FILETIME*, FILETIME*, FILETIME*);
BOOL QueryPerformanceFrequency(LARGE_INTEGER*);
BOOL QueryPerformanceCounter(LARGE_INTEGER*);
int GetThreadPriority(HANDLE);
DWORD GetPriorityClass(HANDLE);
BOOL GetThreadPriorityBoost(HANDLE, BOOL*);
BOOL SetThreadPriority(HANDLE, int);
BOOL GetExitCodeThread(HANDLE, DWORD*);
BOOL CloseHandle(HANDLE);
