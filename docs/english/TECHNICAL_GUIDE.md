# Technical guide — English edition

This guide summarizes the completed investigation in English while preserving original executable evidence. No source data, calculations, hashes, test outputs or execution history were altered by translation.

## 1. Source and business requirements

The supplied workbook has three operational datasets: 253 opportunity detail rows, 867 call rows and 35 channel-quarter activity rows. The tracker must be consolidated by account; performance summaries by source channel, team and data category must be formula-driven. The business recommendation is to scale, test or stop expanding specific channels. Part 2 designs a weekly asynchronous process from prioritized target accounts to discovery meetings through relationship-owner introductions.

Bronze preserves original cell values and provenance rather than silently correcting them. The workbook is retained because CSV is not a faithful substitute for all Excel metadata.

## 2. Profiling and data quality

- **Identity and grain:** 160 distinct opportunity IDs across 83 accounts. No ID spans multiple accounts. There are 34 multirow IDs and 32 multicategory IDs. Seven repeated ID/category pairs have different integration models; all 253 ID/category/integration triples are unique in this extract.
- **Values:** The raw annual deal-value sum is 101,525,276; consolidation once per opportunity yields 57,423,170. No nonblank numeric value conflicts were found within IDs. This is estimated annual licensing agreement value, not realized revenue.
- **Stage conflicts:** Five IDs have both Closed Won and Closed Lost detail rows. Without stage history, their consolidated analytical status remains Ambiguous. Their combined value is 974,667. Do not choose a winning or losing row arbitrarily.
- **Call identity:** 500 identified calls have unique IDs; 367 rows lack ID, account and owner. Four dates are invalid, including one identified call. Strict eligibility leaves 499 calls and 368 retained exceptions. Date-only matching cannot recover an identity.
- **Temporal validity:** Two invalid contract start dates, one invalid evaluation end date and three reversed valid-date pairs were identified. Preserve original text; do not impute or swap dates. Four Won detail rows lack a valid ordered contract duration. Contract dates do not measure sales-cycle length.
- **Completeness:** 17 IDs lack a Partnerships Owner and four lack a Data Strategy Owner; no value is recoverable within the same ID. Preserve role-specific absence. One anomalously formatted opportunity ID must not be merged with a similar-looking ID.
- **Channel activity:** 35 unique channel-quarter records, seven channels across five quarters. Seven global IQR outreach extremes were retained; one zero denominator is legitimate. The most recent quarter may be incomplete. No acquisition or closing dates support cohort attribution.
- **Input gate:** 19 documented rules define controlled transformations and remaining restrictions. Two analytical uses are eligible, 15 conditional and four blocked. Do not infer external data accuracy from internal tests.

