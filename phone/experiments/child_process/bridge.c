// Diagnostic builds only. Queue a single attempt outside the browser UI thread.
#include "probe.h"

#include <AbilityKit/native_child_process.h>
#include <IPCKit/ipc_cremote_object.h>
#include <hilog/log.h>
#include <napi/native_api.h>
#include <stdatomic.h>

static atomic_flag scheduled = ATOMIC_FLAG_INIT;
static napi_async_work work;
static int32_t ark_result;

// The older Create API expects two fixed exports instead of a named FD entry.
// Check acceptance and delivery of the callback only. No IPC service is exposed.
static OHIPCRemoteStub *stub;

static int Reject(uint32_t code, const OHIPCParcel *data, OHIPCParcel *reply, void *user)
{
    (void)code;
    (void)data;
    (void)reply;
    (void)user;
    return 1909001;
}

__attribute__((visibility("default"))) OHIPCRemoteStub *NativeChildProcess_OnConnect(void)
{
    stub = OH_IPCRemoteStub_Create("CrChildProbe", Reject, NULL, NULL);
    return stub;
}

__attribute__((visibility("default"))) void NativeChildProcess_MainProc(void)
{
    if (stub) {
        OH_IPCRemoteStub_Destroy(stub);
        stub = NULL;
    }
}

static void OnStarted(int error, OHIPCRemoteProxy *proxy)
{
    OH_LOG_Print(LOG_APP, LOG_WARN, 0x0000, "CrChildProbe", "callback=%{public}d proxy=%{public}d",
                 error, proxy != NULL);
    if (proxy) {
        OH_IPCRemoteProxy_Destroy(proxy);
    }
}

static void Execute(napi_env env, void *data)
{
    (void)env;
    (void)data;
    char result[256] = {0};
    // Try the strict configuration first, before consuming a child slot.
    bool accepted = RunChildProbe(result, sizeof(result), true);
    OH_LOG_Print(LOG_APP, LOG_WARN, 0x0000, "CrChildProbe", "ark=%{public}d %{public}s",
                 ark_result, result);
    if (accepted) {
        return;
    }
    // Independent ordinary control. Never count this as an isolated child.
    bool started = RunChildProbe(result, sizeof(result), false);
    int legacy = started ? -1 : OH_Ability_CreateNativeChildProcess("libchildprobe.so", OnStarted);
    OH_LOG_Print(LOG_APP, LOG_WARN, 0x0000, "CrChildProbe", "ark=%{public}d %{public}s legacy=%{public}d",
                 ark_result, result, legacy);
}

static void Complete(napi_env env, napi_status status, void *data)
{
    (void)data;
    if (status != napi_ok) {
        OH_LOG_Print(LOG_APP, LOG_WARN, 0x0000, "CrChildProbe", "cancelled");
    }
    napi_delete_async_work(env, work);
}

static napi_value Start(napi_env env, napi_callback_info info)
{
    napi_value arg, name, undefined;
    size_t argc = 1;
    napi_get_undefined(env, &undefined);
    if (atomic_flag_test_and_set(&scheduled)) {
        return undefined;
    }
    if (napi_get_cb_info(env, info, &argc, &arg, NULL, NULL) != napi_ok || argc != 1 ||
        napi_get_value_int32(env, arg, &ark_result) != napi_ok ||
        napi_create_string_utf8(env, "CrChildProbe", NAPI_AUTO_LENGTH, &name) != napi_ok ||
        napi_create_async_work(env, NULL, name, Execute, Complete, NULL, &work) != napi_ok ||
        napi_queue_async_work(env, work) != napi_ok) {
        if (work) {
            napi_delete_async_work(env, work);
        }
        OH_LOG_Print(LOG_APP, LOG_ERROR, 0x0000, "CrChildProbe", "queue_failed");
    }
    return undefined;
}

static napi_value Init(napi_env env, napi_value exports)
{
    const napi_property_descriptor method = {.utf8name = "start", .method = Start};
    if (napi_define_properties(env, exports, 1, &method) != napi_ok) {
        return NULL;
    }
    return exports;
}

NAPI_MODULE(childprobe, Init)
