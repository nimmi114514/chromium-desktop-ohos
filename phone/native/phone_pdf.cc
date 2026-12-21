// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "chrome/browser/ui/ohos/phone_pdf.h"

#include <map>
#include <memory>
#include <optional>
#include <string>
#include <tuple>
#include <utility>

#include "base/byte_size.h"
#include "base/containers/span.h"
#include "base/files/file.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/supports_user_data.h"
#include "base/task/bind_post_task.h"
#include "base/task/thread_pool.h"
#include "base/threading/sequence_bound.h"
#include "base/uuid.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/ohos/phone_browser.h"
#include "components/tabs/public/tab_interface.h"
#include "content/public/browser/browser_context.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/network_service_instance.h"
#include "content/public/browser/page.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "mojo/public/cpp/bindings/receiver.h"
#include "mojo/public/cpp/bindings/remote.h"
#include "mojo/public/cpp/system/data_pipe_drainer.h"
#include "net/base/net_errors.h"
#include "services/network/public/cpp/content_decoding_interceptor.h"
#include "services/network/public/cpp/url_loader_completion_status.h"
#include "services/network/public/mojom/url_loader.mojom.h"
#include "services/network/public/mojom/url_response_head.mojom.h"

namespace chrome::phone_pdf {
namespace {

struct Stream {
  network::mojom::URLLoaderClientEndpointsPtr endpoints;
  mojo::ScopedDataPipeConsumerHandle body;
};

scoped_refptr<base::SequencedTaskRunner> FileRunner() {
  static const base::NoDestructor<scoped_refptr<base::SequencedTaskRunner>> runner(
      base::ThreadPool::CreateSequencedTaskRunner(
          {base::MayBlock(), base::TaskPriority::USER_VISIBLE}));
  return *runner;
}

// This runs on one blocking sequence, including file removal. It consumes
// the original response (including POST, redirects and cookies) exactly once.
// Neither a second GET nor a public Downloads entry is needed.
class Writer final : public network::mojom::URLLoaderClient,
                     public mojo::DataPipeDrainer::Client {
 public:
  Writer(base::FilePath directory,
         std::string id,
         Stream stream,
         base::OnceCallback<void(bool)> done)
      : done_(std::move(done)) {
    if (!stream.body || !stream.endpoints || !stream.endpoints->url_loader ||
        !stream.endpoints->url_loader_client || directory.empty()) {
      Finish(false);
      return;
    }
    // A killed process may leave a partial file. This directory is reserved
    // for regular phone previews. No other writer runs before the first one.
    static bool cleaned = false;
    if (!cleaned) {
      base::DeletePathRecursively(directory);
      cleaned = true;
    }
    if (!base::CreateDirectory(directory)) {
      Finish(false);
      return;
    }
    const auto path = directory.AppendASCII(id + ".pdf");
    file_.Initialize(path, base::File::FLAG_CREATE | base::File::FLAG_WRITE);
    if (!file_.IsValid()) {
      Finish(false);
      return;
    }
    path_ = path;
    loader_.Bind(std::move(stream.endpoints->url_loader));
    receiver_.Bind(std::move(stream.endpoints->url_loader_client));
    receiver_.set_disconnect_handler(base::BindOnce(
        &Writer::Finish, base::Unretained(this), false));
    drainer_ = std::make_unique<mojo::DataPipeDrainer>(this, std::move(stream.body));
  }

  ~Writer() override {
    file_.Close();
    if (!path_.empty())
      base::DeleteFile(path_);
  }

 private:
  void OnDataAvailable(base::span<const uint8_t> data) override {
    if (!done_)
      return;
    // Bound the private cache even for responses without Content-Length.
    constexpr size_t kMaxBytes = 256u * 1024 * 1024;
    if (data.size() > kMaxBytes - written_ ||
        !file_.WriteAtCurrentPosAndCheck(data)) {
      Finish(false);
      return;
    }
    written_ += data.size();
  }
  void OnDataComplete() override {
    eof_ = true;
    if (complete_)
      Finish(written_ > 0);
  }
  void OnComplete(const network::URLLoaderCompletionStatus& status) override {
    receiver_.reset();
    if (status.error_code != net::OK) {
      Finish(false);
      return;
    }
    complete_ = true;
    if (eof_)
      Finish(written_ > 0);
  }
  void OnReceiveEarlyHints(network::mojom::EarlyHintsPtr) override {}
  void OnReceiveResponse(network::mojom::URLResponseHeadPtr,
                         mojo::ScopedDataPipeConsumerHandle,
                         std::optional<mojo_base::BigBuffer>) override {
    Finish(false);
  }
  void OnReceiveRedirect(const net::RedirectInfo&,
                         network::mojom::URLResponseHeadPtr) override {
    Finish(false);
  }
  void OnUploadProgress(int64_t, int64_t, OnUploadProgressCallback ack) override {
    std::move(ack).Run();
  }
  void OnTransferSizeUpdated(int32_t) override {}
  void Finish(bool ok) {
    if (!done_)
      return;
    file_.Close();
    receiver_.reset();
    loader_.reset();
    std::move(done_).Run(ok);
  }

  base::OnceCallback<void(bool)> done_;
  base::FilePath path_;
  base::File file_;
  size_t written_ = 0;
  bool eof_ = false;
  bool complete_ = false;
  mojo::Remote<network::mojom::URLLoader> loader_;
  mojo::Receiver<network::mojom::URLLoaderClient> receiver_{this};
  std::unique_ptr<mojo::DataPipeDrainer> drainer_;
};

void Refresh(content::WebContents* contents) {
  auto* tab = tabs::TabInterface::MaybeGetFromContents(contents);
  auto* window = tab && tab->IsActivated() ? tab->GetBrowserWindowInterface() : nullptr;
  if (window && !window->IsDeleteScheduled())
    PublishPhoneTabs(window);
}

// Keep the file with the exact committed Page, including while in BFCache.
// A cancelled navigation, an error document or another tab cannot adopt it.
class Document final : public base::SupportsUserData::Data {
 public:
  static inline const char kKey = 0;
  Document(content::WebContents* contents, Stream stream)
      : contents_(contents->GetWeakPtr()) {
    base::FilePath temp;
    if (!base::GetTempDir(&temp) || temp.empty() || !stream.body) {
      state_ = "error";
      return;
    }
    auto id = base::Uuid::GenerateRandomV4().AsLowercaseString();
    writer_.emplace(FileRunner(), temp.AppendASCII("phone-pdf"), id,
                    std::move(stream), base::BindPostTaskToCurrentDefault(
                        base::BindOnce(&Document::Complete,
                                       weak_.GetWeakPtr(), id)));
  }
  const std::string& state() const { return state_; }

