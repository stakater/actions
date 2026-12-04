# <Story code> — <short title>

<!--
The planning doc is a CONTEXT CAPSULE (docs/method.md): a cold session with no
memory and no conversation history must be able to execute this story from this
file alone, without re-scouting the repo. Fill every section; write "none"
rather than deleting one. An explicit "none" is information, an absent section
is a question. Delete this comment block in the real doc.
-->

Story: `docs/roadmap.md` <Story code> (status must be 👍 Approved before this
doc is implemented). Driver: <the need, audit finding or review comment that
prompted it, with ids or links>.

## Why (one paragraph)

<What breaks or is missing today, for whom, and why now.>

## Governing constraints

<The ADRs and CLAUDE.md invariants this change must respect, by number, with
one clause each on how they apply here. E.g. "ADR-004: the new installer pins a
sha256 per version and architecture, cross-checked with the upstream's checksums.">

## Prior art

<The reference in `docs/references.md` this change follows. If there is none,
say so and state the risk.>

## Design

<The change, with exact paths: which `<name>/action.yml` inputs and outputs,
test workflows, `hack/` scripts. Which callers use it and how (read them first).
State explicitly what is NOT changing and what is not supported.>

## Checks (red first)

<The failing checks to write BEFORE the change: the file, the level (static,
unit, action) and the behaviour each one pins, including the negative cases and
the reason each must fail for. Where no automated check is possible, name the
manual verification and who runs it.>

## Human steps and outward-facing actions

<Anything an agent must not do: repository or org settings, CODEOWNERS teams,
cutting a release, merging without the required review. Say who does each and
what they hand back.>

## Out of scope

<What this story deliberately does not do, and where that work lives instead:
a follow-up story code, an ADR to write first, or an accepted limitation with
its consequence stated.>

## Done means

<Restate the roadmap Done line, plus anything mechanical: checks green, docs
updated (which ones), ⚠️ items resolved or still open, fix signature declared
if this is an audit fix.>
