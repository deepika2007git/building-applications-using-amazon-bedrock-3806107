# Journal Entry (J/E) Approval Hierarchy Redesign

## Functional & Technical Design

**Status:** Draft for stakeholder review  
**Version:** 1.0  
**Scope:** Replace director-only J/E approval (with standing manager proxies) with direct unit-lead approval authority and time-bound backup coverage.

---

## 1. Executive Summary

### 1.1 Problem
Today only directors hold formal J/E approval authority. In practice, many managers approve as standing director proxies. That creates:

- Misaligned accountability (approvals attributed to directors who did not review)
- Weak audit clarity on who actually decided
- Over-broad proxy access across a director’s full queue
- Operational friction (login-as-proxy patterns, unclear ownership of aging items)

### 1.2 Target State
Grant **primary J/E approval authority to designated unit leads**, scoped to their organizational / cost-center ownership. Use **managers only as time-bound backups/proxies of unit leads**, not as standing proxies of directors. Retain **directors / controllers for thresholds, exceptions, and escalation**.

### 1.3 Design Principles
1. **Authority follows accountability** — the person who owns the unit’s books approves its JEs.
2. **Least privilege** — approval scope is limited by org, amount, JE type, and risk class.
3. **Proxy is coverage, not role** — proxies are temporary, named, and fully audited.
4. **System enforces policy** — SoD, thresholds, and routing are workflow/config controls, not informal practice.
5. **Close calendar aware** — SLAs and escalation tighten during soft/hard close.

---

## 2. Current vs Future State

| Dimension | Current | Future |
|-----------|---------|--------|
| Primary approver | Director | Designated unit lead |
| Day-to-day actor | Manager as director proxy | Unit lead (or unit-lead backup when active) |
| Proxy model | Standing, often broad | Time-bound, named, scoped |
| Director role | Nominal owner of all approvals | Exception / threshold / escalation owner |
| Queue ownership | Director queue, accessed via proxy | Unit-lead queue as system of record |
| Audit attribution | Often director identity via proxy session | Actual approver + capacity (primary / backup / escalated) |
| Scope control | Informal / proxy-dependent | Org + amount + JE type matrix |

---

## 3. Functional Design

### 3.1 Roles & Personas

| Role | Description | Approval capacity |
|------|-------------|-------------------|
| **Preparer** | Creates / submits JEs | None (cannot approve own JE) |
| **Unit Lead (Primary Approver)** | Accountable owner for one or more units / cost centers | Approve within authority matrix |
| **Backup Approver (Proxy)** | Named coverage for a unit lead during absence | Approve only for assigned unit lead(s), only while assignment is Active |
| **Director** | Organizational oversight | Approve when amount/type requires director level; receive escalations |
| **Controller / Finance Governance** | Policy owner | Configure matrix, thresholds, SoD overrides (with dual control); approve designated high-risk types |
| **System Admin (IT)** | Technical configuration | Maintain workflow/config; no business approval authority |
| **Internal Audit / SOX** | Oversight | Read-only access to matrix history, approvals, overrides |

### 3.2 Objects & Definitions

- **Unit** — Organizational node used for routing (e.g., department, cost center group, legal entity segment). Each JE header maps to one primary unit for approval routing.
- **Approval Authority Record** — Binding of person → role → unit scope → amount limits → JE type permissions → effective dates.
- **Approval Request** — Workflow instance for one JE (or JE batch, if batching is allowed under policy).
- **Proxy Assignment** — Time-bound delegation from a primary approver to a backup, with optional amount/type narrowing.
- **Escalation Path** — Ordered list of next reviewers when SLA breached or threshold exceeded.

### 3.3 Eligibility Criteria for Manager-Level / Unit-Lead Approvers

A person may be designated as a **unit lead approver** only if all of the following are true:

1. **Role eligibility** — Holds an approved job family/title (or HR attribute) in the “Unit Lead Approver” allowlist.
2. **Org ownership** — Named as accountable owner for the unit(s) in the official org/cost-center ownership register.
3. **Training** — Completed required JE review / SOX / fraud awareness training within the last 12 months (configurable).
4. **Independence** — Not in a conflicting role for the same units (e.g., primary preparer pool for those units without compensating control).
5. **Sponsorship** — Designation approved by Director (or Controller for cross-director units).
6. **Recertification** — Authority reconfirmed at least quarterly and on every org change affecting the unit.

**Disqualification / suspension triggers**

