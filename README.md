# YipitData | Revenue Operations & GTM Engineering Case

**English edition — analytical case study by Julio Cesar Navegantes Gouveia**

This branch presents the complete case through English documentation. The original execution records, notebooks, datasets and validation artifacts remain unchanged for reproducibility; some historical comments and outputs are in Portuguese.

## Executive summary

The exercise consolidates data partnerships opportunities, call records and channel activity into an account tracker, channel/team/category performance summaries, evidence-based channel recommendations and an asynchronous introduction workflow. The required submission consists of an Excel workbook and a PDF; this repository is supplementary technical evidence.

| Result | Observed value |
|---|---:|
| Distinct accounts | 83 |
| Distinct opportunity IDs | 160 |
| Classified wins / losses | 36 / 101 |
| Evaluations / ambiguous opportunities | 18 / 5 |
| Classified win rate | 26.28% |
| Estimated annual won agreement value | 15,989,661 |
| Outreach touches / meetings | 3,016 / 310 |
| Eligible calls, 6 / 12 months | 242 / 499 |

Estimated agreement values are not realized revenue; currency is unspecified. The data do not support causal ROI, CAC, acquisition-cohort conversion, sales-cycle length or current contract retention.

## Architecture

```mermaid
flowchart LR
    A[Source workbook] --> B[Bronze]
    B --> C[Profiling and quality gates]
    C --> D[Silver]
    D --> E[Dimensional Gold]
    E --> F[Five data marts]
    F --> G[Formula-driven Excel]
    F --> H[Channel decisions]
    H --> I[Operating cadence]
```

Python, Pandas, SQL, DuckDB, Parquet, Jupyter, GitHub Actions and Excel. Data investigation and transformation were executed on GitHub-hosted runners. The spreadsheet was assembled and evaluated separately against independently reconciled reference results.

## English reading guide

| Stage | English explanation | Original execution evidence |
|---|---|---|
| Business understanding and ingestion | [Technical guide](docs/english/TECHNICAL_GUIDE.md#1-source-and-business-requirements) | [Bronze notebook](notebooks/EDA.ipynb) |
| Profiling and quality | [Technical guide](docs/english/TECHNICAL_GUIDE.md#2-profiling-and-data-quality) | [Profiling notebook](notebooks/executed/02_data_profiling.executed.ipynb), [quality gate](docs/quality_gate/README.md) |
| Silver | [Technical guide](docs/english/TECHNICAL_GUIDE.md#3-silver) | [Silver notebook](notebooks/executed/04_silver.executed.ipynb), [exit audit](docs/silver_exit_gate/README.md) |
| Dimensional model | [Technical guide](docs/english/TECHNICAL_GUIDE.md#4-dimensional-model) | [Dimensions](notebooks/executed/06_1_dimensions.executed.ipynb), [facts](notebooks/executed/06_2_facts.executed.ipynb), [integrated audit](notebooks/executed/06_3_model_validation.executed.ipynb) |
| Data marts | [Technical guide](docs/english/TECHNICAL_GUIDE.md#5-data-marts-and-workbook) | [Executed notebook](notebooks/executed/07_data_marts.executed.ipynb), [SQL](docs/marts/MARTS_BUILD.sql) |
| Channel recommendations | [Recommendation](docs/business_analytics/CHANNEL_RECOMMENDATION.md) | [Executed notebook](notebooks/executed/09_channel_decision.executed.ipynb), [decision evidence](docs/business_analytics/CHANNEL_DECISION_EVIDENCE.csv) |
| Operating cadence | [Rollout email](docs/operating_cadence/ROLLOUT_EMAIL.md), [design rationale](docs/operating_cadence/DESIGN_RATIONALE.md) | Design proposal, not a deployed process |

## Validation status

| Layer | Checks passed |
|---|---:|
| Silver construction | 80 / 80 |
| Silver exit gate | 172 / 172 |
| Dimensions | 115 / 115 |
| Facts and category bridge | 102 / 102 |
| Integrated dimensional audit | 693 / 693 |
| Data marts | 1,481 / 1,481 |
| Spreadsheet result cells reconciled | 2,401 / 2,401 |

The spreadsheet contains 9,897 formula cells and no stored formula errors. Native Microsoft Excel and Google Sheets recalculation have not been independently tested. Passing tests validate specified transformations and contracts, not external CRM accuracy.

## Reproducibility

```bash
python -m venv .venv
# Activate the virtual environment for your operating system.
pip install -r requirements.txt
jupyter lab
```

Clean notebooks are in `notebooks/`; executed notebooks are in `notebooks/executed/`. The original workflows and branch guards are retained as historical execution infrastructure; use the original development branch for authorized reruns. Published Parquet and manifests are in `data/silver/`, `data/gold/`, and `data/marts/`.

## Source materials and governance

This branch is based on commit `cd043a416a27cbd0d6ee8c85ce1b2faa5114b2f1` of the original case. It is an English documentation edition, not a new execution. Original third-party exercise materials are not covered by the repository license. Company authorization for public repository visibility was not confirmed. Do not redistribute supplied materials without authorization. No final submission binaries are newly published here.
