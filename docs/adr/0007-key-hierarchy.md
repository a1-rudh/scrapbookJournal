# ADR-0007: Key hierarchy for encryption and recovery

- **Status:** Proposed. Implemented in P6, but P2 storage is designed
  against it.
- **Date:** 2026-12-12
- **Open decisions:** PN-TBD-004 (recovery phrase format and length),
  PN-TBD-005 (biometric key protection)
- **Requirements:** PN-SEC-001…017, PN-SEC-019…023, PN-SYN-005,
  PN-SYN-006, PN-SHR-006, PN-VPT-007, PN-PPL-014, AT-013, AT-014, AT-015

## Context

Everything private is encrypted at rest: the database, attachments and
backups (PN-SEC-001…004). Sync is end-to-end encrypted, and the server never
holds keys (PN-SEC-005, PN-SEC-006). The user unlocks with a master password
(PN-SEC-011), optionally with biometrics through the OS (PN-SEC-012,
PN-SEC-013), and can recover offline (PN-SEC-015). The register already
proposes a random data-encryption key protected by a password-derived
key-encryption key (PN-SEC-010). Only established libraries and algorithms
may be used (PN-SEC-007, PN-SEC-008).

## Decision

```
master password ──KDF (Argon2id, per-vault salt)──► password KEK ─┐
recovery secret ──KDF──────────────────────────────► recovery KEK ─┤ each wraps
OS keystore (biometric-gated, per device) ─────────► device KEK ───┘ a copy of
                                                                      │
                                         Vault Data Key (random 256-bit) ◄┘
                                                │ HKDF with distinct labels
              ┌──────────────┬──────────────────┼───────────────┬──────────────┐
          database key   attachment key    backup key      sync key     search/other
          (SQLCipher)    (per-file keys)   (archives)      (payloads)   subkeys as
                                                                         needed
```

- **Vault Data Key (VDK):** 256 random bits from a secure random source,
  created once per vault. It never leaves the device unwrapped, and it is
  never written to disk unwrapped (PN-SEC-010).
- **Wrapping:** the VDK is stored only encrypted (wrapped) with an
  authenticated cipher (AEAD, such as XChaCha20-Poly1305 or AES-256-GCM),
  once under each key-encryption key:
  - **Password KEK:** derived from the master password with **Argon2id**,
    with a random per-vault salt. The cost parameters are tuned to each
    device class and stored next to the wrapped key (PN-SEC-009).
  - **Recovery KEK:** derived from a recovery secret generated from secure
    randomness and shown to the user once, to write down offline
    (PN-SEC-015, PN-SEC-016). The format (word list or grouped characters)
    and its length are PN-TBD-004. The proposal is a word list carrying at
    least 128 bits of entropy.
  - **Device KEK (optional):** a key held by the platform keystore (Android
    Keystore, iOS Keychain and Secure Enclave, Windows Hello, a Linux secret
    service or the tablet's own store). Releasing it requires a biometric or
    device-credential check. The app never sees or stores biometric data
    (PN-SEC-012, PN-SEC-013). The exact mechanism per platform is
    PN-TBD-005. Password unlock always remains available (PN-SEC-014).
- **Subkeys:** the database, attachments, backups, sync and any other use
  each get their own subkey, derived from the VDK with HKDF and a distinct
  label. A leak in one use doesn't expose the others. Attachments use a
  separate key or nonce per file.
- **Changing the password** re-wraps the VDK. It doesn't re-encrypt any data.
- **Sync devices:** a newly registered device receives the VDK only through
  a user-approved, end-to-end encrypted handover between devices. The server
  only relays ciphertext (PN-SEC-006, PN-SYN-004). Revoking a device stops
  it from fetching further changes (PN-SEC-021, PN-SYN-005). It can't erase
  what that device already decrypted, and the app must say so. Making
  revocation also protect future data means rotating the VDK, which is
  decided with the sync design in P8.
- **Sharing** uses keys unrelated to the VDK. Recipients receive copies of
  approved publications encrypted under sharing keys, never anything that
  can open the vault (PN-SHR-006, PN-VPT-007).
- **Losing both the password and the recovery secret makes the data
  unrecoverable.** The app must say this plainly when the vault is set up and
  when the recovery secret is shown (PN-SEC-017).
- **Auto-lock** after configurable inactivity clears the VDK and every
  subkey from memory (PN-SEC-018).
- **Libraries:** libsodium through Dart bindings, or a maintained pure-Dart
  library for the primitives libsodium doesn't cover, chosen in P6 with a
  justification (PN-SEC-007, PN-DEV-008). No custom cryptography
  (PN-SEC-008).

### Until P6 (owner's choice, 2026-12-13)

P2 encrypts from the first saved note, before there is a password screen. The
database has its own random 256-bit key, stored next to it in `notes.key`.
That file is locked by the device: by the Data Protection API on Windows, and
by a Keystore key with AES-256-GCM on Android. Linux has no lock yet, so the
app doesn't save there.

- Anyone using the unlocked Windows account or phone can open the app and read
  the notes. The password in P6 changes that.
- Resetting the device, uninstalling the app on Android, or losing `notes.key`
  makes the notes unreadable. The backup (ADR-0008) is the way back.
- The app never deletes or replaces an existing key. That is why it doesn't use
  `flutter_secure_storage`: on Windows that package deletes its file when a
  read fails, and on Android it does so by default.
- P6 wraps this key with the Vault Data Key, or changes the key with SQLCipher's
  `rekey`. No notes have to be converted.

## Consequences

- A copied database, copied attachments or a copied backup can't be decrypted
  without the password, the recovery secret or an unlocked enrolled device
  (PN-SEC-022, AT-013, AT-014).
- Argon2id is deliberately slow and memory-hungry. Its cost must be tuned so
  unlocking takes about a second on the slowest supported device without
  running it out of memory. That needs measuring on the tablet.
- Dart can't guarantee that a key is wiped from memory, because the garbage
  collector may copy it. Keys are kept in typed byte buffers and overwritten
  after use. The residual risk is accepted (see PN-SEC-024).

## Validation before acceptance

1. Choose and justify the crypto library. Confirm it supports Argon2id, HKDF
   and the chosen AEAD on all five targets.
2. Calibrate the Argon2id parameters on the slowest device.
3. Resolve PN-TBD-004 and PN-TBD-005, and record the resolutions in the
   register.
4. Have the design reviewed against `docs/security/threat-model.md` before
   P6 starts.

## Alternatives considered

- **Deriving the database key straight from the password:** changing the
  password would mean re-encrypting everything, and recovery and biometric
  unlock would be awkward.
- **SQLCipher's built-in passphrase derivation:** works for the database only,
  not for attachments, backups or sync, and splits key handling across two
  places.
- **Cloud key escrow:** conflicts with PN-GEN-009 and with self-hosted,
  zero-knowledge sync.