- Training expired
- Role change / termination / leave without backup plan
- SoD violation findings
- Authority abuse / override rate above governance threshold
- Manual suspension by Controller

### 3.4 Authority Matrix (Business Rules)

Authority is evaluated as the intersection of:

```
Person ∩ Unit ∩ JE Type ∩ Amount Band ∩ Risk Flags ∩ Effective Dates ∩ Active Status
```

#### 3.4.1 Illustrative amount bands (configurable by legal entity / ledger)

| Band | Amount (absolute value, functional currency) | Default approver | Additional required |
|------|-----------------------------------------------|------------------|---------------------|
| A | ≤ $25,000 | Unit lead | — |
| B | > $25,000 and ≤ $100,000 | Unit lead | Director notification (non-blocking) optional by policy |
| C | > $100,000 and ≤ $500,000 | Unit lead **and** Director (sequential or parallel dual-approval) | — |
| D | > $500,000 | Director **and** Controller | — |

> Final thresholds are finance policy inputs; the design supports multi-band configuration per company code / ledger.

#### 3.4.2 JE type / risk overlays

Certain types always escalate regardless of amount, for example:

- Manual balance-sheet reclass above policy threshold
- Intercompany / related-party
- Revenue recognition adjustments
- Prior-period adjustments
- Suspense / clearing account usage
- Entries touching restricted accounts (configurable account ranges)
- Post-close / late adjustments during hard close

#### 3.4.3 Unit scoping rules

- JE routes to the **primary unit** derived from balancing segment / cost center / profit center mapping rules.
- Multi-unit JEs: route to **lead unit** (largest absolute amount) with **secondary unit lead acknowledgment** if secondary exposure exceeds Band B (configurable).
- Cross-entity JEs: require Controllership path in addition to unit lead.

### 3.5 End-to-End Functional Flows

#### 3.5.1 Happy path — unit lead approval

```
Preparer submits JE
  → System validates completeness / SoD / account rules
  → Resolve primary unit + amount band + JE type risk
  → Create Approval Request in Unit Lead queue
  → Notify unit lead (and active backup if configured for “notify both”)
  → Unit lead reviews support / comments / attachments
  → Approve or Reject/Return
  → On Approve: post or release to posting engine (per ERP design)
  → On Reject/Return: return to preparer with mandatory reason code + comment
```

#### 3.5.2 Proxy / backup coverage path

```
Unit lead (or admin under policy) creates Proxy Assignment
  → Start/end datetime, backup person, optional narrowed limits
  → System validates backup eligibility & SoD
  → Assignment becomes Active at start
  → Backup receives queue visibility for covered requests only
  → Approvals stamped: actor=backup, capacity=PROXY_FOR:<unit_lead_id>, assignment_id=...
  → Auto-expire at end (or early revoke)
  → Primary retains concurrent ability to approve unless “exclusive coverage” flag set
```

**Proxy policy rules**

| Rule | Requirement |
|------|-------------|
| Duration | Default max 14 calendar days; Controller approval for > 30 days |
| Scope | Same units as primary, or subset; never broader |
| Limits | Amount/type limits ≤ primary’s limits |
| Standing proxies | Disallowed |
| Cross-unit backups | Allowed only with Director approval and SoD check |
| Self-proxy | Disallowed |
| Nested proxy | Disallowed (backup cannot further proxy) |
| Concurrent actives | Max 2 backups per primary (configurable) |

#### 3.5.3 Dual / sequential approval path (threshold)

```
Request enters Band C/D or risk overlay
  → Stage 1: Unit lead approval
  → Stage 2: Director (and Stage 3 Controller if required)
  → Final release only when all required stages complete
  → Any stage Reject/Return resets or returns per policy (default: return to preparer)
```

#### 3.5.4 Overdue escalation path

```
SLA clock starts at submission (pauses on Return-to-Preparer)
  → T+reminder window: notify primary + active backup
  → T+escalate window: move/copy to next escalation recipient (Director default)
  → T+critical (hard close): Controller queue + daily digest to Finance leadership
  → Escalation does not remove audit of original owner; ownership metadata retained
```

**Illustrative SLAs (configurable by close phase)**

| Phase | Reminder | Escalate to backup (if any) | Escalate to Director | Critical |
|-------|----------|-----------------------------|----------------------|----------|
| Normal month | 24h | 48h | 72h | 5 business days |
| Soft close | 8h | 16h | 24h | 36h |
| Hard close | 2h | 4h | 8h | 12h |

