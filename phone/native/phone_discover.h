// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef COMPONENTS_FEED_CORE_V2_PUBLIC_PHONE_DISCOVER_H_
#define COMPONENTS_FEED_CORE_V2_PUBLIC_PHONE_DISCOVER_H_

#include <cstdint>
#include <initializer_list>
#include <span>
#include <string_view>

#include "google/protobuf/io/coded_stream.h"
#include "google/protobuf/wire_format_lite.h"

namespace feed::phone_discover {

struct Presentation {
  std::string_view title;
  std::string_view publisher;
  std::string_view image;
  std::string_view icon;
};

namespace internal {

// XSurface has repeated containers. Traverse just the selected bindings in
// each sibling, without scanning opaque fields for strings or actions. Depth
// is bounded by the constant path, total input by the per-frame size limit.
template <typename Callback>
bool Visit(std::string_view bytes,
           std::span<const int> path,
           const Callback& accept) {
  using Wire = ::google::protobuf::internal::WireFormatLite;
  ::google::protobuf::io::CodedInputStream in(
      reinterpret_cast<const uint8_t*>(bytes.data()),
      static_cast<int>(bytes.size()));
  while (uint32_t tag = in.ReadTag()) {
    const int number = Wire::GetTagFieldNumber(tag);
    const auto type = Wire::GetTagWireType(tag);
    if (!number || type == Wire::WIRETYPE_START_GROUP ||
        type == Wire::WIRETYPE_END_GROUP)
      return false;
    if (number != path.front() || type != Wire::WIRETYPE_LENGTH_DELIMITED) {
      if (!Wire::SkipField(&in, tag))
        return false;
      continue;
    }
    int length = 0;
    if (!in.ReadVarintSizeAsInt(&length))
      return false;
    const int start = in.CurrentPosition();
    if (!in.Skip(length))
      return false;
    if (!length)
      continue;
    const auto child = bytes.substr(start, length);
    if (path.size() == 1) {
      if (!accept(child))
        return false;
    } else if (!Visit(child, path.subspan<1>(), accept)) {
      return false;
    }
  }
  return in.ConsumedEntireMessage();
}

inline std::string_view Lookup(std::string_view bytes,
                               std::initializer_list<int> path) {
  if (bytes.empty() || path.size() == 0)
    return {};
  std::string_view result;
  const bool valid = Visit(bytes, path, [&](std::string_view value) {
    if (!result.empty())
      return false;
    result = value;
    return true;
  });
  return valid ? result : std::string_view{};
}

}  // namespace internal

// MOBILE_WEB can send only the URI in PrefetchMetadata. This is the article
// binding observed in the XSurface frame, not a general layout renderer.
// Borrow display fields only when the primary action targets that exact URI.
// Never use a frame to choose a navigation target or execute its actions.
// The returned views borrow |frame|. Other templates fall back to metadata.
inline Presentation ReadPresentation(std::string_view frame,
                                     std::string_view uri) {
  using internal::Lookup;
  if (frame.empty() || frame.size() > 128 * 1024 || uri.empty())
    return {};
  constexpr int kArticle[] = {2, 2, 1, 168777401, 5, 294456879, 5,
                              2, 1, 168777401, 5, 522104690, 7,
                              2, 2, 1, 168777401, 5, 523446519, 7};
  std::string_view card;
  const bool valid = internal::Visit(frame, kArticle, [&](std::string_view row) {
    if (Lookup(row, {10, 3, 170382688, 1, 264568942, 1, 1}) != uri)
      return true;
    if (!card.empty())
      return false;
    card = row;
    return true;
  });
  if (!valid || card.empty())
    return {};
  const auto image = Lookup(card, {2, 1});
  const auto icon = Lookup(card, {4, 1});
  const auto publisher = Lookup(card, {5});
  // The source row repeats the publisher and its icon. Do not promote
  // that icon to a lead image when a template reverses the two slots.
  const auto source_icon = Lookup(card, {20, 1, 1});
  if (!source_icon.empty() && !publisher.empty() &&
      publisher == Lookup(card, {20, 3})) {
    if (image == source_icon)
      return {Lookup(card, {3}), publisher, icon, image};
    if (icon == source_icon)
      return {Lookup(card, {3}), publisher, image, icon};
  }
  return {Lookup(card, {3}), publisher, image, {}};
}

}  // namespace feed::phone_discover

#endif  // COMPONENTS_FEED_CORE_V2_PUBLIC_PHONE_DISCOVER_H_
