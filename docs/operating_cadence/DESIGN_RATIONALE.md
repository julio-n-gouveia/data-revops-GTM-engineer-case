# Part 2 — Design rationale and source mapping (working notes, not the rollout email)

Source: Senior Revenue Operations Associate Exercise, Part 2, lines 143–177. Required output is a rollout email, not a deck. Constraints: asynchronous coordination, only relationship owners send their own introductions, hundreds of targets/dozens of owners, existing Asana/Google Docs/email preferred, explicit exceptions and automation.

CXL sources actually consulted:
- Eric Linssen, ICP Modelling and Targeting with AI (Course Deck(2).pptx), Define/Translate/Test/Improve, lines 212–222; account engagement plays and weekly iteration, lines 634–646.
- Steve Armenti, ABM List Building with AI (M24 - Course Deck.pptx), data-first lookalikes and signals, lines 48–68; fit/conversion potential and buying group mapping, lines 71–85; influence mapping and stakeholder prioritization, lines 381–395.

Adaptation: these courses address buyer acquisition. Here the target is a prospective data supplier. Use historical agreements as fit evidence, not revenue; no verified firmographics or connection graph supplied. The existing prioritized target list is input. Enrich and learn fit as data arrives; do not claim a trained ICP score. Fit/data relevance, timing and connection access are separate axes. Historical investor/internal signal motivates a reversible pilot, not proof of marginal ROI.

Proposed architecture:
```mermaid
flowchart TD
 A[Prioritized target accounts] --> B[Fit and timing research]
 B --> C[Verified relationship paths]
 C --> D[Capacity and deduplication queue]
 D --> E[Owner-specific digest + draft]
 E --> F{Owner personally sends?}
 F -->|Confirmed| G[Partnerships follows up]
 F -->|No / timeout| H[Close or defer path]
 H --> I{Verified backup?}
 I -->|Yes| D
 I -->|No| J[Recycle target]
 G --> K[Discovery booked]
 K --> L[Discovery held]
 L --> M[Qualified opportunity process]
 D --> N[Weekly async metrics]
 L --> N
 H --> N
 N --> B
```

Concept: work-in-progress (WIP) limits protect scarce relationship-owner capacity. One active request per target/use case, a provisional three-new-requests-per-owner weekly cap subject to existing outstanding load, and owner-specific bundling. Caps and reminder intervals are proposed operating assumptions, not CXL benchmarks or approved company SLAs. One target may have several candidate paths, but only one active path by default. Stable account/use-case and path IDs support idempotent updates. Asana master; email for action; Docs for draft; read-only report for visibility. No live implementation, personal outreach or CRM action authorized.

Acceptance checks: one active route, no duplicate sends, only confirmed owner-sent introductions counted, booked vs held distinct, five/ten-business-day exception logic, no-contact global suppression, ownership and next action visible, alternative route or recycle, cohort denominators documented, failure handling and pilot before scale.