### 3.6 Queue Management

Each approver has:

1. **My Primary Queue** — requests where I am the assigned primary
2. **My Backup Queue** — requests visible only under Active proxy assignments
3. **Escalated to Me** — requests escalated by SLA or manual escalate
4. **Pending My Dual Sign-off** — stage 2/3 items

**Queue behaviors**

- Sort defaults: SLA risk desc, amount desc, submission time asc
- Bulk approve allowed only for Band A + low-risk types + identical template attributes (policy-gated); each item still individually logged
- Claim/lock optional for shared backup queues to prevent double-action
- Filters: unit, preparer, amount band, JE type, aging, risk flags

### 3.7 Notifications

| Event | Primary recipient | CC / optional |
|-------|-------------------|---------------|
| Submitted to queue | Unit lead | Active backup if “notify both” |
| Reminder / aging | Unit lead + active backup | — |
| Escalated | Escalation target | Original unit lead |
| Approved | Preparer | Requestor / watcher list |
| Rejected / returned | Preparer | Unit lead |
| Proxy assignment activated / expired | Primary + backup | Director (for long-duration) |
| Threshold dual-approval needed | Next-stage approver | Prior-stage approver |
| Training / authority expiring | Approver | Director / matrix owner |

**Channels:** in-app queue badge, email, optional Teams/Slack webhook.  
**Preference:** queue is system of record; email is alert only (deep link to request).

### 3.8 Segregation of Duties (SoD)

Hard blocks (system-enforced):

1. Preparer ≠ Approver for the same JE
2. Backup who prepared the JE cannot approve it (even under proxy)
3. User cannot approve JE that reverses / references their own unposted package without secondary review
4. Matrix maintainers cannot unilaterally grant themselves Band C/D authority (dual control on matrix changes)
5. No approval while user status = Terminated / Disabled / Suspended

Soft warnings (override with reason + second approver if policy allows):

- Approver and preparer in same small team below minimum staffing threshold
- Unusual after-hours approval patterns (reporting signal)

### 3.9 Rejection, Withdrawal, and Resubmission

| Action | Who | Effect |
|--------|-----|--------|
| Return to preparer | Approver | Status=Returned; SLA paused; comments mandatory |
| Withdraw | Preparer (if not in dual-stage finalization) | Cancels request; audit retained |
| Resubmit | Preparer | New request version linked to prior; routing re-evaluated (org/amount may have changed) |
| Cancel after approval | Controlled reversal JE process (out of scope detail) | Separate workflow |

### 3.10 Reporting & Controls Monitoring

Operational:

- Open approvals by aging bucket and close phase
- Proxy usage rate (% approved under proxy capacity)
- Escalation rate and mean time to approve (MTTA)
- Throughput by unit lead

Compliance:

- Authority matrix point-in-time report
- Approvals outside primary capacity (proxy / escalated)
- SoD exception log
- Dual-control matrix change log
- Period attestation: “matrix complete & accurate as of close”

### 3.11 Period Attestation (Functional Control)

Before hard close certification:

1. Matrix owner attests all unit lead designations current
2. All Active proxy assignments reviewed (expire or Controller-approve extension)
3. Open Band C/D items listed for Controllership
4. Evidence packaged for SOX / external audit

### 3.12 Out of Scope (v1 assumptions)

- Changing JE preparation/import mechanics
- Replacing the ERP posting engine
- Non-JE approval workflows (AP invoices, purchase orders), except shared identity/SoD services where reusable
- Mobile-native approval UX (responsive web sufficient for v1)

---

## 4. Technical Design

### 4.1 Architecture Overview

```
┌──────────────────────┐     ┌─────────────────────────┐
│  ERP / GL (source)   │────▶│  JE Approval Service     │
│  (SAP/Oracle/etc.)   │◀────│  (workflow + policy)     │
└──────────────────────┘     └───────────┬─────────────┘
                                         │
         ┌───────────────────────────────┼───────────────────────────────┐
         ▼                               ▼                               ▼
┌─────────────────┐           ┌─────────────────┐             ┌─────────────────┐
│ Identity / HR   │           │ Notification    │             │ Audit / SIEM    │
│ (IdP, HRIS)     │           │ (email, Teams)  │             │ (immutable log) │
└─────────────────┘           └─────────────────┘             └─────────────────┘
         ▲
         │
┌─────────────────┐           ┌─────────────────┐
│ Admin Console   │──────────▶│ Approver UI     │
│ (matrix, proxy) │           │ (queues)        │
└─────────────────┘           └─────────────────┘
```

