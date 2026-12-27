// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef NET_BASE_PHONE_NETWORK_CHANGE_H_
#define NET_BASE_PHONE_NETWORK_CHANGE_H_

#include <algorithm>
#include <cstdint>
#include <iterator>
#include <optional>
#include <span>
#include <string>
#include <utility>

#include "network/netmanager/net_connection_type.h"

namespace net {

// Compare only complete, consecutive default-network properties. Like
// NetworkChangeNotifierApple, err on the side of notifying if either snapshot
// is missing. DNS is refreshed independently (VPNs can use a different net).
class PhoneNetworkChange {
 public:
  using Snapshot = std::optional<std::string>;

  // The SDK owns all input until the callback returns. Copy named fields only,
  // not padding or unused array slots. This key never leaves the process.
  static Snapshot Capture(const NetConn_NetHandle* handle,
                          const NetConn_ConnectionProperties& props) {
    if (!handle || handle->netId <= 0 || !props.ifaceName[0] ||
        props.netAddrListSize <= 0) {
      return std::nullopt;
    }
    std::string key;
    auto number = [&key](auto n) {
      key.append(std::to_string(n)).push_back(':');
    };
    auto text = [&key](const auto& field) {
      auto end = std::find(std::begin(field), std::end(field), '\0');
      if (end == std::end(field)) {
        return false;
      }
      key.append(std::begin(field), end).push_back('\0');
      return true;
    };
    auto list = [&number](const auto& fields, int32_t count, auto append) {
      if (count < 0 || static_cast<size_t>(count) > std::size(fields)) {
        return false;
      }
      number(count);
      for (const auto& item : std::span(fields).first(count)) {
        if (!append(item)) {
          return false;
        }
      }
      return true;
    };
    auto addr = [&](const NetConn_NetAddr& a) {
      number(a.family);
      number(a.prefixlen);
      number(a.port);
      return text(a.address);
    };
    auto route = [&](const NetConn_Route& r) {
      number(r.hasGateway);
      number(r.isDefaultRoute);
      return text(r.iface) && addr(r.destination) &&
             (!r.hasGateway || addr(r.gateway));
    };
    const auto& proxy = props.httpProxy;
    number(handle->netId);
    number(props.mtu);
    number(proxy.port);
    if (!text(props.ifaceName) || !text(props.domain) ||
        !text(props.tcpBufferSizes) ||
        !list(props.netAddrList, props.netAddrListSize, addr) ||
        !list(props.dnsList, props.dnsListSize, addr) ||
        !list(props.routeList, props.routeListSize, route) ||
        !text(proxy.host) ||
        !list(proxy.exclusionList, proxy.exclusionListSize, text)) {
      return std::nullopt;
    }
    return key;
  }

  bool ShouldNotify(Snapshot current) {
    const bool duplicate = current && current == last_;
    last_ = std::move(current);
    return !duplicate;
  }

  void Reset() { last_.reset(); }

 private:
  Snapshot last_;
};

}  // namespace net

#endif  // NET_BASE_PHONE_NETWORK_CHANGE_H_
