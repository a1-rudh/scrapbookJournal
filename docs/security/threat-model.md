# Threat model

- **Status:** Proposed (Phase P0). Review again before P6 (local security),
  P8 (sync) and P10 (sharing).
- **Requirements:** PN-SEC-001…025, PN-SYN-002…020, PN-SHR-001…008,
  PN-VPT-007…009, PN-AI-001…016, PN-PPL-014, PN-DEV-009, PN-GIT-006
- **Related:** [ADR-0003](../adr/0003-sqlite-with-sqlcipher.md),
  [ADR-0007](../adr/0007-key-hierarchy.md)

The register requires the security design to consider stolen locked devices,
copied databases, copied attachments and backup compromise (PN-SEC-022), and
requires security testing of device loss, tampering and storage scenarios
(PN-SEC-025). This document lists what we protect, from whom, how, and what we
knowingly don't protect against.

## 1. Assets

| Asset | Why it matters |
|---|---|
| Journal entries, documents, scrapbook, ideas, goals, learning, projects | The core private content. |
| People records: phone numbers, addresses, notes, important dates | Personal data about other people (PN-PPL-014). |
| Attachments: photos, files, and their thumbnails and previews | Often the most sensitive content. Previews are easy to forget. |
| Handwriting and canvas data | Content in its own right. |
| Metadata: titles, tags, dates, moods, relationships, notebook names | Reveals a great deal even without the content. Treated as private. |
| Search index | Holds content in another form. |
| Revision history | Holds content the user has since deleted or changed. |
| Keys: Vault Data Key, subkeys, wrapped key blobs, recovery secret, master password | Whoever holds them holds everything. |
| Backups and complete archives | A full copy of the vault, often stored somewhere less safe. |
| Sync data on the server | A full encrypted copy outside the user's devices. |
| Approved publications | Meant for chosen recipients only. |
| Device registrations | Decide who receives future changes. |

## 2. Trust boundaries

1. **Unlocked app process ↔ storage on disk.** Everything on disk is
   ciphertext. Plaintext exists only in the memory of an unlocked app.
2. **App ↔ OS keystore and biometrics.** Trusted to hold a device key and to
   gate access to it. The app never handles biometric data (PN-SEC-013).
3. **Device ↔ sync server.** Trusted to be available, never trusted with
   confidentiality or integrity (PN-SEC-006).
4. **Device ↔ other registered devices.** Trusted only after the user
   approves registration, and only until revoked (PN-SYN-004, PN-SYN-005).
5. **Private vault ↔ sharing and Viewer Parties.** A separate security
   boundary with separate keys (PN-SHR-006, PN-VPT-007).
6. **App ↔ local AI model process.** The model is code and data we don't
   control. It gets only the content the user has permitted, and gets no
   write access except through approvals (PN-AI-008…011, PN-AI-015).
7. **App ↔ anything exported.** Once exported or shared through another app,
   our encryption no longer applies (PN-SHR-007).
8. **App ↔ Git repositories on disk.** Read only, outside the vault, and
   possibly missing (PN-GIT-005, PN-GIT-006).
9. **Source repository ↔ public.** No secrets in source control (PN-DEV-009).

## 3. Adversaries and scenarios