**Recommended deployment pattern**

- **Approval Service**: API + workers (containerized), owning workflow state
- **Policy Engine**: rules evaluation (amount/type/unit/SoD) versioned and testable
- **Persistence**: relational DB for transactional state; append-only audit store
- **Integration**: event/message bus or ERP APIs for submit / decision / post callbacks
- **UI**: web app (or ERP Fiori/Page embedded) consuming Approval APIs

If ERP-native workflow (e.g., SAP FlexiWorkflow / Oracle BPM) is mandatory, implement the same logical model inside that engine; keep an external **Authority Matrix Service** if ERP config cannot express proxy effective dating and attestation cleanly.

### 4.2 Logical Components

| Component | Responsibility |
|-----------|----------------|
| **Ingestion Adapter** | Receives JE submitted events from ERP; normalizes payload |
| **Routing Engine** | Resolves unit, band, stages, assignees |
| **Policy Engine** | Evaluates eligibility, SoD, thresholds, risk overlays |
| **Workflow Engine** | State machine for request lifecycle |
| **Delegation Manager** | Proxy assignment CRUD, activation, expiry jobs |
| **Queue API** | Query/filter/act on worklists |
| **Notification Service** | Templates + channel delivery + preference rules |
| **Escalation Scheduler** | SLA timers, close-phase calendars, escalate actions |
| **Matrix Admin API** | Authority records with dual-control publish |
| **Audit Writer** | Immutable event log for every decision/config change |
| **Reporting Mart** | Nightly sync for dashboards / SOX evidence |

### 4.3 Lifecycle State Machine

```
Draft(ERP) → Submitted → PendingApproval → (PendingNextStage)* → Approved → Released/Posted
                         ↘ Returned → (Preparer's Draft) → Resubmitted → PendingApproval
                         ↘ Withdrawn
                         ↘ Escalated (still PendingApproval with escalated assignee)
                         ↘ RejectedFinal (rare; usually Returned)
```

**Guards**

- Transition to Approved requires all required stages COMPLETED
- Transition to Released requires ERP acceptance ack
- Any action requires actor authorization check at time of action (not only at assignment time)

### 4.4 Data Model (Logical)

#### 4.4.1 Core tables

**authority_assignment**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID | PK |
| person_id | string | IdP subject / employee id |
| role_code | enum | UNIT_LEAD, DIRECTOR, CONTROLLER |
| unit_id | string | FK to unit |
| amount_limit | decimal | Max absolute approve amount |
| currency | char(3) | Functional currency basis |
| je_type_allowlist | jsonb | Null = all non-restricted |
| risk_overlay_allowlist | jsonb | Optional |
| effective_from / effective_to | timestamptz | |
| status | enum | DRAFT, ACTIVE, SUSPENDED, EXPIRED |
| approved_by | string | Sponsor |
| version | int | Optimistic lock |
| published_by / published_at | | Dual-control publish metadata |

**proxy_assignment**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID | PK |
| primary_person_id | string | |
| backup_person_id | string | |
| unit_scope | jsonb | Subset of primary units |
| amount_limit | decimal | ≤ primary |
| start_at / end_at | timestamptz | |
| status | enum | SCHEDULED, ACTIVE, EXPIRED, REVOKED |
| exclusive_coverage | bool | If true, primary queue suppressed for backup-visible items |
| created_by / reason | | |

**approval_request**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID | PK |
| je_document_id | string | ERP doc number / GUID |
| je_version | int | Increments on resubmit |
| company_code / ledger | string | |
| primary_unit_id | string | |
| amount_abs | decimal | |
| currency | char(3) | |
| je_type | string | |
| risk_flags | jsonb | |
| preparer_id | string | |
| status | enum | See state machine |
| close_phase_at_submit | enum | NORMAL, SOFT, HARD |
| sla_due_at | timestamptz | |
| created_at / updated_at | timestamptz | |

**approval_stage**

