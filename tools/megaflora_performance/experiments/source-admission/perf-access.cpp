#include <linux/perf_event.h>
#include <sys/syscall.h>
#include <unistd.h>
#include <cerrno>
#include <cstring>
#include <iostream>
int main() {
    perf_event_attr event{};
    event.type = PERF_TYPE_HARDWARE;
    event.size = sizeof(event);
    event.config = PERF_COUNT_HW_CPU_CYCLES;
    event.disabled = 1;
    event.exclude_kernel = 1;
    event.exclude_hv = 1;
    const auto fd = syscall(SYS_perf_event_open, &event, 0, -1, -1, 0);
    if (fd < 0) {
        std::cout << "user-space cycles counter unavailable errno=" << errno
            << " message=" << std::strerror(errno) << '\n';
        return 0;
    }
    std::cout << "user-space cycles counter available\n";
    close(static_cast<int>(fd));
}
