# The method — story → plan → red → green → verify → audit

How this repo is built. It is the method of Stakater's other repositories, codified for example in
`hardened-images/docs/method.md`, adapted to a library of GitHub Actions: the
context-capsule planning doc, the explicit story approval gate, recorded decisions,
test first, and an outer audit loop.

Every practice should be enforced somewhere concrete. Where it is not yet, the table
says so instead of pretending.

## The loop

```mermaid
flowchart LR
  V[Vision and value prop<br/>vision.md] --> S[Story<br/>roadmap.md]
  S -->|approval gate| P[Planning doc<br/>docs/planning/ from TEMPLATE.md]
  P --> R[Red<br/>failing test first]
  R --> G[Green<br/>change to pass the test]
  G --> DoD[Verify<br/>make verify, test workflows, PR]
  DoD --> A[Audit<br/>pins, cooldown, callers, from outside]
  A -->|defects become stories| S
  DEC[ADRs<br/>recorded decisions] -.->|constrain| P
  REF[references.md<br/>prior art] -.->|constrain| DEC
```

- The **inner build loop** (story → plan → red → green → verify) ships one story.
- The **outer evidence loop** (audit → fix stories → re-audit) checks that what we
  claim is still true: a pinned tool gets a CVE, an upstream moves, a caller drifts.

## The practices, and where each is enforced

| Practice | What it looks like here | Enforced by |
|---|---|---|
| Spec first | vision → story → planning doc, in order, before the change | workflow rule in `CLAUDE.md`; planning doc committed before the implementation |
| Recorded decisions | `docs/adr/`, revised with history archived or superseded | ADR-001; review |
| Prior art first | each ADR names the reference it follows, or the gap as a risk | `docs/references.md`; review |
| Story-driven delivery | house format, a **Done:** line, the lifecycle below | roadmap convention; PRs cite the story |
| Test first | a failing test workflow case or `hack/*_test.sh`, then the change | `make verify` via the edit hook (`.claude/settings.json`) and CI (`ci.yaml`); per-action test workflows on every PR |
| Only our actions | no third-party `uses:` anywhere | `hack/check-uses.sh` in `make verify` |
| Outer audit | scheduled check of pins against upstream advisories, of callers against the latest release | **not yet enforced** (story Q.1, Draft) |
| Context persistence | `CLAUDE.md` invariants + context-capsule planning docs | `docs/planning/TEMPLATE.md` |

## Story lifecycle

**📝 Draft** — written so it is not lost; not agreed. It may be re-scoped or killed. →
**👍 Approved** — a human said build it. → **🔨 In progress** — one at a time, end to
end. → **✅ Done** — Done line met, checks green, planning doc linked.

Comply-by-default is the failure mode, so an unapproved story never starts.

Story format: *As a `<role>`, I want `<capability>`, so that `<value>`.* Each story has
a **Done:** line a third party could check.

## The planning doc is a context capsule

`docs/planning/TEMPLATE.md` is the contract: enough context that a cold session, with
no memory and no chat history, can execute the story without re-scouting the repo.

## The outer audit loop, for an actions library

Per release, and on a schedule once Q.1 is built:

1. **Pins are current and safe:** each installer's default and each vendored `UPSTREAM`
   has no known advisory, and no newer release has been waiting past the cooldown.
2. **Vendored code equals upstream** at the recorded commit (CI checks it per PR; the
   audit re-checks `main`).
3. **Callers:** every Stakater workflow uses only `stakater/*`, pinned to a release of
   this repo no more than one minor behind.
4. **The org policy** still allows only `stakater/*` in both organisations.

Misses are grouped into defect families and become stories. A fix declares its
**signature**, the result the next audit should see.

## Invariants of the method

1. **No change without a red test that demanded it.** Where no test can exist, the
   story says so and names the manual verification.
2. **No implementation without a committed plan; no plan without a story; no story
   built without approval.**
3. **Honest over complete.** "Not built", "couldn't verify", "not assessed" beat a
   confident guess.
4. **Docs are the source of truth and move with the change.**
5. **The audit loop closes.**

## Deviation on record

Stories A.1–A.6 (the first 24 actions) were built on 2026-12-04 on the owner's
instruction before this method was in the repo; their planning docs were written after
the implementation and say so. From DX.1 onwards the order above applies.
