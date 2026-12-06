# YipitData | Revenue Operations & GTM Engineering Case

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
