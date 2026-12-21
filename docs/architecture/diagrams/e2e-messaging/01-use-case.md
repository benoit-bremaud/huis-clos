# Use-case diagram — e2e-messaging — MVP goals

> **Feature**: issue #37 — [MVP scope](../../../mvp-scope.md)
> **Related ADRs**: ADR-0001, ADR-0002 (issue #61)

## Context

Actor goals for the MVP (identity, 1-1 chat, circles), grouped by domain.
Does not show which component implements them (see `02-component.md`).

## Diagram

```mermaid
flowchart LR
    user(["👤 Member"])
    admin(["👤 Circle owner"])

    subgraph Identity
        UC1([Create key-based identity])
        UC2([Verify a contact's safety number])
        UC3([Add a contact by QR code])
        UC11([Review a contact's key change])
    end

    subgraph Conversation
        UC4([Send an encrypted message])
        UC5([Read a conversation])
    end

    subgraph Circles
        UC6([Create a circle])
        UC7([Invite a member to a circle])
        UC8([Remove a member from a circle])
        UC9([Publish an encrypted post])
        UC10([Read circle posts])
    end

    user --> UC1 & UC2 & UC3 & UC4 & UC5 & UC9 & UC10 & UC11
    admin --> UC6 & UC7 & UC8
    admin -. specialises .-> user
    UC3 -. include .-> UC2
    UC2 -. "extend (invitee unverified)" .-> UC7
    UC11 -. "extend (contact key changed)" .-> UC4
    UC11 -. "extend (member key changed)" .-> UC9
    UC11 -. "extend (invitee key changed)" .-> UC7
```

## Notes

- Mermaid has no native use-case notation; ellipses (`([ ])`) stand for use cases.
- Receiving a message is a trigger, not a goal: it is covered by *Read a conversation*.
- The server is not an actor: it is a system component.
- *Review a contact's key change* (UC11, #61) extends sending, posting and inviting: when a
  contact's identity key changes, sending is blocked until the member verifies the new safety
  number (ADR-0001). Verification (UC2) extends an invite when the invitee is unverified.
  *Add a contact by QR code* (UC3) scans a contact card in person and includes UC2. Flows:
  `03-sequence-verify-contact.md`, `03-sequence-add-circle-member.md`.
