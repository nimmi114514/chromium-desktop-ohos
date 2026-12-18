// Included only by the phone overlay of AuthenticatorCommonImpl.
#ifndef CONTENT_BROWSER_WEBAUTH_PHONE_PASSKEYS_H_
#define CONTENT_BROWSER_WEBAUTH_PHONE_PASSKEYS_H_

#include <dlfcn.h>

#include <algorithm>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "base/base64url.h"
#include "base/command_line.h"
#include "base/containers/span.h"
#include "base/json/json_reader.h"
#include "base/numerics/safe_conversions.h"
#include "base/task/thread_pool.h"
#include "content/browser/webauth/phone_fido2_sdk.h"
#include "crypto/hash.h"
#include "device/fido/attestation_object.h"
#include "device/fido/authenticator_data.h"
#include "device/fido/public/fido_transport_protocol.h"
#include "net/base/url_util.h"
#include "third_party/blink/public/mojom/webauthn/authenticator.mojom.h"
#include "url/origin.h"

namespace content::phone_passkeys {

using Status = blink::mojom::AuthenticatorStatus;
using Create = blink::mojom::PublicKeyCredentialCreationOptions;
using Get = blink::mojom::PublicKeyCredentialRequestOptions;
using Registration = blink::mojom::MakeCredentialAuthenticatorResponse;
using Assertion = blink::mojom::GetAssertionAuthenticatorResponse;
using UV = device::UserVerificationRequirement;

// Use the platform NDK ABI. The SDK, permission and a usable authenticator
// are independent. Older or unprovisioned phones keep Chromium's own path.
struct Provider {
  void* library = dlopen("libfido2_ndk.z.so", RTLD_NOW | RTLD_LOCAL);
  template <typename T>
  T Resolve(const char* name) {
    return library ? reinterpret_cast<T>(dlsym(library, name)) : nullptr;
  }
#define PHONE_FIDO_FN(name) \
  decltype(&HMS_FIDO2_##name) name##_fn = \
      Resolve<decltype(&HMS_FIDO2_##name)>("HMS_FIDO2_" #name)
  PHONE_FIDO_FN(initCreationOptions);
  PHONE_FIDO_FN(initRequestOptions);
  PHONE_FIDO_FN(initTokenBinding);
  PHONE_FIDO_FN(getPlatformAuthenticator);
  PHONE_FIDO_FN(AuthenticatorMetadataArray_Destroy);
  PHONE_FIDO_FN(register);
  PHONE_FIDO_FN(authenticate);
  PHONE_FIDO_FN(PublicKeyAssertionCredential_Destroy);
  PHONE_FIDO_FN(PublicKeyAttestationCredential_Destroy);
#undef PHONE_FIDO_FN

  bool Ready() const {
    return initCreationOptions_fn && initRequestOptions_fn &&
           initTokenBinding_fn && getPlatformAuthenticator_fn &&
           AuthenticatorMetadataArray_Destroy_fn && register_fn &&
           authenticate_fn && PublicKeyAssertionCredential_Destroy_fn &&
           PublicKeyAttestationCredential_Destroy_fn;
  }
};

inline bool HasPermission() {
  if (!base::CommandLine::ForCurrentProcess()->HasSwitch("ohos-phone-ui"))
    return false;
  static void* const access =
      dlopen("libability_access_control.so", RTLD_NOW | RTLD_LOCAL);
  using CheckPermission = bool (*)(const char*);
  static const auto check = access ? reinterpret_cast<CheckPermission>(
      dlsym(access, "OH_AT_CheckSelfPermission")) : nullptr;
  return check && check("ohos.permission.ACCESS_FIDO2_ONLINEAUTH");
}

// Only the public platform query is allowed without the web FIDO2 grant.
// The settings UI can thus distinguish a working authenticator from an ACL
// missing in the signing profile. Neither query lists or selects credentials.
inline const Provider* ForCapabilityCheck() {
  static const Provider provider;
  return provider.Ready() ? &provider : nullptr;
}

inline const Provider* GetProvider() {
  return HasPermission() ? ForCapabilityCheck() : nullptr;
}

// HarmonyOS accepts registration for localhost but rejects the same RP during
// authentication. Keep both operations on Chromium's regular WebAuthn path
// for loopback sites, even when the development server uses HTTPS.
inline const Provider* ProviderForSite(const url::Origin& origin,
                                       std::string_view rp_id) {
  if (origin.scheme() != "https" || net::HostStringIsLocalhost(rp_id) ||
      net::HostStringIsLocalhost(origin.host())) {
    return nullptr;
  }
  return GetProvider();
}

inline bool Available(const Provider* provider) {
  FIDO2_AuthenticatorMetadataArray* result = nullptr;
  auto code = provider->getPlatformAuthenticator_fn(&result);
  std::unique_ptr<FIDO2_AuthenticatorMetadataArray,
                  decltype(provider->AuthenticatorMetadataArray_Destroy_fn)>
      owner(result, provider->AuthenticatorMetadataArray_Destroy_fn);
  if (code != FIDO2_SUCCESS || !result || !result->authenticators ||
      result->number > 256)
    return false;
  // SAFETY: The NDK owns number entries until owner is destroyed.
  auto authenticators = UNSAFE_BUFFERS(
      base::span(result->authenticators, result->number));
  return std::ranges::any_of(authenticators, [](const auto& a) {
    return a.isAvailable;
  });
}

inline Uint8Buff Input(std::vector<uint8_t>& bytes) {
  return {base::checked_cast<uint32_t>(bytes.size()), bytes.data()};
}

inline std::vector<uint8_t> Copy(Uint8Buff buffer) {
  if (!buffer.val || !buffer.length || buffer.length > 1024 * 1024)
    return {};
  // SAFETY: NDK output is valid for length bytes until credential destruction.
  auto bytes = UNSAFE_BUFFERS(base::span(buffer.val, buffer.length));
  return {bytes.begin(), bytes.end()};
}

inline std::string Encode(base::span<const uint8_t> input) {
  std::string result;
  base::Base64UrlEncode(input, base::Base64UrlEncodePolicy::OMIT_PADDING,
                        &result);
  return result;
}

inline FIDO2_UserVerificationRequirement Verification(UV uv) {
  switch (uv) {
    case UV::kRequired: return FIDO2_REQUIRED;
    case UV::kPreferred: return FIDO2_PREFERRED;
    case UV::kDiscouraged: return FIDO2_DISCOURAGED;
  }
}

inline uint32_t Timeout(std::optional<base::TimeDelta> timeout) {
  return base::checked_cast<uint32_t>(std::clamp(
      timeout.value_or(base::Minutes(5)), base::Milliseconds(1),
      base::Minutes(10)).InMilliseconds());
}

// The NDK and Chromium assign different numbers to internal and hybrid.
inline std::optional<FIDO2_AuthenticatorTransport> Transport(
    device::FidoTransportProtocol value) {
  using Protocol = device::FidoTransportProtocol;
  switch (value) {
    case Protocol::kInternal: return FIDO2_INTERNAL;
    case Protocol::kHybrid: return FIDO2_HYBRID;
    case Protocol::kUsbHumanInterfaceDevice: return FIDO2_USB;
    case Protocol::kBluetoothLowEnergy: return FIDO2_BLE;
    case Protocol::kNearFieldCommunication: return FIDO2_NFC;
    case Protocol::kSmartCard: return FIDO2_SMART_CARD;
    case Protocol::kDeprecatedAoa: break;
  }
  return std::nullopt;
}

// Preserve every ID. Both the descriptors and their transport arrays must
// outlive the synchronous NDK call. The request owns the ID buffers.
struct Descriptors {
  std::vector<FIDO2_PublicKeyCredentialDescriptor> entries;
  std::vector<std::vector<FIDO2_AuthenticatorTransport>> transports;
  FIDO2_PublicKeyCredentialDescriptorArray Bind(
      std::vector<device::PublicKeyCredentialDescriptor>& list) {
    entries.clear();
    transports.clear();
    entries.reserve(list.size());
    transports.reserve(list.size());
    for (auto& item : list) {
      auto& hints = transports.emplace_back();
      for (auto protocol : item.transports) {
        if (auto hint = Transport(protocol))
          hints.push_back(*hint);
      }
      entries.push_back({FIDO2_PUBLIC_KEY, Input(item.id),
                         {base::checked_cast<uint32_t>(hints.size()), hints.data()}});
    }
    return {base::checked_cast<uint32_t>(entries.size()), entries.data()};
  }
};

inline bool Supported(int32_t algorithm) {
  switch (algorithm) {
    case FIDO2_ES256: case FIDO2_ES384: case FIDO2_ES512:
    case FIDO2_RS256: case FIDO2_RS384: case FIDO2_RS512:
    case FIDO2_PS256: case FIDO2_PS384: case FIDO2_PS512:
      return true;
    default:
      return false;
  }
}

// AuthenticatorCommonImpl validates appidExclude and appid before dispatch.
// They enable additional checks on legacy U2F authenticators, not a requirement
// for U2F. The HarmonyOS platform provider uses the validated WebAuthn RP ID
// and the full exclude/allow lists. Keep U2F handling in Chromium's USB path.
inline bool CanCreate(const Create& options) {
  return !options.is_conditional && !options.is_payment_credential_creation &&
         !options.remote_desktop_client_override &&
         !options.remote_client_data_json &&
         !options.enforce_protection_policy &&
         options.large_blob_enable != device::LargeBlobSupport::kRequired &&
         (!options.authenticator_selection ||
          options.authenticator_selection->authenticator_attachment !=
              device::AuthenticatorAttachment::kCrossPlatform) &&
         std::ranges::any_of(options.public_key_parameters,
             [](const auto& p) { return Supported(p.algorithm); });
}

inline bool CanGet(const Get& options) {
  const auto& ext = options.extensions;
  return !ext->remote_desktop_client_override && !ext->remote_client_data_json &&
         !ext->large_blob_write && !ext->large_blob_read &&
         (options.allow_credentials.empty() ||
          std::ranges::any_of(options.allow_credentials, [](const auto& d) {
            return d.transports.empty() ||
                   d.transports.contains(device::FidoTransportProtocol::kInternal);
          }));
}

// The system signs its own clientDataJSON. Return the original bytes after
// binding the result to the browser-validated origin, RP, challenge and flags.
inline blink::mojom::CommonCredentialInfoPtr CheckResponse(
    std::string_view origin, std::string_view rp,
    base::span<const uint8_t> challenge, UV uv, bool create,
    Uint8Buff raw_id, Uint8Buff client_json, std::vector<uint8_t> auth_data) {
  auto info = blink::mojom::CommonCredentialInfo::New();
  info->raw_id = Copy(raw_id);
  info->client_data_json = Copy(client_json);
  auto client = base::JSONReader::ReadDict(
      base::as_string_view(info->client_data_json), base::JSON_PARSE_RFC);
  if (!client || info->raw_id.empty() || info->raw_id.size() > 1023)
    return nullptr;
  const auto* type = client->FindString("type");
  const auto* site = client->FindString("origin");
  const auto* nonce = client->FindString("challenge");
  if (!type || *type != (create ? "webauthn.create" : "webauthn.get") ||
      !site || *site != origin || !nonce || *nonce != Encode(challenge) ||
      (client->contains("crossOrigin") &&
       client->FindBool("crossOrigin") != false))
    return nullptr;
  auto parsed = device::AuthenticatorData::DecodeAuthenticatorData(auth_data);
  if (!parsed || parsed->application_parameter() != crypto::hash::Sha256(rp) ||
      !parsed->obtained_user_presence() ||
      (uv == UV::kRequired && !parsed->obtained_user_verification()) ||
      (create && parsed->GetCredentialId() != info->raw_id))
    return nullptr;
  info->id = Encode(info->raw_id);
  info->authenticator_data = std::move(auth_data);
  return info;
}

// Never expose platform diagnostics to the website, or use them as a
// reason to retry against a different password manager.
inline const char* FailureNotice(FIDO2_ErrorCode code) {
  switch (code) {
    case FIDO2_USER_ABORT:
    case FIDO2_USER_REJECTS:
    case FIDO2_USER_CANCELLED_SWITCHED:
    case FIDO2_NOT_ALLOWED:
      return nullptr;
    case FIDO2_PERMISSION_DENIED:
      return "systemPermission";
    case FIDO2_INTEGRITY_CHECK_FAILED:
      return "systemIntegrity";
    case FIDO2_TIMEOUT:
      return "systemTimeout";
    case FIDO2_MAX_CRED_NUM_REACHED:
      return "systemFull";
    case FIDO2_INVALID_CREDENTIALS:
      return "systemNoMatch";
    default:
      return "systemFailed";
  }
}

struct RegistrationResult {
  Status status = Status::NOT_ALLOWED_ERROR;
  blink::mojom::MakeCredentialAuthenticatorResponsePtr response;
  const char* notice = "systemFailed";
};

struct AssertionResult {
  blink::mojom::GetAssertionAuthenticatorResponsePtr response;
  const char* notice = "systemFailed";
};

inline RegistrationResult Register(
    const Provider* provider, std::string origin,
    blink::mojom::PublicKeyCredentialCreationOptionsPtr options) {
  if (!HasPermission())
    return {Status::NOT_ALLOWED_ERROR, nullptr, "systemPermission"};
  FIDO2_CredentialCreationOptions input{};
  provider->initCreationOptions_fn(&input);
  input.mediation = FIDO2_MEDIATION_REQUIRED;
  auto& pk = input.publicKey;
  auto& rp = options->relying_party;
  auto& user = options->user;
  auto rp_name = rp.name.value_or(rp.id);
  auto user_name = user.name.value_or("");
  auto display_name = user.display_name.value_or(user_name);
  if (rp_name.contains('\0') || user_name.contains('\0') ||
      display_name.contains('\0') || user.id.empty() || user.id.size() > 64)
    return {};
  pk.rp = {rp.id.data(), rp_name.data()};
  pk.user = {Input(user.id), display_name.data(), user_name.data()};
  pk.timeout = Timeout(options->timeout);
  pk.challenge = Input(options->challenge);
  pk.attestation = FIDO2_NONE;
  std::vector<FIDO2_PublicKeyCredentialParameters> params;
  for (const auto& p : options->public_key_parameters) {
    if (Supported(p.algorithm))
      params.push_back({FIDO2_PUBLIC_KEY, static_cast<FIDO2_Algorithm>(p.algorithm)});
  }
  pk.pubKeyCredParams = {base::checked_cast<uint32_t>(params.size()), params.data()};
  Descriptors exclude;
  pk.excludeCredentials = exclude.Bind(options->exclude_credentials);
  const auto selection = options->authenticator_selection.value_or(
      device::AuthenticatorSelectionCriteria());
  using RK = device::ResidentKeyRequirement;
  auto& criteria = pk.authenticatorSelection;
  criteria.authenticatorAttachment = FIDO2_PLATFORM;
  criteria.userVerification = Verification(selection.user_verification_requirement);
  criteria.requireResidentKey = selection.resident_key == RK::kRequired;
  criteria.residentKey = criteria.requireResidentKey ? "required" :
      selection.resident_key == RK::kPreferred ? "preferred" : "discouraged";
  FIDO2_TokenBinding binding{};
  provider->initTokenBinding_fn(&binding);
  FIDO2_PublicKeyAttestationCredential* result = nullptr;
  auto code = provider->register_fn(input, binding, origin.c_str(), &result);
  std::unique_ptr<FIDO2_PublicKeyAttestationCredential,
                  decltype(provider->PublicKeyAttestationCredential_Destroy_fn)>
      owner(result, provider->PublicKeyAttestationCredential_Destroy_fn);
  if (code == FIDO2_INVALID_STATE)
    return {Status::CREDENTIAL_EXCLUDED, nullptr, "systemExists"};
  if (code != FIDO2_SUCCESS)
    return {Status::NOT_ALLOWED_ERROR, nullptr, FailureNotice(code)};
  if (!result || result->authenticatorAttachment != FIDO2_PLATFORM)
    return {};
  // Erase identifying attestation and derive key material from the actual CBOR.
  auto fields = device::AttestationObject::ParseForResponseFields(
      Copy(result->response.attestationObject), /*attestation_acceptable=*/false);
  if (!fields || !std::ranges::any_of(params, [&](const auto& p) {
        return p.alg == fields->public_key_algo;
      }))
    return {};
  auto response = Registration::New();
  response->info = CheckResponse(
      origin, rp.id, options->challenge, selection.user_verification_requirement,
      true, result->rawId, result->response.clientDataJson,
      std::move(fields->authenticator_data));
  if (!response->info)
    return {};
  response->authenticator_attachment = device::AuthenticatorAttachment::kPlatform;
  response->attestation_object = std::move(fields->attestation_object_bytes);
  response->public_key_der = std::move(fields->public_key_der);
  response->public_key_algo = fields->public_key_algo;
  response->transports.push_back(device::FidoTransportProtocol::kInternal);
  if (options->cred_props && criteria.requireResidentKey) {
    response->echo_cred_props = true;
    response->has_cred_props_rk = true;
    response->cred_props_rk = true;
  }
  return {Status::SUCCESS, std::move(response), "systemSaved"};
}

inline AssertionResult Authenticate(
    const Provider* provider, std::string origin,
    blink::mojom::PublicKeyCredentialRequestOptionsPtr options) {
  if (!HasPermission())
    return {nullptr, "systemPermission"};
  FIDO2_CredentialRequestOptions input{};
  provider->initRequestOptions_fn(&input);
  input.mediation = FIDO2_MEDIATION_REQUIRED;
  auto& pk = input.publicKey;
  pk.rpId = options->relying_party_id.data();
  pk.timeout = Timeout(options->timeout);
  pk.challenge = Input(options->challenge);
  pk.userVerification = Verification(options->user_verification);
  Descriptors allow;
  pk.allowCredentials = allow.Bind(options->allow_credentials);
  FIDO2_TokenBinding binding{};
  provider->initTokenBinding_fn(&binding);
  FIDO2_PublicKeyAssertionCredential* result = nullptr;
  auto code = provider->authenticate_fn(input, binding, origin.c_str(), &result);
  std::unique_ptr<FIDO2_PublicKeyAssertionCredential,
                  decltype(provider->PublicKeyAssertionCredential_Destroy_fn)>
      owner(result, provider->PublicKeyAssertionCredential_Destroy_fn);
  if (code != FIDO2_SUCCESS)
    return {nullptr, FailureNotice(code)};
  if (!result)
    return {};
  auto response = Assertion::New();
  response->info = CheckResponse(
      origin, options->relying_party_id, options->challenge,
      options->user_verification, false, result->rawId,
      result->response.clientDataJson, Copy(result->response.authenticatorData));
  if (!response->info ||
      (!options->allow_credentials.empty() &&
       !std::ranges::any_of(options->allow_credentials, [&](const auto& d) {
         return d.id == response->info->raw_id;
       })))
    return {};
  response->signature = Copy(result->response.signature);
  if (response->signature.empty())
    return {};
  if (result->response.userHandle.length) {
    auto handle = Copy(result->response.userHandle);
    if (handle.empty() || handle.size() > 64)
      return {};
    response->user_handle = std::move(handle);
  } else if (options->allow_credentials.empty()) {
    return {};
  }
  response->authenticator_attachment =
      result->authenticatorAttachment == FIDO2_PLATFORM
          ? device::AuthenticatorAttachment::kPlatform
          : device::AuthenticatorAttachment::kCrossPlatform;
  response->extensions = blink::mojom::AuthenticationExtensionsClientOutputs::New();
  // CheckResponse requires the RP ID hash. An AppID-based assertion would
  // have failed that check and must never be reported as a platform login.
  if (options->extensions->appid) {
    response->extensions->echo_appid_extension = true;
    response->extensions->appid_extension = false;
  }
  return {std::move(response), nullptr};
}

}  // namespace content::phone_passkeys

#endif  // CONTENT_BROWSER_WEBAUTH_PHONE_PASSKEYS_H_
