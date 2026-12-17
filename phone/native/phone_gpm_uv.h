// Copyright 2026 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef CHROME_BROWSER_WEBAUTHN_PHONE_GPM_UV_H_
#define CHROME_BROWSER_WEBAUTHN_PHONE_GPM_UV_H_

#include <algorithm>
#include <memory>
#include <string>
#include <vector>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/token.h"
#include "crypto/ecdsa_utils.h"
#include "crypto/keypair.h"
#include "crypto/sign.h"
#include "crypto/user_verifying_key.h"

namespace chrome::phone_gpm {

// The UI bridge carries only opaque key names, SPKIs, challenges and signatures.
// Auth tokens stay in the HUKS session. A success boolean cannot sign a request.
using Reply = base::OnceCallback<void(std::string)>;
void Request(std::string operation, std::string alias, std::string data,
             Reply callback);

inline void CheckSupport(base::OnceCallback<void(bool)> callback) {
  Request("available", {}, {}, base::BindOnce(
      [](base::OnceCallback<void(bool)> done, std::string response) {
        std::move(done).Run(response == "yes");
      }, std::move(callback)));
}

class SigningKey final : public crypto::UserVerifyingSigningKey {
 public:
  SigningKey(std::string alias, std::vector<uint8_t> spki)
      : alias_(std::move(alias)), spki_(std::move(spki)) {}

  const crypto::UserVerifyingKeyLabel& GetKeyLabel() const override {
    return alias_;
  }

  std::vector<uint8_t> GetPublicKey() const override { return spki_; }

  // Keep Chromium's conservative default for IsHardwareBacked(). Having the
  // HUKS API alone does not attest a particular device's hardware security.
  void Sign(base::span<const uint8_t> data,
            UserVerifyingKeySignatureCallback callback) override {
    using Error = crypto::UserVerifyingKeySigningError;
    if (data.size() != 64) {
      std::move(callback).Run(base::unexpected(Error::kPlatformApiError));
      return;
    }
    Request("sign", alias_, base::Base64Encode(data),
            base::BindOnce(&SigningKey::Finish, spki_,
                           std::vector<uint8_t>(data.begin(), data.end()),
                           std::move(callback)));
  }

 private:
  static void Finish(std::vector<uint8_t> spki, std::vector<uint8_t> data,
                     UserVerifyingKeySignatureCallback callback,
                     std::string response) {
    using Error = crypto::UserVerifyingKeySigningError;
    auto key = crypto::keypair::PublicKey::FromSubjectPublicKeyInfo(spki);
    auto signature = base::Base64Decode(response);
    if (key && key->IsEcP256() && signature) {
      if (signature->size() == 64) {
        signature = crypto::ConvertEcdsaRawSignatureToDer(*key, *signature);
      }
      if (signature && crypto::sign::Verify(crypto::sign::ECDSA_SHA256, *key,
                                           data, *signature)) {
        std::move(callback).Run(std::move(*signature));
        return;
      }
    }
    std::move(callback).Run(base::unexpected(response == "cancel"
        ? Error::kUserCancellation : Error::kPlatformApiError));
  }

  const std::string alias_;
  const std::vector<uint8_t> spki_;
};

class Provider final : public crypto::UserVerifyingKeyProvider {
 public:
  void GenerateUserVerifyingSigningKey(
      base::span<const crypto::sign::SignatureKind> algorithms,
      UserVerifyingKeyCreationCallback callback) override {
    if (!std::ranges::contains(algorithms, crypto::sign::ECDSA_SHA256)) {
      std::move(callback).Run(base::unexpected(
          crypto::UserVerifyingKeyCreationError::kNoMatchingAlgorithm));
      return;
    }
    Read("create", "gpm_uv_" + base::Token::CreateRandom().ToString(),
         std::move(callback));
  }

  void GetUserVerifyingSigningKey(
      std::string alias, UserVerifyingKeyCreationCallback callback) override {
    Read("get", std::move(alias), std::move(callback));
  }

  void DeleteUserVerifyingKey(std::string alias,
                              base::OnceCallback<void(bool)> callback) override {
    Request("delete", std::move(alias), {}, base::BindOnce(
        [](base::OnceCallback<void(bool)> done, std::string result) {
          std::move(done).Run(result == "yes");
        }, std::move(callback)));
  }

 private:
  static void Read(std::string operation, std::string alias,
                   UserVerifyingKeyCreationCallback callback) {
    Request(operation, alias, {}, base::BindOnce(
        [](std::string name, UserVerifyingKeyCreationCallback done,
           std::string response) {
          auto spki = base::Base64Decode(response);
          if (spki) {
            auto key = crypto::keypair::PublicKey::FromSubjectPublicKeyInfo(*spki);
            if (key && key->IsEcP256()) {
              std::unique_ptr<crypto::UserVerifyingSigningKey> result =
                  std::make_unique<SigningKey>(std::move(name), std::move(*spki));
              std::move(done).Run(std::move(result));
              return;
            }
          }
          std::move(done).Run(base::unexpected(
              crypto::UserVerifyingKeyCreationError::kPlatformApiError));
        }, alias, std::move(callback)));
  }
};

}  // namespace chrome::phone_gpm

#endif  // CHROME_BROWSER_WEBAUTHN_PHONE_GPM_UV_H_