See the [quality gate evidence](../quality_gate/README.md) and [individual quality investigations](../../README.md#english-reading-guide).

## 3. Silver

| Table | Grain | Rows |
|---|---|---:|
| opportunity_detail | Opportunity ID, category, integration | 253 |
| opportunity | Opportunity ID | 160 |
| opportunity_category | Distinct ID/category association | 246 |
| call_data | Source row | 867 |
| call_exceptions | Ineligible call source row (subset) | 368 |
| channel_activity | Channel and quarter | 35 |

Raw fields, source row numbers, source sheet and hashes support lineage. Valid analytical dates are typed; invalid dates remain in raw fields and flags. Annual values use Decimal precision. Status conflicts remain separate. The call cutoff is November 30, 2026; windows exclude the lower boundary and include the cutoff. Six- and twelve-month eligible call counts are 242 and 499.

All 80 construction checks and 172 independent exit checks passed. Rebuilds preserved Parquet and manifest hashes. The exit gate compared 25 source fields with the supplied workbook and confirmed that the six published tables remained consistent. This does not establish external CRM accuracy.

[Silver validation](../silver/SILVER_VALIDATION.csv) · [Exit rules](../silver_exit_gate/EXIT_RULE_REGISTER.csv) · [Exit KPI matrix](../silver_exit_gate/EXIT_KPI_MATRIX.csv)

## 4. Dimensional model

Kimball's process-first design uses distinct grains and conformed dimensions. The opportunity fact represents observed state rather than a historical snapshot series; calls are transactions; acquisition activity is aggregated quarterly flow.

| Dimension | Members |
|---|---:|
| Account | 83 |
| Channel | 7 |
| Team | 5 |
| Category | 19 |
| Owner | 30 (29 labels plus unknown key 0) |
| Status | 4 |
| Date | 1,095 (2025–2027) |
| Quarter | 5 |

| Fact or bridge | Grain | Rows |
|---|---|---:|
| fact_opportunity | Opportunity ID | 160 |
| fact_call | Eligible call ID | 499 |
| fact_channel_activity | Channel-quarter | 35 |
| bridge_opportunity_category | Opportunity ID/category | 246 |

```mermaid
erDiagram
 DIM_ACCOUNT ||--o{ FACT_OPPORTUNITY : account
 DIM_ACCOUNT ||--o{ FACT_CALL : account
 DIM_CHANNEL ||--o{ FACT_OPPORTUNITY : source
 DIM_CHANNEL ||--o{ FACT_CHANNEL_ACTIVITY : source
 DIM_TEAM ||--o{ FACT_OPPORTUNITY : team
 DIM_STATUS ||--o{ FACT_OPPORTUNITY : status
 DIM_OWNER ||--o{ FACT_OPPORTUNITY : owner_roles
 DIM_OWNER ||--o{ FACT_CALL : call_owner
 DIM_DATE o|--o{ FACT_OPPORTUNITY : contract_dates
 DIM_DATE ||--o{ FACT_CALL : call_date
 DIM_QUARTER ||--o{ FACT_CHANNEL_ACTIVITY : quarter
 FACT_OPPORTUNITY ||--|{ BRIDGE_OPPORTUNITY_CATEGORY : id
 DIM_CATEGORY ||--o{ BRIDGE_OPPORTUNITY_CATEGORY : category
```

Surrogate keys are deterministic for the fixed extract; incremental updates must preserve established key mappings. Date and quarter keys encode calendar values. Role-playing dimensions distinguish owner roles and date roles. The original opportunity and call IDs are degenerate dimensions. Owner names are observed labels, not verified master identities. Missing owners map to key zero; missing optional contract dates remain NULL. No SCD2 history is fabricated.

### Safe aggregation contracts

Aggregate independent facts before combining them by conformed dimensions. The category bridge records membership, not allocated economic value. Selecting multiple categories requires a distinct ID set or semijoin. Do not use SUM(DISTINCT annual_deal_value), because separate deals may have the same amount. Summing category rows gives 246 associations and 97,404,675 attributed value, versus the direct totals of 160 IDs and 57,423,170. Category calls use distinct associated accounts; 1,374 summed category calls are not 499 direct calls. Calls are not attributed to individual opportunities.

The integrated audit checked 12 published Parquet tables, 16 foreign-key relationships, zero orphan records and 693 assertions. It compared 191 category sets to Silver, including all 171 category pairs. Original PK/FK constraints were enforced in DuckDB during construction; Parquet requires separate validation.

[Dimension tests](../dimensional_model/dimensions/DIMENSION_VALIDATION.csv) · [Fact tests](../dimensional_model/facts/FACTS_VALIDATION.csv) · [Model audit](../dimensional_model/validation/MODEL_VALIDATION.csv)

## 5. Data marts and workbook

Five consumption tables: account_tracker (83 rows), opportunity_detail (160), channel_performance (7 channels plus total), team_performance (5 teams plus total), category_performance (19 categories plus total). Every segment and total was independently reconciled against Silver; 1,481 checks passed.

Win Rate = Won / (Won + Lost), excluding five ambiguous IDs from the classified denominator. The observed total is 36/137 = 26.28%; extreme ambiguity scenarios are 25.35% and 28.87%. Live Evaluations counts observed evaluation status; estimated annual evaluation pipeline is 976,508. Estimated annual won value is 15,989,661. Won value per meeting uses independent aggregates, not a cohort conversion or causal ROI. Rates are ratios of sums; category totals must come directly from facts.

The final workbook uses formulas over the validated input snapshot, not copied mart totals. It has 12 tabs, 9,897 formulas, and 2,401 reconciled result cells. Missing-owner counting was corrected after a first reconciliation revealed discrepancies. Formula evaluation was performed with a spreadsheet calculation engine; native Excel/Sheets recalculation is not independently tested. Refreshing source data or membership associations requires regenerating the inputs and reference audit. 

[Mart SQL](../marts/MARTS_BUILD.sql) · [Mart validation](../marts/MARTS_VALIDATION.csv) · [Channel performance](../marts/CHANNEL_PERFORMANCE.csv)

## 6. Business decision

Investor Network is the controlled-scale candidate: 7 wins from 9 classified closed IDs, 77.8% win rate and 190,414 estimated won value per meeting. The result remains above the portfolio benchmark after excluding its largest won account, but the sample is small. Internal warm introductions are the highest-priority expansion test. Expert Network, referrals, advisors and conferences should be tested or maintained selectively. Pause incremental expansion of the current Cold Outbound playbook; it accounts for 79.9% of touches, 14.3% of won value and 5 wins from 54 classified closed IDs. Preserve active pipeline and test improved targeting.

Wilson intervals are diagnostic under a hypothetical independence assumption. Repeated accounts, unaligned time windows, uncertain touch comparability and absent cost/capacity data prevent causal conclusions. Controlled pilots should capture costs, effort, dated milestones and mature cohort outcomes.

[English recommendation](../business_analytics/CHANNEL_RECOMMENDATION.md) · [Decision evidence](../business_analytics/CHANNEL_DECISION_EVIDENCE.csv)

## 7. Operating cadence

One asynchronous Asana queue, owner-specific email digests and copy-ready introduction drafts. Keep account fit separate from verified relationship access. Partnerships validates research, owns the next action and handles follow-up. Relationship owners personally send their introductions. Initial pilot limits: one active request per account/use case and up to three new requests per owner per week, subject to capacity. Reminders and closeout rules handle stale paths; verified backups or recycling prevent indefinite pending requests. Track confirmed sends separately from requests, and booked discovery separately from held discovery. Review cohort-based metrics weekly.

The design draws on CXL ICP modeling and account-based list-building methods adapted to data suppliers. Limits and deadlines are proposed pilot assumptions, not approved company policies. No live outreach or automation was deployed.

[English rollout email](../operating_cadence/ROLLOUT_EMAIL.md) · [English design rationale](../operating_cadence/DESIGN_RATIONALE.md)

## 8. AI usage and limitations

The candidate directed the project, guided the analytical investigation and reviewed methodological decisions with ChatGPT as technical assistance. AI supported code, formulas, analysis, documentation and cadence design. Outputs were subjected to data-quality, integrity, reconciliation and sensitivity checks. Results still require commercial judgment and source-owner confirmation. The original notebooks, code and evidence retain the language used during execution. This English guide does not imply all historical materials have been translated or rerun.