| Column | Type | Notes |
|--------|------|-------|
| id | UUID | PK |
| request_id | UUID | FK |
| stage_no | int | 1..n |
| required_role | enum | UNIT_LEAD, DIRECTOR, CONTROLLER |
| assigned_person_id | string | Resolved assignee |
| status | enum | PENDING, APPROVED, REJECTED, SKIPPED |
| completed_by | string | Actual actor |
| completion_capacity | enum | PRIMARY, PROXY, ESCALATED |
| proxy_assignment_id | UUID | Nullable |
| decision_comment | text | |
| completed_at | timestamptz | |

**approval_action_audit** (append-only)

| Column | Type | Notes |
|--------|------|-------|
| id | UUID | PK |
| request_id / stage_id | UUID | |
| actor_id | string | |
| action | enum | SUBMIT, APPROVE, RETURN, ESCALATE, WITHDRAW, REASSIGN... |
| capacity | enum | PRIMARY, PROXY, ESCALATED, SYSTEM |
| before_state / after_state | jsonb | |
| client_meta | jsonb | IP, session, auth method |
| at | timestamptz | Server time |

**policy_config** / **close_calendar** / **notification_outbox** — supporting configuration and reliable delivery.

### 4.5 Routing Algorithm (Pseudocode)

```
function route(je):
  unit = resolvePrimaryUnit(je)
  band = resolveAmountBand(je.amount_abs, je.company_code)
  risk = evaluateRiskOverlays(je)
  stages = buildStages(band, risk)  # e.g., [UNIT_LEAD] or [UNIT_LEAD, DIRECTOR]

  for stage in stages:
    candidates = activeAuthority(role=stage.role, unit=unit, at=now)
    assignee = selectAssignee(candidates, rules=round_robin_or_named_owner)
    assert assignee != je.preparer
    createStage(assignee)

  sla = computeSla(now, closePhase(now, je.company_code))
  createRequest(...)
  enqueueNotifications(...)
```

**Assignee selection**

1. Prefer explicitly named unit owner in `authority_assignment`
2. If multiple UNIT_LEAD records for same unit: use designated “primary owner” flag; others are overflow only under escalation policy
3. At action time, re-check Active proxy to allow backup to act

### 4.6 Authorization Model

- Authentication via enterprise IdP (SAML/OIDC)
- Authorization = RBAC (app roles) + ABAC (unit/amount/type/time)
- Decision API evaluates:

```
canApprove(actor, request):
  if actor == preparer: deny
  if actor is assigned primary for pending stage and authority active: allow (PRIMARY)
  if actor has ACTIVE proxy for assigned primary covering unit/amount/type: allow (PROXY)
  if request escalated_to == actor: allow (ESCALATED)
  else deny
```

All allow paths emit capacity into audit.

### 4.7 API Surface (Illustrative)

**Approver**

- `GET /queues/me?view=primary|backup|escalated`
- `GET /requests/{id}`
- `POST /requests/{id}/approve` `{comment?, otp?}`
- `POST /requests/{id}/return` `{reasonCode, comment}`
- `POST /requests/{id}/escalate` `{target?, comment}` (manual; policy-gated)

**Delegation**

- `POST /proxies` `{backupId, start, end, units?, amountLimit?, reason}`
- `POST /proxies/{id}/revoke`
- `GET /proxies?personId=&status=`

**Admin / Governance**

- `POST /authority` (draft)
- `POST /authority/{id}/submit-for-publish`
- `POST /authority/{id}/publish` (second actor)
- `GET /authority/as-of?at=ISO8601`
- `POST /attestations/period-close`

**Integration**

- `POST /integrations/je-submitted` (ERP → service)
- `POST /integrations/decision-callback` (service → ERP) / outbound events: `je.approved`, `je.returned`

Idempotency keys required on all integration POSTs.

### 4.8 Integration Contracts

#### ERP → Approval Service (`je-submitted`)

```json
{
  "eventId": "uuid",
  "jeDocumentId": "10001234",
  "companyCode": "1000",
  "ledger": "0L",
  "preparerId": "E12345",
  "amountAbs": 48210.55,
  "currency": "USD",
  "primaryUnitId": "CC-4400",
  "lines": [{"account":"500100","costCenter":"4400","amount":48210.55}],
  "jeType": "MANUAL_ACCRUAL",
  "supportRefs": ["s3://.../invoice.pdf"],
  "submittedAt": "2026-08-24T18:00:00Z"
}
```

#### Approval Service → ERP (`decision`)

