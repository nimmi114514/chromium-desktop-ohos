// Exercise the same launcher and FD handoff as the test browser. No profile or page data.
#include "fork_server_ohos.h"

#include <AbilityKit/native_child_process.h>
#include <dlfcn.h>
#include <hilog/log.h>
#include <napi/native_api.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>

#include <atomic>
#include <cerrno>
#include <cstring>

namespace fork_api = ohos::phone_fork;
namespace {
std::atomic_flag scheduled = ATOMIC_FLAG_INIT;
napi_async_work work;
struct Reply {
  int32_t pid;
  uint32_t uid;
  uint32_t pong;
};

bool Read(int fd, void* data, size_t size) {
  pollfd event{fd, POLLIN, 0};
  return poll(&event, 1, 2000) > 0 && recv(fd, data, size, MSG_DONTWAIT) == ssize_t(size);
}
}  // namespace

extern "C" __attribute__((visibility("default"))) void ChildMain(NativeChildProcess_Args args) {
  const auto* node = args.fdList.head;
  if (!node || node->next || !node->fdName || strcmp(node->fdName, "7") ||
      !args.entryParams || strcmp(args.entryParams, "test"))
    _exit(91);
  uint32_t ping;
  if (!Read(node->fd, &ping, sizeof(ping)) || ping != 42)
    _exit(92);
  Reply reply{getpid(), getuid(), ping + 1};
  if (send(node->fd, &reply, sizeof(reply), MSG_NOSIGNAL) != sizeof(reply))
    _exit(93);
  close(node->fd);
  _exit(0);
}

namespace {
void Run(napi_env, void*) {
  int successes = 0, launched = 0, reaped = 0, stage = -1, error = 0;
  for (int i = 0; i < 5; ++i) {
    int fds[2];
    if (socketpair(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC, 0, fds) != 0) {
      error = errno;
      break;
    }
    const pid_t child = fork_api::LaunchOhosForkChild("test", {{fds[1], 7}});
    if (child <= 0)
      error = errno;
    close(fds[1]);
    if (child > 0) {
      ++launched;
      const uint32_t ping = 42;
      Reply reply{};
      if (send(fds[0], &ping, sizeof(ping), MSG_NOSIGNAL) == sizeof(ping) &&
          Read(fds[0], &reply, sizeof(reply)) && reply.pid == child && child != getpid() &&
          reply.uid == getuid() && reply.pong == 43)
        ++successes;
      int code = -1;
      if (fork_api::WaitForOhosForkChild(child, 3000, &code).value_or(false) && code == 0)
        ++reaped;
      auto status = fork_api::GetOhosForkChildStatus(child);
      if (status)
        stage = status->stage;
    }
    close(fds[0]);
    if (successes <= i || reaped <= i)
      break;
  }
  fork_api::StopOhosForkServer();
  OH_LOG_Print(LOG_APP, LOG_WARN, 1, "CrForkTest",
               "launch=%{public}d pong=%{public}d reaped=%{public}d stage=%{public}d error=%{public}d",
               launched, successes, reaped, stage, error);
}

void Complete(napi_env env, napi_status, void*) {
  napi_delete_async_work(env, work);
}

napi_value Start(napi_env env, napi_callback_info) {
  napi_value undefined, name;
  napi_get_undefined(env, &undefined);
  if (scheduled.test_and_set())
    return undefined;
  Dl_info where{};
  if (!dladdr(reinterpret_cast<void*>(&Start), &where) || !where.dli_fname ||
      !fork_api::StartOhosForkServer(where.dli_fname)) {
    OH_LOG_Print(LOG_APP, LOG_WARN, 1, "CrForkTest", "server=0 error=%{public}d", errno);
    return undefined;
  }
  OH_LOG_Print(LOG_APP, LOG_WARN, 1, "CrForkTest", "server=1");
  if (napi_create_string_utf8(env, "CrForkTest", NAPI_AUTO_LENGTH, &name) != napi_ok ||
      napi_create_async_work(env, nullptr, name, Run, Complete, nullptr, &work) != napi_ok ||
      napi_queue_async_work(env, work) != napi_ok) {
    if (work)
      napi_delete_async_work(env, work);
    fork_api::StopOhosForkServer();
  }
  return undefined;
}

napi_value Init(napi_env env, napi_value exports) {
  napi_property_descriptor method{};
  method.utf8name = "start";
  method.method = Start;
  return napi_define_properties(env, exports, 1, &method) == napi_ok ? exports : nullptr;
}
}  // namespace
NAPI_MODULE(childprobe, Init)
