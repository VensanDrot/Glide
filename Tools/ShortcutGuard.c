// Own the two temporary symbolic shortcut changes outside the UI process.
// stdin is a private lifecycle pipe, never a device or a keyboard stream.
#include <CoreGraphics/CoreGraphics.h>
#include <stdint.h>
#include <stdbool.h>
#include <dlfcn.h>
#include <unistd.h>
#include <signal.h>
#include <errno.h>
#include <poll.h>
#include <string.h>

static bool (*enabled)(int32_t);
static int32_t (*setEnabled)(int32_t, bool);
static int32_t (*binding)(int32_t, uint16_t *, uint16_t *, uint32_t *);
static bool matches(int32_t id) {
    uint16_t c = 0, key = 0;
    uint32_t flags = 0;
    return binding(id, &c, &key, &flags) == 0 && key == 48 &&
           flags == (kCGEventFlagMaskCommand | (id == 2 ? kCGEventFlagMaskShift : 0));
}

static bool claim(unsigned *changed) {
    for (int id=1; id<=2; ++id) {
        if (!matches(id)) return false;
        if (!enabled(id)) continue;
        *changed |= 1u << id;
        if (setEnabled(id, false) != 0 || enabled(id)) return false;
    }
    return true;
}

static volatile sig_atomic_t stopping;
static void stop(int sig) { stopping = 1; }

int main(int argc, char **argv) {
    if (argc != 2 || strcmp(argv[1], "--guard") != 0 || isatty(0)) return 1;
    signal(SIGPIPE, SIG_IGN);
    struct sigaction action = {0};
    action.sa_handler = stop;
    sigaction(SIGTERM, &action, NULL);
    sigaction(SIGINT, &action, NULL);
    sigaction(SIGHUP, &action, NULL);
    (void)CGMainDisplayID();
    enabled = dlsym(RTLD_DEFAULT, "CGSIsSymbolicHotKeyEnabled");
    setEnabled = dlsym(RTLD_DEFAULT, "CGSSetSymbolicHotKeyEnabled");
    binding = dlsym(RTLD_DEFAULT, "CGSGetSymbolicHotKeyValue");
    if (!enabled || !setEnabled || !binding) return 2;
    unsigned changed = 0;
    int result = 0;
    while (!stopping) {
        struct pollfd fd = {.fd=STDIN_FILENO, .events=POLLIN};
        if (poll(&fd, 1, -1) < 0) {
            if (errno == EINTR) continue;
            break;
        }
        char cmd;
        if (read(STDIN_FILENO,&cmd,1) != 1 || cmd != 'C') break;
        if (!claim(&changed) || write(STDOUT_FILENO,"Y",1) != 1) { result = 3; break; }
    }
    for (int id=1; id<=2; ++id) {
        if ((changed & (1u << id)) && matches(id) && !enabled(id)) {
            if (setEnabled(id,true) != 0 || !enabled(id)) result = 4;
        }
    }
    return result;
}