```json
{
  "eventId": "uuid",
  "jeDocumentId": "10001234",
  "decision": "APPROVED",
  "stages": [
    {"stageNo":1,"actorId":"E67890","capacity":"PRIMARY","at":"..."},
    {"stageNo":2,"actorId":"E11111","capacity":"ESCALATED","at":"..."}
  ],
  "correlationId": "approval_request_uuid"
}
```

ERP must reject posting if decision correlation does not match current JE version.

### 4.9 Background Jobs

| Job | Cadence | Behavior |
|-----|---------|----------|
| `activate_proxies` | 1–5 min | SCHEDULED → ACTIVE at start_at |
| `expire_proxies` | 1–5 min | ACTIVE → EXPIRED at end_at; notify |
| `sla_watchdog` | 1–5 min | reminders + escalations |
| `authority_expiry` | hourly | suspend expired training/authority |
| `close_phase_refresh` | hourly | load calendar; adjust open SLA targets if policy says recompute |
| `notification_dispatcher` | continuous | outbox pattern |
| `reporting_sync` | nightly | warehouse extract |

### 4.10 UI Requirements (Functional → UX)

**Approver Worklist**

- Tabs: Primary / Backup / Escalated / Dual Sign-off
- Row chips: band, risk flags, aging, proxy context
- Detail: header, lines summary, attachments, prior comments, SoD warnings
- Actions: Approve / Return / Escalate (if permitted)
- Banner when acting under proxy: “Approving as backup for {Name} until {End}”

**Admin Matrix Console**

- Unit → owners grid
- Draft/publish dual control
- Diff view for changes
- Proxy overview (active/expiring)
- Simulation tool: “Who would approve this JE?”

### 4.11 Non-Functional Requirements

| Area | Target |
|------|--------|
| Availability | 99.9% during business + close windows |
| Decision API latency | p95 < 500 ms for authorize + mutate |
| Queue list latency | p95 < 1s for 500-row page |
| Durability | No lost approval actions; outbox + idempotent ERP callbacks |
| Audit immutability | Append-only; retention ≥ 7 years (policy) |
| Security | Encryption in transit/at rest; least-privilege IAM; admin dual control |
| Scalability | Peak close: support N submissions/min based on entity volume (size in capacity test) |
| Accessibility | WCAG 2.2 AA for Approver UI |
| Observability | Metrics for queue depth, SLA breach, callback failures; tracing on route/decide |

### 4.12 Security & Compliance Controls (Technical)

- Immutable audit stream (WORM storage or hash-chained events)
- Separation of duties in IAM roles (`approver`, `matrix_editor`, `matrix_publisher`, `auditor_readonly`)
- Secrets via vault; no secrets in ERP payloads beyond references
- PII minimization in notifications (JE id + amount band, not full narrative if sensitive)
- Break-glass admin approve disabled by default; if enabled, requires two Controllers + automatic audit alert

### 4.13 Configuration Management

All policy artifacts versioned:

- Amount bands per company code
- Risk overlays / account ranges
- SLA profiles by close phase
- Notification templates
- Role allowlists

Changes follow: **draft → peer publish → effective_from**. Runtime evaluation always uses version effective at **action time**, while routing uses version at **submit time** (store both on request for explainability).

### 4.14 Migration & Cutover Design

#### Phase 0 — Discovery
- Inventory current director proxies and actual approvers (access logs)
- Map units → accountable managers/leads
- Confirm ERP workflow extension points

#### Phase 1 — Matrix foundation
- Load `authority_assignment` for unit leads (Active but not yet routing)
- Dual-control publish process live
- Read-only “who would approve” simulator for Controllership validation

#### Phase 2 — Pilot (one division / company code)
- Route Band A/B to unit leads
- Keep Band C/D on director path
- Convert standing director proxies → unit-lead backups where needed
- Daily metrics review

#### Phase 3 — Expand
- Enable dual-approval bands
- Turn on SLA escalations
- Expire legacy director standing proxies

#### Phase 4 — Decommission legacy
- Remove broad director-proxy entitlements
- Directors remain threshold/escalation only
- SOX evidence pack for new control descriptions

**Rollback:** feature flag `routing.mode = LEGACY_DIRECTOR | UNIT_LEAD_V1` per company code; open requests complete under mode at submission unless Controllership forces re-route.

### 4.15 Test Strategy