 private:
  void Complete(std::string id, bool success) {
    state_ = success ? std::move(id) : "error";
    if (!success)
      writer_.Reset();
    if (contents_ && contents_->GetPrimaryPage().GetUserData(&kKey) == this)
      Refresh(contents_.get());
  }
  base::WeakPtr<content::WebContents> contents_;
  std::string state_ = "loading";
  base::SequenceBound<Writer> writer_;
  base::WeakPtrFactory<Document> weak_{this};
};

class Pending final : public base::SupportsUserData::Data,
                      public content::WebContentsObserver {
 public:
  static inline const char kKey = 0;
  explicit Pending(content::WebContents* contents)
      : content::WebContentsObserver(contents) {}

  void Add(int64_t id, Stream stream) {
    pending_.insert_or_assign(id, std::move(stream));
  }

  void DidFinishNavigation(content::NavigationHandle* handle) override {
    auto item = pending_.extract(handle->GetNavigationId());
    if (item.empty() || !handle->IsInPrimaryMainFrame() ||
        !handle->HasCommitted() || handle->IsErrorPage() ||
        handle->IsSameDocument())
      return;
    web_contents()->GetPrimaryPage().SetUserData(
        &Document::kKey, std::make_unique<Document>(
                             web_contents(), std::move(item.mapped())));
    Refresh(web_contents());
  }

 private:
  std::map<int64_t, Stream> pending_;
};

}  // namespace

void Intercept(content::WebContents* contents,
               int64_t navigation_id,
               bool embedded,
               network::mojom::URLResponseHead* head,
               blink::URLLoaderThrottle::Delegate* delegate) {
  // An extension viewer needs its own renderer. Commit only constant, inert
  // markup under the original URL. The PDF bytes never enter that document.
  const std::string payload = std::string(
      "<!doctype html><meta charset=utf-8>"
      "<meta http-equiv=Content-Security-Policy content=\"default-src 'none';base-uri 'none'\">"
      "<meta name=viewport content=\"width=device-width,initial-scale=1\">"
      "<meta name=color-scheme content='light dark'><title>PDF</title>") +
      (embedded ? "<a href='' target=_blank rel=noopener>打开 PDF</a>" : "");
  mojo::ScopedDataPipeProducerHandle producer;
  Stream stream;
  if (mojo::CreateDataPipe(payload.size(), producer, stream.body) != MOJO_RESULT_OK ||
      producer->WriteAllData(base::as_byte_span(payload)) != MOJO_RESULT_OK) {
    delegate->CancelWithError(net::ERR_INSUFFICIENT_RESOURCES);
    return;
  }
  producer.reset();
  mojo::PendingRemote<network::mojom::URLLoader> placeholder;
  std::ignore = placeholder.InitWithNewPipeAndPassReceiver();
  mojo::Remote<network::mojom::URLLoaderClient> client;
  auto receiver = client.BindNewPipeAndPassReceiver();
  network::URLLoaderCompletionStatus status(net::OK);
  status.decoded_body_length = base::ByteSize(payload.size());
  client->OnComplete(status);
  stream.endpoints = network::mojom::URLLoaderClientEndpoints::New();
  delegate->InterceptResponse(std::move(placeholder), std::move(receiver),
                              &stream.endpoints->url_loader,
                              &stream.endpoints->url_loader_client, &stream.body);
  head->mime_type = "text/html";
  head->charset = "utf-8";
  head->intercepted_by_plugin = true;
  auto encodings = std::move(head->client_side_content_decoding_types);
  head->client_side_content_decoding_types.clear();
  if (embedded || contents->GetBrowserContext()->IsOffTheRecord())
    return;
  if (stream.body && !encodings.empty()) {
    using Decoder = network::ContentDecodingInterceptor;
    auto pipes = Decoder::CreateDataPipePair(Decoder::ClientType::kDownload);
    if (pipes) {
      Decoder::InterceptOnNetworkService(*content::GetNetworkService(),
                                         encodings, stream.endpoints,
                                         stream.body, std::move(*pipes));
    } else {
      stream.body.reset();
    }
  }
  auto* pending = static_cast<Pending*>(contents->GetUserData(&Pending::kKey));
  if (!pending) {
    auto owner = std::make_unique<Pending>(contents);
    pending = owner.get();
    contents->SetUserData(&Pending::kKey, std::move(owner));
  }
  pending->Add(navigation_id, std::move(stream));
}

std::string State(content::WebContents* contents) {
  auto* document = static_cast<Document*>(
      contents->GetPrimaryPage().GetUserData(&Document::kKey));
  return document ? document->state() : std::string();
}

}  // namespace chrome::phone_pdf
