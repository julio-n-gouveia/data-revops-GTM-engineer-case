# Data Quality 03.5 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_5_quality_channels.executed.ipynb)

# 03.5 | Data Quality — Channel Activity
**Teacher:** pergunta → hipótese → código → output → interpretação → disposição. Enunciado: Outreach Volume mede touches por canal/trimestre; Meetings Held mede primeiras reuniões resultantes. Não são custos nem necessariamente coortes de touches únicos. Não definir conversão causal ou ROI. Testar dados sem alterar Bronze, não recomendar escala ainda. Data de corte de chamadas (30/11/2026) não comprova cobertura de Channel Activity.

#### In [1] · Python


````python
from pathlib import Path
import hashlib, os, json
import pandas as pd
import duckdb
from IPython.display import display, Markdown
pd.set_option("display.max_rows", 200)
pd.set_option("display.max_columns", None)
pd.set_option("display.max_colwidth", 150)
ROOT = next(p for p in [Path.cwd(), *Path.cwd().parents] if (p/"data/bronze/bronze.duckdb").is_file())
BRONZE = ROOT/"data/bronze"
OUT = ROOT/"outputs"
OUT.mkdir(exist_ok=True)
source = next((ROOT/"data/source").glob("*.xlsx"))
source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
assert source_hash == "42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede"
hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in BRONZE.iterdir() if p.is_file()}
opp = pd.read_csv(BRONZE/"opportunity_data.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
channels = pd.read_csv(BRONZE/"channel_activity.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
channels.insert(0,"source_row",range(2,len(channels)+2))
con=duckdb.connect(str(BRONZE/"bronze.duckdb"),read_only=True)
con.register("opportunities",opp)
con.register("channels",channels)
assert con.execute("SELECT COUNT(*) FROM bronze.bronze.channel_activity").fetchone()[0] == len(channels)+1
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
findings=["# Data Quality 03.5 | Channel Activity",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def query(sql):
    print("SQL executado:\n"+sql.strip()+"\n")
    r=con.execute(sql).df()
    print(f"Resultado: {len(r)} linha(s)")
    display(r)
    return r
def note(s):
    findings.append(s)
    display(Markdown(s))
print("DuckDB",duckdb.__version__,"| Linhas Channel Activity",len(channels),"| SHA256",source_hash)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas Channel Activity 35 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## A. Chave e cobertura
Uma linha candidata por Source Channel + Quarter. Testar vazios, duplicatas e grade canal × trimestre observada; presença de linha não garante trimestre completo. Não preencher combinações ausentes com zero.

#### In [2] · Python


````python
keys=query("""
WITH g AS (
 SELECT "Source Channel","Quarter",COUNT(*) AS n
 FROM channels GROUP BY 1,2
)
SELECT COUNT(*) AS distinct_pairs, COUNT(*) FILTER(WHERE n>1) AS repeated_pairs,
 COALESCE(SUM(n) FILTER(WHERE n>1),0) AS repeated_rows,
 (SELECT COUNT(*) FROM channels WHERE trim("Source Channel")='' OR trim("Quarter")='') AS missing_keys
FROM g
""")
key_detail=query("""
SELECT "Source Channel","Quarter",COUNT(*) AS n
FROM channels GROUP BY 1,2 HAVING COUNT(*)>1
""")
quarter_valid=channels["Quarter"].str.fullmatch(r"\d{4} Q[1-4]")
grid=pd.crosstab(channels["Source Channel"],channels["Quarter"])
display(grid)
print("KEY_JSON",keys.to_json(orient="records"))
print("COVERAGE_JSON",grid.to_json())
print("INVALID_QUARTERS",int((~quarter_valid).sum()))
q=keys.iloc[0]
missing_combinations=int(grid.eq(0).sum().sum())
note(f"**A — chave e cobertura:** {len(channels)} linhas; {int(q.distinct_pairs)} chaves distintas, {int(q.repeated_pairs)} repetidas, {int(q.missing_keys)} vazias; {int((~quarter_valid).sum())} trimestres fora do formato. Grade observada: {grid.shape[0]} canais × {grid.shape[1]} trimestres, {missing_combinations} combinações ausentes. Presença de registros não certifica cobertura integral de cada trimestre.")
````

**Saída 1 · In [2]**


````text
SQL executado:
WITH g AS (
 SELECT "Source Channel","Quarter",COUNT(*) AS n
 FROM channels GROUP BY 1,2
)
SELECT COUNT(*) AS distinct_pairs, COUNT(*) FILTER(WHERE n>1) AS repeated_pairs,
 COALESCE(SUM(n) FILTER(WHERE n>1),0) AS repeated_rows,
 (SELECT COUNT(*) FROM channels WHERE trim("Source Channel")='' OR trim("Quarter")='') AS missing_keys
FROM g

Resultado: 1 linha(s)
````

**Saída 2 · In [2]**


````text
   distinct_pairs  repeated_pairs  repeated_rows  missing_keys
0              35               0            0.0             0
````

**Saída 3 · In [2]**


````text
SQL executado:
SELECT "Source Channel","Quarter",COUNT(*) AS n
FROM channels GROUP BY 1,2 HAVING COUNT(*)>1

Resultado: 0 linha(s)
````

**Saída 4 · In [2]**


````text
Empty DataFrame
Columns: [Source Channel, Quarter, n]
Index: []
````

**Saída 5 · In [2]**


````text
Quarter                        2025 Q4  2026 Q1  2026 Q2  2026 Q3  2026 Q4
Source Channel                                                            
Advisor                              1        1        1        1        1
Cold Outbound                        1        1        1        1        1
Conference                           1        1        1        1        1
Expert Network                       1        1        1        1        1
Referral Partner                     1        1        1        1        1
Warm Intro (Internal)                1        1        1        1        1
Warm Intro (Investor Network)        1        1        1        1        1
````

**Saída 6 · In [2]**


````text
KEY_JSON [{"distinct_pairs":35,"repeated_pairs":0,"repeated_rows":0.0,"missing_keys":0}]
COVERAGE_JSON {"2025 Q4":{"Advisor":1,"Cold Outbound":1,"Conference":1,"Expert Network":1,"Referral Partner":1,"Warm Intro (Internal)":1,"Warm Intro (Investor Network)":1},"2026 Q1":{"Advisor":1,"Cold Outbound":1,"Conference":1,"Expert Network":1,"Referral Partner":1,"Warm Intro (Internal)":1,"Warm Intro (Investor Network)":1},"2026 Q2":{"Advisor":1,"Cold Outbound":1,"Conference":1,"Expert Network":1,"Referral Partner":1,"Warm Intro (Internal)":1,"Warm Intro (Investor Network)":1},"2026 Q3":{"Advisor":1,"Cold Outbound":1,"Conference":1,"Expert Network":1,"Referral Partner":1,"Warm Intro (Internal)":1,"Warm Intro (Investor Network)":1},"2026 Q4":{"Advisor":1,"Cold Outbound":1,"Conference":1,"Expert Network":1,"Referral Partner":1,"Warm Intro (Internal)":1,"Warm Intro (Investor Network)":1}}
INVALID_QUARTERS 0
````

**Saída 7 · In [2]**

**A — chave e cobertura:** 35 linhas; 35 chaves distintas, 0 repetidas, 0 vazias; 0 trimestres fora do formato. Grade observada: 7 canais × 5 trimestres, 0 combinações ausentes. Presença de registros não certifica cobertura integral de cada trimestre.

## B. Validade dos volumes
A unidade é contagem. Valores negativos, fracionários, ausentes ou não numéricos não satisfazem o domínio. Zero pode ser legítimo. Meetings > outreach ou meetings com outreach zero são alertas: atividades e primeiras reuniões podem ocorrer em períodos diferentes. Não impor causalidade contemporânea sem confirmação.

#### In [3] · Python


````python
import numpy as np
measures={"outreach":"Outreach Volume","meetings":"Meetings Held"}
num=pd.DataFrame({k:pd.to_numeric(channels[v],errors="coerce") for k,v in measures.items()})
flags=pd.DataFrame(index=channels.index)
for k,v in measures.items():
    blank=channels[v].str.strip().eq("")
    x=num[k]
    finite=pd.Series(np.isfinite(x),index=x.index)
    flags[k+"_missing"]=blank
    flags[k+"_invalid"]=~blank&(~finite)
    flags[k+"_negative"]=finite & x.lt(0)
    flags[k+"_fraction"]=finite & x.mod(1).ne(0)
    flags[k+"_zero"]=finite & x.eq(0)
domain=pd.DataFrame({"flag":flags.columns,"rows":flags.sum().astype(int).values})
display(domain)
hard_cols=[c for c in flags if not c.endswith("_zero")]
hard=flags[hard_cols].any(axis=1)
valid=~hard
flags["meeting_without_outreach"]=valid & num.outreach.eq(0)&num.meetings.gt(0)
flags["meetings_gt_outreach"]=valid & num.meetings.gt(num.outreach)
flags["outreach_without_meetings"]=valid & num.outreach.gt(0)&num.meetings.eq(0)
display(channels.loc[hard|flags[["meeting_without_outreach","meetings_gt_outreach","outreach_without_meetings"]].any(axis=1)])
print("DOMAIN_JSON",domain.to_json(orient="records"))
print("HARD",int(hard.sum()),"MEETING_WITHOUT_OUTREACH",int(flags.meeting_without_outreach.sum()),"MEETINGS_GT_OUTREACH",int(flags.meetings_gt_outreach.sum()),"OUTREACH_WITHOUT_MEETINGS",int(flags.outreach_without_meetings.sum()))
note(f"**B — domínio:** {int(hard.sum())} linhas com falha de domínio; {int(flags.meeting_without_outreach.sum())} com reunião e outreach zero; {int(flags.meetings_gt_outreach.sum())} com reuniões acima do outreach (inclui casos de outreach zero); {int(flags.outreach_without_meetings.sum())} com outreach positivo sem reuniões. Zero não é nulo. Não corrigir alertas de volume sem validar a semântica e o lag.")
````

**Saída 1 · In [3]**


````text
                flag  rows
0   outreach_missing     0
1   outreach_invalid     0
2  outreach_negative     0
3  outreach_fraction     0
4      outreach_zero     1
5   meetings_missing     0
6   meetings_invalid     0
7  meetings_negative     0
8  meetings_fraction     0
9      meetings_zero     1
````

**Saída 2 · In [3]**


````text
Empty DataFrame
Columns: [source_row, Source Channel, Quarter, Outreach Volume, Meetings Held]
Index: []
````

**Saída 3 · In [3]**


````text
DOMAIN_JSON [{"flag":"outreach_missing","rows":0},{"flag":"outreach_invalid","rows":0},{"flag":"outreach_negative","rows":0},{"flag":"outreach_fraction","rows":0},{"flag":"outreach_zero","rows":1},{"flag":"meetings_missing","rows":0},{"flag":"meetings_invalid","rows":0},{"flag":"meetings_negative","rows":0},{"flag":"meetings_fraction","rows":0},{"flag":"meetings_zero","rows":1}]
HARD 0 MEETING_WITHOUT_OUTREACH 0 MEETINGS_GT_OUTREACH 0 OUTREACH_WITHOUT_MEETINGS 0
````

**Saída 4 · In [3]**

**B — domínio:** 0 linhas com falha de domínio; 0 com reunião e outreach zero; 0 com reuniões acima do outreach (inclui casos de outreach zero); 0 com outreach positivo sem reuniões. Zero não é nulo. Não corrigir alertas de volume sem validar a semântica e o lag.

## C. Investigar extremos de outreach
No profiling encontramos assimetria forte e candidatos a outliers pelo IQR global. Identificar os canais desses registros e comparar distribuição interna por canal. IQR é detector estatístico, não teste de erro. Não comparar canais de natureza diferente como se cada touch tivesse esforço equivalente.

#### In [4] · Python


````python
x=num.loc[valid,"outreach"]
q1,q3=x.quantile([.25,.75])
low,high=q1-1.5*(q3-q1),q3+1.5*(q3-q1)
flags["outreach_iqr_candidate"]=valid & (num.outreach.lt(low)|num.outreach.gt(high))
extremes=channels.loc[flags.outreach_iqr_candidate,["Source Channel","Quarter","Outreach Volume","Meetings Held"]]
display(extremes)
by_channel=channels[["Source Channel","Quarter"]].join(num).join(flags[["outreach_iqr_candidate"]]).loc[valid].groupby("Source Channel").agg(rows=("Quarter","size"),outreach_min=("outreach","min"),outreach_median=("outreach","median"),outreach_max=("outreach","max"),outreach_sum=("outreach","sum"),meetings_sum=("meetings","sum"),iqr_candidates=("outreach_iqr_candidate","sum")).reset_index()
display(by_channel)
print("IQR_LIMITS",float(low),float(high))
print("EXTREMES_JSON",extremes.to_json(orient="records"))
print("CHANNEL_DESCRIPTIVE_JSON",by_channel.to_json(orient="records"))
note(f"**C — extremos:** {int(flags.outreach_iqr_candidate.sum())} candidatos ao IQR global; distribuição por canal: "+ "; ".join(f"{r['Source Channel']}: {int(r['iqr_candidates'])}" for _,r in by_channel.loc[by_channel.iqr_candidates.gt(0)].iterrows())+". Investigar mecanismos de volume antes de classificar como erro. Preservar os valores observados.")
````

**Saída 1 · In [4]**


````text
  Source Channel  Quarter Outreach Volume Meetings Held
0  Cold Outbound  2025 Q4             420            14
1  Cold Outbound  2026 Q1             520            19
2  Cold Outbound  2026 Q2             560            22
3  Cold Outbound  2026 Q3             480            20
4  Cold Outbound  2026 Q4             430            17
6     Conference  2026 Q1              85            20
8     Conference  2026 Q3              96            23
````

**Saída 2 · In [4]**


````text
                  Source Channel  rows  outreach_min  outreach_median  \
0                        Advisor     5             8             11.0   
1                  Cold Outbound     5           420            480.0   
2                     Conference     5            24             52.0   
3                 Expert Network     5             0              6.0   
4               Referral Partner     5             9             13.0   
5          Warm Intro (Internal)     5            18             25.0   
6  Warm Intro (Investor Network)     5             6              9.0   

   outreach_max  outreach_sum  meetings_sum  iqr_candidates  
0            12            52            26               0  
1           560          2410            92               5  
2            96           305            71               2  
3             8            26            14               0  
4            15            64            39               0  
5            27           118            46               0  
6             9            41            22               0
````

**Saída 3 · In [4]**


````text
IQR_LIMITS -33.75 80.25
EXTREMES_JSON [{"Source Channel":"Cold Outbound","Quarter":"2025 Q4","Outreach Volume":"420","Meetings Held":"14"},{"Source Channel":"Cold Outbound","Quarter":"2026 Q1","Outreach Volume":"520","Meetings Held":"19"},{"Source Channel":"Cold Outbound","Quarter":"2026 Q2","Outreach Volume":"560","Meetings Held":"22"},{"Source Channel":"Cold Outbound","Quarter":"2026 Q3","Outreach Volume":"480","Meetings Held":"20"},{"Source Channel":"Cold Outbound","Quarter":"2026 Q4","Outreach Volume":"430","Meetings Held":"17"},{"Source Channel":"Conference","Quarter":"2026 Q1","Outreach Volume":"85","Meetings Held":"20"},{"Source Channel":"Conference","Quarter":"2026 Q3","Outreach Volume":"96","Meetings Held":"23"}]
CHANNEL_DESCRIPTIVE_JSON [{"Source Channel":"Advisor","rows":5,"outreach_min":8,"outreach_median":11.0,"outreach_max":12,"outreach_sum":52,"meetings_sum":26,"iqr_candidates":0},{"Source Channel":"Cold Outbound","rows":5,"outreach_min":420,"outreach_median":480.0,"outreach_max":560,"outreach_sum":2410,"meetings_sum":92,"iqr_candidates":5},{"Source Channel":"Conference","rows":5,"outreach_min":24,"outreach_median":52.0,"outreach_max":96,"outreach_sum":305,"meetings_sum":71,"iqr_candidates":2},{"Source Channel":"Expert Network","rows":5,"outreach_min":0,"outreach_median":6.0,"outreach_max":8,"outreach_sum":26,"meetings_sum":14,"iqr_candidates":0},{"Source Channel":"Referral Partner","rows":5,"outreach_min":9,"outreach_median":13.0,"outreach_max":15,"outreach_sum":64,"meetings_sum":39,"iqr_candidates":0},{"Source Channel":"Warm Intro (Internal)","rows":5,"outreach_min":18,"outreach_median":25.0,"outreach_max":27,"outreach_sum":118,"meetings_sum":46,"iqr_candidates":0},{"Source Channel":"Warm Intro (Investor Network)","rows":5,"outreach_min":6,"outreach_median":9.0,"outreach_max":9,"outreach_sum":41,"meetings_sum":22,"iqr_candidates":0}]
````

**Saída 4 · In [4]**

**C — extremos:** 7 candidatos ao IQR global; distribuição por canal: Cold Outbound: 5; Conference: 2. Investigar mecanismos de volume antes de classificar como erro. Preservar os valores observados.

#### In [5] · Python


````python
import matplotlib.pyplot as plt
names=list(by_channel.sort_values("outreach_median")["Source Channel"])
fig,ax=plt.subplots(figsize=(10,5))
for i,name in enumerate(names):
    v=num.loc[valid & channels["Source Channel"].eq(name),"outreach"]
    ax.scatter(v,[i]*len(v),alpha=.8,label=None)
    ax.scatter(v.median(),i,marker="|",s=250,color="#222222",linewidths=2)
ax.set_yticks(range(len(names)),names)
ax.set_xlabel("Outreach por canal-trimestre")
ax.set_title("Distribuição de outreach por canal | pontos = trimestres, traço = mediana")
ax.grid(axis="x",alpha=.2)
fig.tight_layout()
plt.show()
note("**Leitura:** cada ponto representa um trimestre, e o traço indica a mediana do canal. Separar mecanismos de aquisição ajuda a interpretar extremos globais; cinco observações por canal não permitem inferência robusta de distribuição.")
````

**Saída 1 · In [5]**

![Gráfico da célula 5](assets/cell_05_output_01.png)

**Saída 2 · In [5]**

**Leitura:** cada ponto representa um trimestre, e o traço indica a mediana do canal. Separar mecanismos de aquisição ajuda a interpretar extremos globais; cinco observações por canal não permitem inferência robusta de distribuição.

## D. Integridade referencial e compatibilidade de grão
Canal é dimensão compartilhada; Channel Activity tem grão canal-trimestre, Opportunity Data tem grão bruto ID-categoria-integração. Comparar domínios e testar fan-out. Ausência de data de criação ou de fechamento impede vincular oportunidade a trimestre de aquisição. Term Start é vigência contratual, não data de origem. Não fazer join direto por canal e somar medidas.

#### In [6] · Python


````python
links=query("""
WITH o AS (SELECT "Source Channel",COUNT(*) AS opp_rows,COUNT(DISTINCT "Opportunity ID") AS opp_ids FROM opportunities GROUP BY 1),
 a AS (SELECT "Source Channel",COUNT(*) AS activity_rows FROM channels GROUP BY 1)
SELECT COALESCE(o."Source Channel",a."Source Channel") AS channel,
 o.opp_rows,o.opp_ids,a.activity_rows,
 o.opp_rows*a.activity_rows AS naive_join_rows
FROM o FULL OUTER JOIN a USING ("Source Channel") ORDER BY 1
""")
channel_conflict=query("""
SELECT "Opportunity ID",COUNT(DISTINCT "Source Channel") AS channels
FROM opportunities GROUP BY 1 HAVING COUNT(DISTINCT "Source Channel")>1
""")
print("LINKS_JSON",links.to_json(orient="records"))
print("CHANNEL_CONFLICT_IDS",len(channel_conflict),"NAIVE_JOIN_ROWS",int(links.naive_join_rows.sum()))
note(f"**D — relacionamento:** {int(links.opp_rows.isna().sum())} canais só em Activity, {int(links.activity_rows.isna().sum())} só em Opportunity; {len(channel_conflict)} IDs com canais divergentes. JOIN direto por canal produz {int(links.naive_join_rows.sum())} linhas. Agregar cada fato independentemente antes de relacionar a dimensão. Comparação entre períodos/coortes não validada.")
````

**Saída 1 · In [6]**


````text
SQL executado:
WITH o AS (SELECT "Source Channel",COUNT(*) AS opp_rows,COUNT(DISTINCT "Opportunity ID") AS opp_ids FROM opportunities GROUP BY 1),
 a AS (SELECT "Source Channel",COUNT(*) AS activity_rows FROM channels GROUP BY 1)
SELECT COALESCE(o."Source Channel",a."Source Channel") AS channel,
 o.opp_rows,o.opp_ids,a.activity_rows,
 o.opp_rows*a.activity_rows AS naive_join_rows
FROM o FULL OUTER JOIN a USING ("Source Channel") ORDER BY 1

Resultado: 7 linha(s)
````

**Saída 2 · In [6]**


````text
                         channel  opp_rows  opp_ids  activity_rows  \
0                        Advisor        12       11              5   
1                  Cold Outbound       113       60              5   
2                     Conference        49       34              5   
3                 Expert Network         8        7              5   
4               Referral Partner        30       18              5   
5          Warm Intro (Internal)        26       20              5   
6  Warm Intro (Investor Network)        15       10              5   

   naive_join_rows  
0               60  
1              565  
2              245  
3               40  
4              150  
5              130  
6               75
````

**Saída 3 · In [6]**


````text
SQL executado:
SELECT "Opportunity ID",COUNT(DISTINCT "Source Channel") AS channels
FROM opportunities GROUP BY 1 HAVING COUNT(DISTINCT "Source Channel")>1

Resultado: 0 linha(s)
````

**Saída 4 · In [6]**


````text
Empty DataFrame
Columns: [Opportunity ID, channels]
Index: []
````

**Saída 5 · In [6]**


````text
LINKS_JSON [{"channel":"Advisor","opp_rows":12,"opp_ids":11,"activity_rows":5,"naive_join_rows":60},{"channel":"Cold Outbound","opp_rows":113,"opp_ids":60,"activity_rows":5,"naive_join_rows":565},{"channel":"Conference","opp_rows":49,"opp_ids":34,"activity_rows":5,"naive_join_rows":245},{"channel":"Expert Network","opp_rows":8,"opp_ids":7,"activity_rows":5,"naive_join_rows":40},{"channel":"Referral Partner","opp_rows":30,"opp_ids":18,"activity_rows":5,"naive_join_rows":150},{"channel":"Warm Intro (Internal)","opp_rows":26,"opp_ids":20,"activity_rows":5,"naive_join_rows":130},{"channel":"Warm Intro (Investor Network)","opp_rows":15,"opp_ids":10,"activity_rows":5,"naive_join_rows":75}]
CHANNEL_CONFLICT_IDS 0 NAIVE_JOIN_ROWS 1265
````

**Saída 6 · In [6]**

**D — relacionamento:** 0 canais só em Activity, 0 só em Opportunity; 0 IDs com canais divergentes. JOIN direto por canal produz 1265 linhas. Agregar cada fato independentemente antes de relacionar a dimensão. Comparação entre períodos/coortes não validada.

## E. Cobertura temporal e limites de eficiência
A primeira reunião pode resultar de outreach anterior. A relação meetings/touches é produtividade observada por janela, não probabilidade de conversão por lead. Para comparação entre canais, usar razão das somas (não média simples de percentuais), somente com denominador positivo. Não calcular desempenho comercial definitivo aqui; testar denominadores e exposição a trimestre possivelmente parcial. A última data válida de Call Data é outra fonte; não prova a data de extração de Channel Activity.

#### In [7] · Python


````python
quarter_totals=channels[["Quarter","Source Channel"]].join(num).loc[valid].groupby("Quarter").agg(channels=("Source Channel","nunique"),outreach=("outreach","sum"),meetings=("meetings","sum")).reset_index()
display(quarter_totals)
print("QUARTER_JSON",quarter_totals.to_json(orient="records"))
denoms=by_channel[["Source Channel","outreach_sum"]].copy()
denoms["positive_denominator"]=denoms.outreach_sum.gt(0)
display(denoms)
note(f"**E — comparabilidade:** {len(quarter_totals)} trimestres observados ({', '.join(quarter_totals.Quarter)}). {int(denoms.positive_denominator.sum())}/{len(denoms)} canais possuem denominador positivo agregado. Confirmar corte e cobertura de 2026 Q4, atribuição temporal de oportunidades e comparabilidade dos touches. Sem custo, não estimar ROI/CAC. Sem data de aquisição/fechamento, não certificar conversão de coorte.")
````

**Saída 1 · In [7]**


````text
   Quarter  channels  outreach  meetings
0  2025 Q4         7       485        38
1  2026 Q1         7       663        68
2  2026 Q2         7       681        68
3  2026 Q3         7       645        78
4  2026 Q4         7       542        58
````

**Saída 2 · In [7]**


````text
QUARTER_JSON [{"Quarter":"2025 Q4","channels":7,"outreach":485,"meetings":38},{"Quarter":"2026 Q1","channels":7,"outreach":663,"meetings":68},{"Quarter":"2026 Q2","channels":7,"outreach":681,"meetings":68},{"Quarter":"2026 Q3","channels":7,"outreach":645,"meetings":78},{"Quarter":"2026 Q4","channels":7,"outreach":542,"meetings":58}]
````

**Saída 3 · In [7]**


````text
                  Source Channel  outreach_sum  positive_denominator
0                        Advisor            52                  True
1                  Cold Outbound          2410                  True
2                     Conference           305                  True
3                 Expert Network            26                  True
4               Referral Partner            64                  True
5          Warm Intro (Internal)           118                  True
6  Warm Intro (Investor Network)            41                  True
````

**Saída 4 · In [7]**

**E — comparabilidade:** 5 trimestres observados (2025 Q4, 2026 Q1, 2026 Q2, 2026 Q3, 2026 Q4). 7/7 canais possuem denominador positivo agregado. Confirmar corte e cobertura de 2026 Q4, atribuição temporal de oportunidades e comparabilidade dos touches. Sem custo, não estimar ROI/CAC. Sem data de aquisição/fechamento, não certificar conversão de coorte.

## F. Registro e disposição candidata
Preservar volumes extremos e zeros legítimos. Se houver falha de domínio, isolar apenas a medida afetada; não imputar. Para denominador zero, retornar não aplicável, não zero. Separar fatos de oportunidade e atividade. Comparar volumes na mesma janela quando conhecida; se não conhecida, explicitar hipótese de cobertura e não declarar atribuição causal.

#### In [8] · Python


````python
audit=pd.concat([channels[["source_row","Source Channel","Quarter"]],flags],axis=1)
audit["invalid_quarter_format"]=~quarter_valid
audit["duplicate_key"]=channels.duplicated(["Source Channel","Quarter"],keep=False)
audit["missing_key"]=channels["Source Channel"].str.strip().eq("")|channels["Quarter"].str.strip().eq("")
assert len(audit)==len(channels) and audit.source_row.is_unique
audit.to_csv(OUT/"DQ_CHANNEL_FLAGS.csv",index=False)
by_channel.to_csv(OUT/"DQ_CHANNEL_DESCRIPTIVE.csv",index=False)
note("**Disposição candidata:** preservar grão canal-trimestre, valores válidos e alertas de outliers; não somar atividade após join com oportunidades; usar indicadores apenas com janelas e denominadores documentados. Custos e coortes não disponíveis. Próximo bloco: completude condicional das oportunidades; Quality Gate ainda pendente.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Fonte e Bronze preservadas. Nenhuma correção aplicada.")
(OUT/"DQ_CHANNEL_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("CHANNEL QUALITY TESTS COMPLETE")
````

**Saída 1 · In [8]**

**Disposição candidata:** preservar grão canal-trimestre, valores válidos e alertas de outliers; não somar atividade após join com oportunidades; usar indicadores apenas com janelas e denominadores documentados. Custos e coortes não disponíveis. Próximo bloco: completude condicional das oportunidades; Quality Gate ainda pendente.

**Saída 2 · In [8]**

Fonte e Bronze preservadas. Nenhuma correção aplicada.

**Saída 3 · In [8]**


````text
CHANNEL QUALITY TESTS COMPLETE
````

