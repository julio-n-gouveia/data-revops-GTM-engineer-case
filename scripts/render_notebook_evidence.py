"""Publish a GitHub-readable record from the actual executed notebook."""
from pathlib import Path
import base64, json, sys, shutil
src, dest = map(Path,sys.argv[1:3])
nb=json.loads(src.read_text(encoding="utf-8"))
dest.mkdir(parents=True,exist_ok=True)
assets=dest/"assets"
assets.mkdir(exist_ok=True)
lines=["# Data Profiling | caderno executado", "", "Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.", "", "[Notebook executado (.ipynb)](../../notebooks/executed/02_data_profiling.executed.ipynb)", ""]
def s(x):
    return "".join(x) if isinstance(x,list) else str(x)
def fence(text,lang=""):
    # Four backticks also support embedded triple-backtick SQL/code examples.
    lines.extend(["",f"{chr(96)*4}{lang}",text.rstrip(),chr(96)*4,""])
for idx, cell in enumerate(nb["cells"]):
    if cell["cell_type"]=="markdown":
        lines.extend([s(cell["source"]), ""])
        continue
    num=cell["execution_count"]
    assert num is not None, f"Unexecuted cell {idx}"
    lines.extend([f"#### In [{num}] · Python", ""])
    fence(s(cell["source"]),"python")
    outputs=cell.get("outputs",[])
    if not outputs:
        lines.extend(["*Célula executada sem saída explícita.*",""])
    for j,o in enumerate(outputs):
        assert o["output_type"]!="error",o
        lines.extend([f"**Saída {j+1} · In [{num}]**",""])
        if o["output_type"]=="stream":
            fence(s(o["text"]),"text")
            continue
        data=o.get("data",{})
        if "image/png" in data:
            name=f"cell_{num:02d}_output_{j+1:02d}.png"
            (assets/name).write_bytes(base64.b64decode(s(data["image/png"])))
            lines.extend([f"![Gráfico da célula {num}](assets/{name})",""])
        elif "text/markdown" in data:
            lines.extend([s(data["text/markdown"]),""])
        elif "text/plain" in data:
            # Text output from the real Jupyter execution, including SQL results.
            fence(s(data["text/plain"]),"text")
(dest/"README.md").write_text("\n".join(lines)+"\n",encoding="utf-8")
assert "SQL executado:" in (dest/"README.md").read_text()
assert "OUTREACH_HISTOGRAM_JSON" in (dest/"README.md").read_text()
for name in ["outreach_histogram.png","stage_waterfall.png"]:
    shutil.copyfile(src.parent/name,assets/name)
print("Rendered execution evidence:",dest, "cells:",sum(c["cell_type"]=="code" for c in nb["cells"]))
