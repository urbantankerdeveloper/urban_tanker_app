# ADR 0004: Parallel vendor and independent-driver offers

- Status: Accepted for Phase 5 integration
- Decision: Offer orders to vendors and independent drivers in parallel; the
  first valid acceptance wins. Vendor-owned driver assignment remains separate.

The backend currently has no independent driver role or shared acceptance
arbitration. Client realtime behavior must wait for the corresponding approved
server contract, acknowledgements, expiries, and reconnect resynchronization.
