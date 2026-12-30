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
#include "base/memory/ref_counted.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/supports_user_data.h"
#include "base/task/bind_post_task.h"
#include "base/task/thread_pool.h"
#include "base/threading/sequence_bound.h"
#include "base/uuid.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/ohos/phone_browser.h"
#include "components/download/public/common/download_url_parameters.h"
#include "components/tabs/public/tab_interface.h"
#include "content/public/browser/browser_context.h"
#include "content/public/browser/download_manager.h"
#include "content/public/browser/download_request_utils.h"
#include "content/public/browser/file_url_loader.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/network_service_instance.h"
#include "content/public/browser/page.h"
#include "content/public/browser/shared_cors_origin_access_list.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "mojo/public/cpp/bindings/receiver.h"
#include "mojo/public/cpp/bindings/remote.h"
#include "mojo/public/cpp/system/data_pipe_drainer.h"
#include "net/base/filename_util.h"
#include "net/base/net_errors.h"
#include "net/http/http_response_headers.h"
#include "services/network/public/cpp/content_decoding_interceptor.h"
#include "services/network/public/cpp/resource_request.h"
#include "services/network/public/cpp/single_request_url_loader_factory.h"
#include "services/network/public/cpp/url_loader_completion_status.h"
#include "services/network/public/mojom/url_loader.mojom.h"
#include "services/network/public/mojom/url_loader_factory.mojom.h"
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
  Document(content::WebContents* contents,
           content::NavigationHandle* handle,
           Stream stream)
      : contents_(contents->GetWeakPtr()), url_(handle->GetURL().GetAsReferrer()) {
    base::FilePath temp;
    if (!base::GetTempDir(&temp) || temp.empty() || !stream.body) {
      state_ = "error";
      return;
    }
    auto id = base::Uuid::GenerateRandomV4().AsLowercaseString();
    const auto directory = temp.AppendASCII("phone-pdf");
    path_ = directory.AppendASCII(id + ".pdf");
    if (const auto* headers = handle->GetResponseHeaders()) {
      disposition_ =
          headers->GetNormalizedHeader("content-disposition").value_or("");
    }
    writer_ = base::MakeRefCounted<Preview>(
        std::in_place, FileRunner(), directory, id, std::move(stream),
        base::BindPostTaskToCurrentDefault(
            base::BindOnce(&Document::Complete, weak_.GetWeakPtr(), id)));
  }
  const std::string& state() const { return state_; }

  bool Save(BrowserWindowInterface* browser, const std::string& preview_id) {
    if (!contents_ || !writer_ || state_ != preview_id ||
        !base::Uuid::ParseLowercase(state_).is_valid() ||
        !url_.SchemeIsHTTPOrHTTPS()) {
      return false;
    }
    auto* context = contents_->GetBrowserContext();
    auto* manager = context->GetDownloadManager();
    if (!manager)
      return false;

    // Keep the original URL and frame for download policy and history. Serve
    // the decoded bytes we already have, including POST or expiring responses.
    auto params =
        content::DownloadRequestUtils::CreateDownloadForWebContentsMainFrame(
            contents_.get(), url_,
            TRAFFIC_ANNOTATION_WITHOUT_PROTO("Download PDF via toolbar menu"));
    params->set_content_initiated(false);
    params->set_download_source(download::DownloadSource::TOOLBAR_MENU);
    params->set_has_user_gesture(true);
    const auto filename = net::GenerateFileName(
        url_, disposition_, "UTF-8", "", "", "download.pdf");
    params->set_suggested_name(
        filename.ReplaceExtension(FILE_PATH_LITERAL("pdf")).AsUTF16Unsafe());
    auto factory = base::MakeRefCounted<network::SingleRequestURLLoaderFactory>(
        base::BindOnce(
            [](mojo::PendingRemote<network::mojom::URLLoaderFactory> files,
               GURL file_url,
               mojo::PendingReceiver<network::mojom::URLLoader> loader,
               int32_t request_id, uint32_t options,
               const network::ResourceRequest&,
               mojo::PendingRemote<network::mojom::URLLoaderClient> client,
               const net::MutableNetworkTrafficAnnotationTag& annotation) {
              network::ResourceRequest local;
              local.url = std::move(file_url);
              mojo::Remote<network::mojom::URLLoaderFactory>(std::move(files))
                  ->CreateLoaderAndStart(std::move(loader), request_id, options,
                                         local, std::move(client), annotation);
            },
            content::CreateFileURLLoaderFactory(
                context->GetPath(), context->GetSharedCorsOriginAccessList()),
            net::FilePathToFileURL(path_)));
    params->set_url_loader_factory(factory->Clone());
    // Keep the file until the loader opens it, even if the tab closes first.
    params->set_callback(base::BindOnce(
        [](scoped_refptr<Preview>, base::WeakPtr<BrowserWindowInterface> window,
           download::DownloadItem* item, download::DownloadInterruptReason reason) {
          if (!item || reason != download::DOWNLOAD_INTERRUPT_REASON_NONE)
            NotifyPhonePageSave(window.get(), "failed");
        },
        writer_, browser->GetWeakPtr()));
    manager->DownloadUrl(std::move(params));
    return true;
  }

 private:
  using Preview = base::RefCountedData<base::SequenceBound<Writer>>;

  void Complete(std::string id, bool success) {
    state_ = success ? std::move(id) : "error";
    if (!success)
      writer_.reset();
    if (contents_ && contents_->GetPrimaryPage().GetUserData(&kKey) == this)
      Refresh(contents_.get());
  }
  base::WeakPtr<content::WebContents> contents_;
  std::string state_ = "loading";
  const GURL url_;
  base::FilePath path_;
  std::string disposition_;
  scoped_refptr<Preview> writer_;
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
                             web_contents(), handle, std::move(item.mapped())));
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

bool Save(BrowserWindowInterface* browser,
          content::WebContents* contents,
          const std::string& preview_id) {
  if (contents->GetBrowserContext()->IsOffTheRecord())
    return false;
  auto* document = static_cast<Document*>(
      contents->GetPrimaryPage().GetUserData(&Document::kKey));
  return document && document->Save(browser, preview_id);
}

}  // namespace chrome::phone_pdf
