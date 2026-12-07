# YipitData | Revenue Operations & GTM Engineering Case

## ⭐ Estude o notebook com código e resultados

**[Data Profiling — caderno completo: perguntas, código Python, SQL, outputs, gráficos e interpretação](docs/profiling/README.md)**

[Notebook Jupyter executado](notebooks/executed/02_data_profiling.executed.ipynb) · [Código-fonte reproduzível](notebooks/02_data_profiling.ipynb)

O código-fonte tem células limpas; a versão executada e o caderno de leitura preservam os resultados do Actions. Não confundir as duas versões.


Projeto de estudo e resolução do take-home exercise de Data Partnerships.

## Objetivo
Consolidar oportunidades, chamadas e atividades por canal; produzir tracker por conta, três summaries formula-driven e recomendação Scale/Test/Stop; desenhar a cadência operacional assíncrona de aquisição de parceiros.

## Arquitetura
Source workbook → Bronze (raw CSV) → profiling and quality checks → Silver (validated transformations) → dimensional model and Gold (DuckDB/SQL) → business analysis and operational design.

Use Python/Jupyter for investigation and validation, SQL for modeling, and formula-driven spreadsheets for the required deliverables.

- `data/source/`: workbook original.
- `docs/`: enunciado original, checkpoint, checklist e manifesto.
- `notebooks/EDA.ipynb`: ingestão Bronze, ainda não executada.
- `models/`: SQL versionado por camada.
- `scripts/`, `src/`, `tests/`: código reutilizável e verificações.
- `deliverables/`: entregas pendentes.

## Setup
```bash
python -m venv .venv
pip install -r requirements.txt
jupyter lab
```
Activate the virtual environment for your operating system before installing dependencies. Open `notebooks/EDA.ipynb`. Preserve the original workbook; CSV does not preserve formulas, formatting or all Excel cell types.

## Status
Business understanding and preliminary conceptual model documented. No profiling, cleaning, metrics or recommendations have been validated. Read `docs/CHECKPOINT.md` and `docs/CHECKLIST.md` before continuing.

## Source materials
The original exercise and workbook are third-party materials. Their inclusion does not grant any additional rights or extend the repository's existing license to those materials. Derived data and future deliverables are excluded from commits by default pending review.

## GitHub execution
The Bronze workflow runs the notebook with Python and DuckDB on a GitHub-hosted runner. Open Actions → Bronze ingestion and DuckDB → Run workflow (or push a change to a tracked input). Download the `bronze-execution` artifact for the executed notebook, raw CSVs, reconciliation manifests and DuckDB database. No generated datasets are automatically committed. The runner is temporary; artifacts expire after 14 days. To work interactively, open the repository in Codespaces and install requirements.txt.

## Data Quality
[03.1 — Identidade das oportunidades: caderno de testes e resultados](docs/quality_identity/README.md) · [Notebook executado](notebooks/executed/03_1_quality_identity.executed.ipynb)

[03.2 — Investigação forense das oportunidades: caderno de testes e resultados](docs/quality_forensic/README.md) · [Notebook executado](notebooks/executed/03_2_quality_forensic.executed.ipynb)

[03.3 — Qualidade de Call Data: caderno de testes e resultados](docs/quality_calls/README.md) · [Notebook executado](notebooks/executed/03_3_quality_calls.executed.ipynb)

[03.4 — Qualidade temporal das oportunidades: caderno de testes e resultados](docs/quality_temporal/README.md) · [Notebook executado](notebooks/executed/03_4_quality_temporal.executed.ipynb)

[03.5 — Qualidade de Channel Activity: caderno de testes e resultados](docs/quality_channels/README.md) · [Notebook executado](notebooks/executed/03_5_quality_channels.executed.ipynb)

[03.6 — Completude condicional e identidade residual: caderno de testes e resultados](docs/quality_conditional/README.md) · [Notebook executado](notebooks/executed/03_6_quality_conditional.executed.ipynb)

[03.7 — Quality Gate: políticas, evidências e elegibilidade por KPI](docs/quality_gate/README.md) · [Notebook executado](notebooks/executed/03_7_quality_gate.executed.ipynb)

## Silver
[04 — Construção e validação técnica](docs/silver/README.md) · [Notebook executado](notebooks/executed/04_silver.executed.ipynb) · [Parquet e manifest](data/silver/) · [Testes](docs/silver/SILVER_VALIDATION.csv)

## Quality Gate de saída
[05 — Auditoria independente da Silver](docs/silver_exit_gate/README.md) · [Notebook executado](notebooks/executed/05_silver_exit_gate.executed.ipynb) · [Handoff](docs/silver_exit_gate/SILVER_HANDOFF.md)

## Modelagem dimensional
[06 — Desenho lógico e Bus Matrix](docs/dimensional_model/README.md) (proposta; sem Gold materializada).

[06.1 — Dimensões e chaves](docs/dimensional_model/dimensions/README.md) · [Notebook executado](notebooks/executed/06_1_dimensions.executed.ipynb)

[06.2 — Fatos e bridge](docs/dimensional_model/facts/README.md) · [Notebook executado](notebooks/executed/06_2_facts.executed.ipynb)

[06.3 — Validação integrada](docs/dimensional_model/validation/README.md) · [Notebook executado](notebooks/executed/06_3_model_validation.executed.ipynb)

## Gold / Data Marts
[07 — Construção e reconciliação](docs/marts/README.md) · [Notebook executado](notebooks/executed/07_data_marts.executed.ipynb) · [Parquet](data/marts/)

## Business Analytics
[09 — Channel decision evidence](docs/business_analytics/README.md)