| # | Adversary | Can | Wants |
|---|---|---|---|
| A1 | Thief or finder of a **locked** device | Physical access, can read storage, try passwords offline | Content |
| A2 | Someone with a **copy of the vault files** (forensic image, synced folder, cloud drive, old disk) | Unlimited offline attempts | Content |
| A3 | Attacker with access to **backups or archives** | Offline attempts; may replace an archive | Content, or tricking the user into restoring tampered data |
| A4 | **Sync server** operator or intruder (home PC, NAS, VPS) | Reads, deletes, replays and reorders everything it stores | Content, metadata, or corrupting data |
| A5 | **Network** attacker on the LAN or the internet | Intercepts and modifies traffic, probes an exposed server | Content, or taking over the server |
| A6 | **Share recipient** or Viewer Party participant | Has what was shared, may keep it | More than was shared |
| A7 | **Revoked device** (lost, sold, ex-partner's) | Has the data it already synced | Future data |
| A8 | **Malicious input:** an imported file, attachment, link preview or archive | Content crafted to exploit parsers or renderers | Code execution or a crash |
| A9 | **Malicious or confused AI model,** or instructions hidden in content (prompt injection) | Produces text and proposed actions | Changing or leaking content |
| A10 | **Our own mistakes:** secrets in Git, content in logs, plaintext temp files | — | — |

## 4. Threats and mitigations

| Threat | Adversaries | Mitigation | Requirements | Phase |
|---|---|---|---|---|
| Reading the database or WAL from disk | A1, A2 | SQLCipher, keyed by a subkey of the VDK | PN-SEC-001, PN-SEC-002 | P2, P6 |
| Reading attachments, thumbnails or previews from disk | A1, A2 | Per-file authenticated encryption, including derivatives | PN-SEC-003, PN-SEC-019 | P4, P6 |
| Offline password guessing on a stolen or copied vault | A1, A2, A3 | Argon2id with per-vault salt and device-tuned cost; no hint stored | PN-SEC-009 | P6 |
| Tampering with database or attachment files | A1, A2 | Authenticated encryption detects changes; the app refuses tampered data and tells the user | PN-SEC-022, PN-SEC-025 | P6 |
| Reading or tampering with a backup or archive | A3 | Backups encrypted with a password the user chooses (ADR-0008); every page verified before restore | PN-SEC-004, PN-EXP-006, PN-EXP-009, PN-EXP-010 | P2 |
| Server reads content | A4 | End-to-end encryption; the server holds no keys | PN-SEC-005, PN-SEC-006 | P8 |
| Server learns metadata (sizes, timing, counts) | A4 | Accepted in part. Payloads are encrypted, but sizes and timing are visible. Self-hosting limits who the operator is. | PN-SYN-002 | P8 |
| Server deletes, replays or rolls back changes | A4 | Each device checks change versions and signatures; rollback is detected and reported, not applied | PN-SYN-011, PN-SYN-014 | P8 |
| Server exposed to the internet by accident | A5 | LAN only by default; never exposed silently; remote access only by an explicit decision (PN-TBD-013) | PN-SYN-016…018 | P8 |
| Traffic interception between device and server | A5 | Transport encryption on top of end-to-end payload encryption; device authentication | PN-SEC-005 | P8 |
| Unauthorised device joins | A4, A5 | Registration needs approval on an existing device | PN-SYN-004 | P8 |
| Revoked device keeps receiving data | A7 | Revocation removes server access; rotating the VDK for future data is decided in P8 | PN-SEC-021, PN-SYN-005 | P8 |
| Recipient gets more than was shared | A6 | Publications are separate approved copies with their own keys; the vault and its keys never leave the device | PN-STY-006, PN-STY-007, PN-SHR-006, PN-VPT-007 | P10 |
| Recipient keeps shared content after revocation | A6 | Can't be prevented. The app says so before sharing | PN-VPT-008, PN-VPT-009 | P10 |
| Code in a publication leaks credentials | A6, A10 | Warning before sharing content that contains code | PN-SHR-008 | P10 |
| Malicious file exploits an image, PDF or archive parser | A8 | Prefer platform decoders; decode untrusted media off the UI isolate; bound sizes; keep parsers updated | PN-DEV-008 | P4, P7 |
| AI changes or deletes content | A9 | Read-only by default; every change needs user approval; original writing preserved | PN-AI-008…011 | P9 |
| AI leaks content to the network | A9 | Inference runs locally only; no cloud fallback; the model process gets no network access where the platform allows | PN-AI-001…003 | P9 |
| AI reads content the user didn't permit, or private repos | A9 | Retrieval respects per-notebook permissions; repos need explicit authorisation | PN-AI-015, PN-AI-016 | P9 |
| AI invents relationships or life events | A9 | Suggestions stay separate until approved; video logs never invent events | PN-DAT-035, PN-VID-007, PN-VID-008 | P9, P10 |
| Content, keys or passwords written to logs | A10 | Logging never takes content; errors don't echo input (`EntityId.parse` already follows this); tests check it | PN-SEC-020 | P0+ |
| Plaintext temp files, caches or previews | A10 | Temp work stays in memory or in encrypted storage; OS caches are reviewed per platform | PN-SEC-019 | P4, P6 |
| Secrets committed to Git | A10 | `.gitignore` blocks key and database files; review; no real-looking test keys | PN-DEV-009 | P0+ |
| A missing Git repo breaks notebook records | — | Git data is a reference only; records stay usable without it | PN-GIT-006, AT-020 | P11 |

## 5. Out of scope

These are explicitly not protected against, and the app must not claim
otherwise:

- **Malware on an unlocked or already compromised device**, or anything with
  the same access as the running app (PN-SEC-024).
- Someone watching the screen, or forcing the user to unlock.
- Recipients copying, photographing or forwarding what was shared with them
  (PN-VPT-009).
- Content after it has been exported to another app or service
  (PN-SHR-007).
- A compromised operating system, keystore or hardware.

## 6. Security test scenarios (PN-SEC-025)

These become automated or scripted manual tests as the features land.

| ID | Scenario | Covers | Phase |
|---|---|---|---|
| ST-01 | Copy the database and WAL off a device; try to read them without credentials | AT-014, PN-SEC-002 | P6 |
| ST-02 | Copy the attachment folder; try to read files and thumbnails | PN-SEC-003, PN-SEC-019 | P6 |
| ST-03 | Flip bytes in the database, an attachment and an archive; the app must detect it and refuse | PN-SEC-022 | P6, P7 |
| ST-04 | Restore a complete archive on a fresh install | AT-013, PN-EXP-010 | P2, P7 |
| ST-05 | Wrong password, then recovery secret, then lose both: data stays locked and the warning was shown at setup | PN-SEC-014…017 | P6 |
| ST-06 | Biometric unavailable or changed: password unlock still works | PN-SEC-014 | P6 |
| ST-07 | Auto-lock clears keys; nothing readable afterwards without unlocking | PN-SEC-018 | P6 |
| ST-08 | Grep logs, crash output and temp directories for planted marker text | PN-SEC-020, PN-SEC-019 | P0+ |
| ST-09 | Revoke a device; it can no longer sync | AT-015, PN-SEC-021 | P8 |
| ST-10 | The server replays an old change set; devices refuse to roll back | PN-SYN-011 | P8 |
| ST-11 | Interrupt sync and storage writes mid-way (kill the process, pull power); nothing is corrupted | PN-SYN-014 | P2, P8 |
| ST-12 | Open a shared publication; nothing from the vault or its keys is reachable | AT-019, PN-VPT-007 | P10 |

## 7. Questions raised by this model

These came up while writing the threat model. **They are not requirements**
until the owner adds them to the register (PN-DEV-013):

1. **Screenshots and the app switcher:** should the app hide content in the
   recent-apps preview and block screenshots where the platform allows it
   (for example Android's secure-window flag)? This blocks legitimate
   screenshots too.
2. **Clipboard:** copied text can end up in OS clipboard history or a
   keyboard's sync. Should the app clear the clipboard after a while, or warn
   the user?
3. **Lock on background:** should the vault lock immediately when the app
   goes to the background, as well as after inactivity (PN-SEC-018)?
4. **Failed unlock attempts:** should the app add increasing delays after
   repeated wrong passwords? It doesn't help against offline attacks (A1, A2),
   which Argon2id covers, but it does help against someone at the screen.
5. **Duress or decoy vault:** out of scope unless asked for.
