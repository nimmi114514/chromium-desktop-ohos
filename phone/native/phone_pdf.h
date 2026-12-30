// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CHROME_BROWSER_UI_OHOS_PHONE_PDF_H_
#define CHROME_BROWSER_UI_OHOS_PHONE_PDF_H_

#include <cstdint>
#include <string>

#include "services/network/public/mojom/url_response_head.mojom-forward.h"
#include "third_party/blink/public/common/loader/url_loader_throttle.h"

class BrowserWindowInterface;

namespace content {
class WebContents;
}

namespace chrome::phone_pdf {

// Called after MustDownload(), before constructing a MIME handler extension.
void Intercept(content::WebContents* contents,
               int64_t navigation_id,
               bool embedded,
               network::mojom::URLResponseHead* head,
               blink::URLLoaderThrottle::Delegate* delegate);

// Empty for non-PDF pages. Otherwise a loading/error state or a random file ID.
std::string State(content::WebContents* contents);

// Save only the regular, committed preview identified by the toolbar.
bool Save(BrowserWindowInterface* browser,
          content::WebContents* contents,
          const std::string& preview_id);

}  // namespace chrome::phone_pdf

#endif  // CHROME_BROWSER_UI_OHOS_PHONE_PDF_H_
