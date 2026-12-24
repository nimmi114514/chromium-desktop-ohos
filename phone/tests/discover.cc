// Synthetic XSurface article bindings. No account, network or device required.
#include "../native/phone_discover.h"

#include <cassert>
#include <string>

namespace {
using feed::phone_discover::ReadPresentation;

std::string Varint(uint32_t value) {
  std::string out;
  while (value >= 128) {
    out.push_back(static_cast<char>((value & 127) | 128));
    value >>= 7;
  }
  out.push_back(static_cast<char>(value));
  return out;
}

std::string Field(uint32_t number, const std::string& value) {
  return Varint((number << 3) | 2) + Varint(value.size()) + value;
}

std::string Frame(const std::string& card) {
  const auto binding = Field(1, Field(168777401, Field(5, Field(523446519, Field(7, card)))));
  const auto row = Field(1, Field(168777401, Field(5, Field(522104690,
      Field(7, Field(2, Field(2, binding)))))));
  const auto root = Field(1, Field(168777401, Field(5, Field(294456879, Field(5, Field(2, row))))));
  return Field(2, Field(1, "layout") + Field(2, root));
}

std::string Target(const std::string& url) {
  return Field(10, Field(3, Field(170382688, Field(1, Field(264568942,
      Field(1, Field(1, url)))))));
}

void CheckCards() {
  const std::string uri = "https://publisher.test/story";
  const std::string photo = "https://images.gstatic.com/photo";
  const std::string icon = "https://images.gstatic.com/logo";
  const auto text = Field(3, "文章标题") + Field(5, "Publisher");
  const auto source = Field(20, Field(1, Field(1, icon)) + Field(3, "Publisher"));
  for (bool swap : {false, true}) {
    const auto frame = Frame(text + Target(uri) + source +
        Field(2, Field(1, swap ? icon : photo)) + Field(4, Field(1, swap ? photo : icon)));
    const auto card = ReadPresentation(frame, uri);
    assert(card.title == "文章标题" && card.publisher == "Publisher");
    assert(card.image == photo && card.icon == icon);
    assert(ReadPresentation(frame, uri + "?other").title.empty());
    assert(ReadPresentation(frame, "").title.empty());
    for (size_t n = 0; n < frame.size(); ++n)
      assert(ReadPresentation(std::string_view(frame).substr(0, n), uri).title.empty());
    assert(ReadPresentation(frame + frame, uri).title.empty());
    assert(ReadPresentation(frame + Field(15, std::string(128 * 1024, 'x')), uri).title.empty());
  }
  const auto simple = Frame(Target(uri) + text + Field(99, "ignored"));
  assert(ReadPresentation(simple, uri).title == "文章标题");
  assert(ReadPresentation(simple, uri).image.empty());
  const auto other = Frame(Target(uri + "/other") + Field(3, "Other article"));
  const auto siblings = Field(2, Field(1, "header")) + other + simple;
  assert(ReadPresentation(siblings, uri).title == "文章标题");
  assert(ReadPresentation(siblings, uri + "/other").title == "Other article");
  assert(ReadPresentation(siblings + simple, uri).title.empty());
  assert(ReadPresentation(Frame(text), uri).title.empty());
  assert(ReadPresentation(Frame(Target(uri) + Target(uri) + text), uri).title.empty());
  assert(ReadPresentation(Frame(Target(uri) + text + text), uri).title.empty());
  assert(ReadPresentation(Frame(Target(uri) + Field(99, text)), uri).title.empty());
  assert(ReadPresentation(simple + std::string(1, '\0'), uri).title.empty());
  assert(ReadPresentation(simple + Varint(11), uri).title.empty());
}
}  // namespace

int main() {
  CheckCards();
}
