# Glossary

Domain terms used in the conception documents, defined once. Started with the security terms of
#61; other terms are added as the diagrams that use them change.

| Term | Definition | Source |
|---|---|---|
| Account id | 16 random bytes assigned by the server at registration, never changed, mapped to one identity key for the life of the account; the random handle is for display | ADR-0005, NFR-11 |
| Certificate pin | Expected server public key the app checks on every TLS connection; a backup pin allows rotation | `mvp-scope.md` § Transport security |
| Circle | A small group sharing encrypted posts, implemented as an MLS group | `mvp-scope.md` § Phase 3 |
| Commit | MLS message by a member that applies proposals (add, remove, update) and starts a new epoch | RFC 9420 |
| Contact card | QR code carrying an account id and its identity key, scanned in person to add a verified contact | NFR-1 |
| Contact trust | Trust state of a contact record on one device: *Unverified*, *Verified* or *KeyChanged* | ADR-0001, `05-state-contact-trust.md` |
| Delivery Service | Backend component that orders MLS messages and fans them out to circle members | RFC 9420, `02-component.md` |
| Delivery token | Token derived from the recipient's profile key that authorises a sealed-sender send without naming the sender | `mvp-scope.md` § Phase 2 |
| Envelope | Padded ciphertext the relay stores and forwards to one recipient | `03-sequence.md` |
| Epoch | Version of an MLS group's state and secrets; each Commit starts a new one | RFC 9420 |
| Identity binding | XEdDSA signature by a member's identity key over their MLS signature key, carried in each MLS LeafNode | ADR-0002 |
| Identity key | Long-term key pair generated on the device that identifies an account; the private half never leaves the device | `mvp-scope.md` § Phase 1 |
| Key directory | Backend component that serves public key bundles, pre-keys and MLS KeyPackages, and signs sender certificates | `02-component.md` |
| KeyPackage | Signed MLS object a device publishes so others can add it to a group | RFC 9420 |
| LeafNode | A member's entry in the MLS group tree: credential, signature key and extensions | RFC 9420 |
| Native core | Rust module of the mobile app holding libsignal, OpenMLS and the TLS client | `02-component.md`, ADR-0004 |
| Pre-key bundle | Public keys a device publishes so others can start a Signal session with it offline | `mvp-scope.md` § Phase 1 |
| PublicMessage | MLS message framing that is signed but not encrypted, used for handshakes so the Delivery Service can check them | RFC 9420, NFR-15 |
| Safety number | 60-digit fingerprint, also shown as a QR code, computed from two contacts' identity keys and account ids | libsignal, NFR-1 |
| Sealed sender | Sending mode in which the relay learns the recipient but not the sender | `mvp-scope.md` § Phase 2 |
| Sender certificate | Short-lived statement signed by the server binding an account id to its identity key, carried inside a sealed envelope | NFR-14, ADR-0001 |
| TLS exporter | Value derived from the TLS session secrets (RFC 8446 §7.5); `tls-exporter` (RFC 9266) binds authentication to one TLS connection | ADR-0004 |
| TOFU | Trust on first use: the first identity key seen for an account is accepted and pinned | ADR-0001 |
| Welcome | MLS message that gives a newly added member the group state and secrets | RFC 9420 |
