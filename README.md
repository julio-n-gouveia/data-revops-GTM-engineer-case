# data-revops-GTM-engineer-case

Reusable Revenue Operations / GTM Engineering analytics project scaffold.

## Architecture
Source workbook → Bronze (raw CSV) → profiling and quality checks → Silver (validated transformations) → dimensional model and Gold (DuckDB/SQL) → business analysis and operational design.

Use Python/Jupyter for investigation and validation, SQL for modeling, and formula-driven spreadsheets where required by a project.

## Setup
```bash
python -m venv .venv
pip install -r requirements.txt
jupyter lab
```
Activate the virtual environment for your operating system before installing dependencies. Place authorized source data in `data/source/` locally. Open `notebooks/EDA.ipynb`.

## Privacy
This repository is public. Source workbooks, private instructions, project-specific checkpoints, analytical outputs and derived datasets are intentionally excluded. Do not commit them until visibility and permission are appropriate.

## Status
Initial scaffold only. Notebook cells have not been executed against any source in this repository. No profiling, transformation, metrics or recommendations have been validated.
