// Compile with the SDK's network/netmanager/net_connection_type.h on the
// include path. No connectivity or device access required.
#include "../native/phone_network_change.h"

#include <algorithm>
#include <cassert>
#include <cstring>
#include <iterator>

int main() {
  using net::PhoneNetworkChange;
  using PhoneNetworkChangeKey = PhoneNetworkChange::Snapshot;
  NetConn_NetHandle handle{.netId = 7};
  NetConn_ConnectionProperties props{};
  std::strcpy(props.ifaceName, "wlan0");
  props.mtu = 1500;
  props.netAddrListSize = 1;
  std::strcpy(props.netAddrList[0].address, "192.0.2.1");
  props.netAddrList[0].prefixlen = 24;
  props.dnsListSize = 1;
  std::strcpy(props.dnsList[0].address, "192.0.2.53");
  props.routeListSize = 1;
  props.routeList[0].hasGateway = 1;
  std::strcpy(props.routeList[0].gateway.address, "192.0.2.254");
  auto capture = [&] { return PhoneNetworkChange::Capture(&handle, props); };
  PhoneNetworkChange state;
  const PhoneNetworkChangeKey first = capture();
  assert(first);
  assert(state.ShouldNotify(first));

  // Equal values should not evict connections because of unused bytes.
  props.ifaceName[12] = 'x';
  props.netAddrList[1].family = 10;
  for (int i = 0; i < 8; ++i) {
    assert(!state.ShouldNotify(capture()));
  }

  auto changed = [&] {
    auto next = capture();
    assert(next && state.ShouldNotify(next));
    assert(!state.ShouldNotify(next));
  };
  ++handle.netId;
  changed();
  ++props.mtu;
  changed();
  ++props.netAddrList[0].prefixlen;
  changed();
  props.netAddrList[0].address[8] = '8';
  changed();
  props.dnsList[0].address[8] = '6';
  changed();
  props.routeList[0].gateway.address[8] = '1';
  changed();
  props.routeList[0].isDefaultRoute = 1;
  changed();
  std::strcpy(props.httpProxy.host, "proxy.example");
  changed();
  props.httpProxy.port = 8000;
  changed();
  props.httpProxy.exclusionListSize = 1;
  std::strcpy(props.httpProxy.exclusionList[0], "local.example");
  changed();
  state.Reset();
  changed();

  assert(state.ShouldNotify(std::nullopt));
  assert(state.ShouldNotify(std::nullopt));
  changed();
  assert(!PhoneNetworkChange::Capture(nullptr, props));
  handle.netId = 0;
  assert(!capture());
  handle.netId = 7;
  props.routeListSize = -1;
  assert(!capture());
  props.routeListSize = 0;
  props.netAddrListSize = 0;
  assert(!capture());
  props.netAddrListSize = 1;
  props.dnsListSize = std::size(props.dnsList) + 1;
  assert(!capture());
  props.dnsListSize = 1;
  props.httpProxy.exclusionListSize = std::size(props.httpProxy.exclusionList) + 1;
  assert(!capture());
  props.httpProxy.exclusionListSize = 0;
  std::fill_n(props.ifaceName, std::size(props.ifaceName), 'x');
  assert(!capture());
}
