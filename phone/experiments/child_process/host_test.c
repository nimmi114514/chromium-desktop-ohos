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
#include <accesstoken/ability_access_control.h>

extern void ProbeMain(NativeChildProcess_Args args);

enum Scenario { UNSUPPORTED, DISABLED, SUCCESS, BAD_NAME, WRONG_PID, TIMEOUT, PLAIN_SUCCESS,
                MODE_REJECTED, UID_REJECTED };
static enum Scenario scenario;
static int child, calls;
static bool isolated, uidRequested;
static struct Ability_ChildProcessConfigs { bool active; } config;

bool OH_AT_CheckSelfPermission(const char *permission)
{
    assert(!strcmp(permission, "ohos.permission.INTERNET"));
    return !isolated || child != 0;
}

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
    assert(c->active && mode == (isolated ? NCP_ISOLATION_MODE_ISOLATED : NCP_ISOLATION_MODE_NORMAL));
    return scenario == MODE_REJECTED ? NCP_ERR_INVALID_PARAM : NCP_NO_ERROR;
}

Ability_NativeChildProcess_ErrCode OH_Ability_ChildProcessConfigs_SetIsolationUid(
    Ability_ChildProcessConfigs *c, bool enabled)
{
    assert(c->active && isolated && enabled && !uidRequested);
    uidRequested = true;
    return scenario == UID_REJECTED ? NCP_ERR_INVALID_PARAM : NCP_NO_ERROR;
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
    assert(c->active && calls == 1 && isolated == uidRequested);
    if (scenario == UNSUPPORTED || scenario == PLAIN_SUCCESS) {
        return NCP_ERR_NOT_SUPPORTED;
    }
    return scenario == DISABLED ? NCP_ERR_MULTI_PROCESS_DISABLED : Launch(entry, args, pid);
}

Ability_NativeChildProcess_ErrCode OH_Ability_StartNativeChildProcess(
    const char *entry, NativeChildProcess_Args args, NativeChildProcess_Options options, int32_t *pid)
{
    ++calls;
    assert(!isolated && options.isolationMode == NCP_ISOLATION_MODE_NORMAL && calls == 2);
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
        bool started = RunChildProbe(report, sizeof(report), false);
        puts(report);
        assert(started == (scenario >= SUCCESS));
        assert(!config.active && strstr(report, expected[scenario]));
        if (child > 0) {
            int status;
            assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
        }
    }
    isolated = true;
    const enum Scenario cases[] = { MODE_REJECTED, UID_REJECTED, UNSUPPORTED, DISABLED, SUCCESS };
    const char *strict[] = {
        "config=401 uidConfig=-1 start=-1 plain=-1",
        "config=0 uidConfig=401 start=-1 plain=-1",
        "config=0 uidConfig=0 start=801 plain=-1",
        "config=0 uidConfig=0 start=16010004 plain=-1",
        "start=0 plain=-1 pong=1 pidDistinct=1 pidMatch=1 uidSame=1 parentInternet=1 childInternet=0",
    };
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        scenario = cases[i];
        uidRequested = false;
        calls = 0;
        child = -1;
        char report[256];
        bool started = RunChildProbe(report, sizeof(report), true);
        puts(report);
        assert(started == (scenario == SUCCESS));
        assert(!config.active && strstr(report, strict[i]));
        assert(calls == (scenario == MODE_REJECTED || scenario == UID_REJECTED ? 0 : 1));
        if (started) {
            int status;
            assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
        }
    }
}
