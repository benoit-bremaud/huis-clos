# Glossary

Domain terms used in the conception documents, defined once. Started with the security terms of
#61; other terms are added as the diagrams that use them change.

| Term | Definition | Source |
|---|---|---|
| Account id | Stable identifier of an account, bound to its identity key; the random handle is for display | `mvp-scope.md` § Phase 1 |
| Circle | A small group sharing encrypted posts, implemented as an MLS group | `mvp-scope.md` § Phase 3 |
| Contact trust | Trust state of a contact record on one device: *Unverified*, *Verified* or *KeyChanged* | ADR-0001, `05-state-contact-trust.md` |
| Delivery Service | Backend component that orders MLS messages and fans them out to circle members | RFC 9420, `02-component.md` |
| Delivery token | Token derived from the recipient's profile key that authorises a sealed-sender send without naming the sender | `mvp-scope.md` § Phase 2 |
| Identity binding | XEdDSA signature by a member's identity key over their MLS signature key, carried in each MLS LeafNode | ADR-0002 |
| Identity key | Long-term key pair generated on the device that identifies an account; the private half never leaves the device | `mvp-scope.md` § Phase 1 |
| Key directory | Backend component that serves public key bundles, pre-keys and MLS KeyPackages | `02-component.md` |
| KeyPackage | Signed MLS object a device publishes so others can add it to a group | RFC 9420 |
| Safety number | 60-digit fingerprint, also shown as a QR code, computed from two contacts' identity keys and account ids | libsignal, NFR-1 |
| Sealed sender | Sending mode in which the relay learns the recipient but not the sender | `mvp-scope.md` § Phase 2 |
| TLS exporter | Value derived from the TLS session secrets (RFC 5705); `tls-exporter` (RFC 9266) binds authentication to one TLS connection | ADR-0004 |
| TOFU | Trust on first use: the first identity key seen for an account is accepted and pinned | ADR-0001 |