| Layer | Focus |
|-------|-------|
| Unit | Policy evaluation, SoD, proxy window math, SLA phase selection |
| Contract | ERP event schemas, idempotency, callback version checks |
| Workflow | State transitions, dual stage, return/resubmit versioning |
| Security | AuthZ matrix tests (primary/proxy/escalated/deny), dual-control publish |
| UAT | Pilot units: volume day + soft close + hard close dress rehearsal |
| SOX | Evidence that standing director proxies no longer approve Band A without unit-lead authority |

### 4.16 Risks & Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Wrong unit mapping | Misrouted approvals | Simulator + pilot; mapping ownership with Finance Systems |
| Unit lead backlog | Close delay | Backups + SLA escalate to Director; workload dashboards |
| Rubber-stamp culture | Control failure | Sampling QA, dual bands, training, metrics on cycle time vs review depth |
| Matrix drift after reorg | Unauthorized/missing coverage | HRIS org-change feed + quarterly attestation + auto-suspend gaps |
| ERP callback failures | Posted without approval or stuck | Idempotent retries; posting hard-stop without valid correlation |
| Proxy misuse | De facto standing delegates | Max duration, nested proxy ban, proxy usage reporting |

---

## 5. RACI (Design & Operating Model)

| Decision / Activity | Unit Lead | Director | Controller | Finance Systems | IT/App Owner | Internal Audit |
|---------------------|-----------|----------|------------|-----------------|--------------|----------------|
| Approve Band A/B JE | A/R | C | C | I | I | I |
| Approve Band C/D JE | R (stage1) | A/R | C/A | I | I | I |
| Designate unit lead authority | C | R | A | C | I | I |
| Publish matrix change | I | C | A | R | C | I |
| Create proxy assignment | A/R | C | C | I | I | I |
| SLA / escalation policy | C | C | A | R | C | C |
| System configuration | I | I | C | A | R | I |
| Control testing | I | I | C | C | C | A |

R=Responsible, A=Accountable, C=Consulted, I=Informed

---

## 6. Open Decisions (Require Stakeholder Input)

1. Exact amount thresholds per company code / currency
2. Dual-approval mode: sequential vs parallel for Band C
3. Whether directors still receive non-blocking visibility on Band B
4. ERP-native workflow vs external Approval Service (platform choice)
5. Multi-unit JE secondary acknowledgment rule
6. Bulk approve allowance boundaries
7. Hard-close SLA values and business-hours vs clock-hours
8. Retention and audit store technology standard
9. Whether exclusive coverage proxies are allowed (primary blocked while backup active)
10. HRIS field(s) that officially identify “unit lead”

---

## 7. Success Metrics

| Metric | Baseline (current) | Target (post-rollout) |
|--------|--------------------|-----------------------|
| % JE approvals under standing director proxy | High (to measure) | < 5% |
| % approvals with capacity=PRIMARY unit lead | Low | ≥ 85% of Band A/B |
| Mean time to approve (normal phase) | TBD | Within SLA for ≥ 95% |
| Escalation rate | TBD | Stable/decreasing after 2 close cycles |
| SoD violations detected post-facto | TBD | Zero material unremediated |
| Matrix attestation on-time | N/A | 100% of entities each close |

---

## 8. Proposed Delivery Work Packages

1. **Policy pack** — thresholds, JE type overlays, SLA calendar, SoD rules (Controller-owned)
2. **Authority matrix + admin UX** — dual-control publish, as-of reporting
3. **Workflow + routing + queues** — core approval service
4. **Proxy/delegation** — effective dating, expiry jobs, UI banners
5. **ERP integration** — submit/decision contracts, posting hard-stop
6. **Notifications + escalation scheduler**
7. **Reporting / SOX evidence mart**
8. **Pilot + training + cutover**

---

## 9. Appendix — Example Decision Record

**Scenario:** Accrual JE, $42,000, unit CC-4400, type MANUAL_ACCRUAL, normal phase, unit lead Alice, backup Bob active.

1. Route → Stage1 UNIT_LEAD assigned Alice; Band B
2. Alice OOO; Bob opens Backup queue
3. `canApprove(Bob)` → PROXY via assignment #P99
4. Bob approves with comment
5. Audit: actor=Bob, capacity=PROXY, proxy_assignment_id=P99, primary=Alice
6. Callback to ERP with correlation; JE released
7. Metrics: counted as proxy approval for Alice’s unit (not as director proxy)

---

## 10. Document Control

| Version | Date | Author | Notes |
|---------|------|--------|-------|
| 1.0 | 2026-08-24 | Design draft | Initial functional + technical design for unit-lead J/E approval hierarchy |
