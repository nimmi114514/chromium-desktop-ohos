#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif

#include "probe.h"

#include <errno.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#include <AbilityKit/native_child_process.h>
#include <accesstoken/ability_access_control.h>

enum { IPC_TIMEOUT_MS = 3000 };

typedef struct {
    char pong[4];
    int32_t pid;
    uint32_t uid;
    int32_t internet;
} Reply;

_Static_assert(sizeof(Reply) == 16, "Unexpected reply padding");

static int HasInternetPermission(void)
{
    return OH_AT_CheckSelfPermission("ohos.permission.INTERNET") ? 1 : 0;
}

static int64_t NowMs(void)
{
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        return -1;
    }
    return (int64_t)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

// Partial transfers and interrupted waits share one deadline for both directions.
static bool Transfer(int fd, short event, void *data, size_t size, int64_t deadline)
{
    struct pollfd pfd = { .fd = fd, .events = event };
    char *cursor = data;
    while (size > 0) {
        int64_t now = NowMs();
        if (now < 0 || now >= deadline) {
            return false;
        }
        int ready = poll(&pfd, 1, (int)(deadline - now));
        if (ready < 0 && errno == EINTR) {
            continue;
        }
        if (ready <= 0 || !(pfd.revents & event)) {
            return false;
        }
        ssize_t n = event == POLLIN ? recv(fd, cursor, size, MSG_DONTWAIT)
                                    : send(fd, cursor, size, MSG_DONTWAIT | MSG_NOSIGNAL);
        if (n < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) {
            continue;
        }
        if (n <= 0) {
            return false;
        }
        cursor += n;
        size -= (size_t)n;
    }
    return true;
}

__attribute__((visibility("default"))) void ProbeMain(NativeChildProcess_Args args)
{
    NativeChildProcess_Fd *node = args.fdList.head;
    if (node && !node->next && node->fd >= 0 && node->fdName && strcmp(node->fdName, "probe") == 0) {
        int64_t deadline = NowMs() + IPC_TIMEOUT_MS;
        char ping[4];
        if (Transfer(node->fd, POLLIN, ping, sizeof(ping), deadline) && memcmp(ping, "PING", 4) == 0) {
            Reply reply = { { 'P', 'O', 'N', 'G' }, getpid(), getuid(), HasInternetPermission() };
            Transfer(node->fd, POLLOUT, &reply, sizeof(reply), deadline);
        }
    }
    for (; node; node = node->next) {
        if (node->fd >= 0) {
            close(node->fd);
        }
    }
}

bool RunChildProbe(char *out, size_t capacity, bool isolated)
{
    if (!out || !capacity) {
        return false;
    }
    int supported = OH_Ability_IsNativeChildProcessSupported();
    int socketError = 0, config = -1, start = -1, plain = -1;
    int pong = -1, distinct = -1, match = -1, sameUid = -1;
    int uidConfig = -1, childInternet = -1;
    int32_t childPid = -1;
    int fds[2];
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, fds) != 0) {
        socketError = errno;
        goto report;
    }
    Ability_ChildProcessConfigs *configs = OH_Ability_CreateChildProcessConfigs();
    if (!configs) {
        config = -2;
    } else {
        config = OH_Ability_ChildProcessConfigs_SetIsolationMode(
            configs, isolated ? NCP_ISOLATION_MODE_ISOLATED : NCP_ISOLATION_MODE_NORMAL);
        if (isolated && config == NCP_NO_ERROR) {
            uidConfig = OH_Ability_ChildProcessConfigs_SetIsolationUid(configs, true);
        }
        if (config == NCP_NO_ERROR && (!isolated || uidConfig == NCP_NO_ERROR)) {
            NativeChildProcess_Fd node = { .fdName = "probe", .fd = fds[1] };
            NativeChildProcess_Args args = { .entryParams = "probe", .fdList = { .head = &node } };
            // Record the actual API decision even if the capability query returned false.
            start = OH_Ability_StartNativeChildProcessWithConfigs(
                "libchildprobe.so:ProbeMain", args, configs, &childPid);
            // Compare with the adapter's other public entry only on refusal.
            if (!isolated && (start == NCP_ERR_NOT_SUPPORTED || start == NCP_ERR_MULTI_PROCESS_DISABLED)) {
                NativeChildProcess_Options options = { .isolationMode = NCP_ISOLATION_MODE_NORMAL };
                plain = OH_Ability_StartNativeChildProcess("libchildprobe.so:ProbeMain", args, options, &childPid);
            }
        }
        OH_Ability_DestroyChildProcessConfigs(configs);
    }
    close(fds[1]);
    if (start == NCP_NO_ERROR || plain == NCP_NO_ERROR) {
        int64_t deadline = NowMs() + IPC_TIMEOUT_MS;
        char ping[4] = { 'P', 'I', 'N', 'G' };
        Reply reply;
        pong = Transfer(fds[0], POLLOUT, ping, sizeof(ping), deadline) &&
               Transfer(fds[0], POLLIN, &reply, sizeof(reply), deadline) &&
               memcmp(reply.pong, "PONG", 4) == 0;
        if (pong) {
            distinct = reply.pid > 0 && reply.pid != getpid();
            match = reply.pid > 0 && reply.pid == childPid;
            sameUid = reply.uid == getuid();
            childInternet = reply.internet;
        }
    }
    close(fds[0]);
report:
    snprintf(out, capacity,
             "isolated=%d supported=%d socket=%d config=%d uidConfig=%d start=%d plain=%d "
             "pong=%d pidDistinct=%d pidMatch=%d uidSame=%d parentInternet=%d childInternet=%d",
             isolated, supported, socketError, config, uidConfig, start, plain, pong, distinct, match,
             sameUid, HasInternetPermission(), childInternet);
    return start == NCP_NO_ERROR || plain == NCP_NO_ERROR;
}
