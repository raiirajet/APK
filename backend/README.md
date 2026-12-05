# CONQARO online staging foundation (0.8.18 preparation)

**Not live or production-ready.** Existing Android APK stays in local/demo mode. No real project, credentials, deployment or online client integration is assumed.

## What is implemented in the migration
Private authoritative player accounts, approved H3 plot records, hero instances, stationing, resource balances, cooldowns, battle receipts and private inbox. Supabase Auth JWT identifies an email-confirmed, explicitly enabled staging user. No direct table access for clients. Read-only own state and public defense RPCs, revision-checked stationing, server-calculated remote battle, atomic costs and ownership, 24h protection/cooldown, two-sided injuries, hospital bonus, idempotent request IDs. Global transaction lock is deliberately conservative for staging. No local GPS attacks.

## Setup
1. Create a separate Supabase staging project, choose region and enable real email verification. Configure email templates/rate limits. Never put service-role key in APK.
2. Review migration and run backend CI. Apply only the migration in supabase/migrations to that new project, using Supabase SQL Editor or CLI. Never apply backend/test_auth_stub.sql to Supabase.
3. Create two test Auth users with verified emails. Provision corresponding enabled player rows, starter heroes and geographically reviewed plot records through trusted admin SQL. Plot blocked defaults true; never enable unreviewed plots. The test fixture uses synthetic IDs and must never be imported to a real game.
4. Connect a separate Android online mode to project URL and publishable key with real login/session handling. Do not import local gold, heroes, password digests, demo or plot ownership. Keep offline mode separate. Use conq_me, conq_defense, conq_station and conq_remote_attack with server responses; use unique request UUID and same payload on retry. For staging only.
5. Test on two independent phones, concurrency, reconnect and backgrounding. Public launch is gated on independent security review, production geographic validation (H3 + authoritative geofencing), anti-abuse/rate limiting, trusted provisioning/claim/economy, verified GPS protocol, scalable locking, server-side army templates/upgrades/transfers, map query pagination, push notifications (inbox is not push), backups/restore, observability and privacy/retention controls. Existing local minigame duels and full economy are not yet ported.

## CI
Standalone PostgreSQL 16 with test-only Auth shim applies migration and exercises two identities, foreign hero rejection, reserve privacy, exact combat, repeated request, debit and ownership, offline inbox, anonymous permissions. This is not a substitute for tests against actual Supabase JWT/Auth or concurrent production traffic.

## Security boundary
Only server operations determine stats, currency, clock and ownership. A compromised client cannot write private tables through normal API roles. Global advisory lock covers these two mutation RPCs only; trusted admin operations must also serialize or be disabled during play. No client-controlled geographic proof is accepted. No existing local accounts are silently migrated.

## Delayed campaign staging extension (RC31)

After the first migration, apply `20261205083000_campaign_queue.sql`. It revokes client access to the immediate attack RPC and adds `conq_announce_attack` and `conq_campaign_orders`. Costs are debited into a conceptual escrow at announcement. Unit locks are globally unique. The private `resolve_due_campaign(25)` function is designed for a trusted DB-owner scheduler; **no scheduler is installed by this migration**. In staging configure a privileged job to call it once per minute only after review. No client may choose time or call the worker. Until the job is deployed, overdue defense changes are refused, so no late defense can occur. The worker uses the same combat formula as the first migration, with healing and protection measured from the deadline. Raid transfers bounded gold; sabotage records an expiry but passive income is not yet implemented server-side. No client integration, recruitment, march RPC, or online challenge negotiation yet. Tests exercise authorization, replay-safe escrow, global locks, defense preparation and late cutoff, no early resolution, exactly-once processing and ownership. This remains a staging prototype; no production deployment or approval.
