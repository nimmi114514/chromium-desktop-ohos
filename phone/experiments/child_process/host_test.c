// Linux host test only. Use the SDK declarations, mock only the process manager.
#ifdef __OHOS__
#error Do not package this test in an OHOS app
#endif

#include "probe.h"

#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
#include <AbilityKit/native_child_process.h>

extern void ProbeMain(NativeChildProcess_Args args);

enum Scenario { UNSUPPORTED, DISABLED, SUCCESS, BAD_NAME, WRONG_PID, TIMEOUT, PLAIN_SUCCESS };
static enum Scenario scenario;
static int child, calls;
static struct Ability_ChildProcessConfigs { bool active; } config;

bool OH_Ability_IsNativeChildProcessSupported(void)
{
    return scenario >= SUCCESS;
}

Ability_ChildProcessConfigs *OH_Ability_CreateChildProcessConfigs(void)
{
    assert(!config.active);
    config.active = true;
    return &config;
}

Ability_NativeChildProcess_ErrCode OH_Ability_DestroyChildProcessConfigs(Ability_ChildProcessConfigs *c)
{
    assert(c == &config && c->active);
    c->active = false;
    return NCP_NO_ERROR;
}

Ability_NativeChildProcess_ErrCode OH_Ability_ChildProcessConfigs_SetIsolationMode(
    Ability_ChildProcessConfigs *c, NativeChildProcess_IsolationMode mode)
{
    assert(c->active && mode == NCP_ISOLATION_MODE_NORMAL);
    return NCP_NO_ERROR;
}

static int Launch(const char *entry, NativeChildProcess_Args args, int32_t *pid)
{
    assert(!strcmp(entry, "libchildprobe.so:ProbeMain"));
    assert(!strcmp(args.fdList.head->fdName, "probe"));
    child = fork();
    assert(child >= 0);
    if (!child) {
        if (scenario == BAD_NAME) {
            args.fdList.head->fdName = "wrong";
        }
        if (scenario == TIMEOUT) {
            sleep(4);
        }
        ProbeMain(args);
        _exit(0);
    }
    *pid = scenario == WRONG_PID ? getpid() : child;
    return NCP_NO_ERROR;
}

Ability_NativeChildProcess_ErrCode OH_Ability_StartNativeChildProcessWithConfigs(
    const char *entry, NativeChildProcess_Args args, Ability_ChildProcessConfigs *c, int32_t *pid)
{
    ++calls;
    assert(c->active && calls == 1);
    if (scenario == UNSUPPORTED || scenario == PLAIN_SUCCESS) {
        return NCP_ERR_NOT_SUPPORTED;
    }
    return scenario == DISABLED ? NCP_ERR_MULTI_PROCESS_DISABLED : Launch(entry, args, pid);
}

Ability_NativeChildProcess_ErrCode OH_Ability_StartNativeChildProcess(
    const char *entry, NativeChildProcess_Args args, NativeChildProcess_Options options, int32_t *pid)
{
    ++calls;
    assert(options.isolationMode == NCP_ISOLATION_MODE_NORMAL && calls == 2);
    if (scenario == PLAIN_SUCCESS) {
        return Launch(entry, args, pid);
    }
    assert(scenario == UNSUPPORTED || scenario == DISABLED);
    return scenario == UNSUPPORTED ? NCP_ERR_NOT_SUPPORTED : NCP_ERR_MULTI_PROCESS_DISABLED;
}

int main(void)
{
    const char *expected[] = {
        "start=801 plain=801 pong=-1",
        "start=16010004 plain=16010004 pong=-1",
        "start=0 plain=-1 pong=1 pidDistinct=1 pidMatch=1 uidSame=1",
        "start=0 plain=-1 pong=0",
        "start=0 plain=-1 pong=1 pidDistinct=1 pidMatch=0",
        "start=0 plain=-1 pong=0",
        "start=801 plain=0 pong=1 pidDistinct=1 pidMatch=1",
    };
    for (scenario = UNSUPPORTED; scenario <= PLAIN_SUCCESS; ++scenario) {
        child = calls = 0;
        char report[256];
        bool started = RunChildProbe(report, sizeof(report));
        puts(report);
        assert(started == (scenario >= SUCCESS));
        assert(!config.active && strstr(report, expected[scenario]));
        if (child > 0) {
            int status;
            assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
        }
    }
}
