# Data Quality 03.4 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_4_quality_temporal.executed.ipynb)

# 03.4 | Data Quality — consistência temporal das oportunidades
**Teacher:** testar validade, ordem cronológica, completude por estágio e divergência por ID. Contrato do enunciado: Term Start e Term End são início/fim contratual de um won deal; Evaluation End Date é fim da avaliação. Não são timestamps de mudança de etapa. Usar corte candidato de 30/11/2026 apenas para alertas, não presumir snapshot do CRM. Nenhuma transformação persistente.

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
opp.insert(0,"source_row",range(2,len(opp)+2))
con=duckdb.connect(str(BRONZE/"bronze.duckdb"),read_only=True)
con.register("opportunities",opp)
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
findings=["# Data Quality 03.4 | Qualidade temporal",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
def query(sql):
    print("SQL executado:\n"+sql.strip()+"\n")
    r=con.execute(sql).df()
    print(f"Resultado: {len(r)} linha(s)")
    display(r)
    return r
def note(s):
    findings.append(s)
    display(Markdown(s))
print("DuckDB",duckdb.__version__,"| Linhas Opportunity Data",len(opp),"| SHA256",source_hash)
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas Opportunity Data 253 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

## A. Validade de calendário e formatos
Reconhecer formatos explicitamente: serial Excel, ISO e mês/dia/ano (contexto americano; premissa). Datas impossíveis não são corrigidas por aproximação. Distinguir ausente, válido e não convertível. Registrar a linha da fonte.

#### In [2] · Python


````python
def parse_dates(series):
    raw=series.str.strip()
    blank=raw.eq("")
    serial=raw.str.fullmatch(r"[0-9]{5}(?:\.0+)?")
    iso=raw.str.fullmatch(r"\d{4}-\d{2}-\d{2}(?:[ T]\d{2}:\d{2}:\d{2}(?:\.\d+)?)?")
    us=raw.str.fullmatch(r"\d{1,2}/\d{1,2}/\d{4}(?:[ T]\d{2}:\d{2}:\d{2})?")
    dt=pd.Series(pd.NaT,index=series.index,dtype="datetime64[ns]")
    dt.loc[serial]=pd.to_datetime(pd.to_numeric(raw.loc[serial]),unit="D",origin="1899-12-30",errors="coerce").astype("datetime64[ns]")
    dt.loc[iso]=pd.to_datetime(raw.loc[iso],format="ISO8601",errors="coerce").astype("datetime64[ns]")
    dt.loc[us]=pd.to_datetime(raw.loc[us].str.split().str[0].str.split("T").str[0],format="%m/%d/%Y",errors="coerce").astype("datetime64[ns]")
    parts=raw.str.extract(r"^(\d{1,2})/(\d{1,2})/(\d{4})")
    ambiguous=us & pd.to_numeric(parts[0],errors="coerce").between(1,12) & pd.to_numeric(parts[1],errors="coerce").between(1,12) & parts[0].ne(parts[1])
    format_label=pd.Series("other",index=series.index).mask(blank,"blank").mask(serial,"excel_serial").mask(iso,"iso").mask(us,"us_slash")
    return dt,blank,~blank & dt.isna(),ambiguous,format_label
date_fields={"start":"Term Start","end":"Term End","evaluation":"Evaluation End Date"}
parsed=pd.DataFrame(index=opp.index)
flags=pd.DataFrame(index=opp.index)
rows=[]
invalid_detail=[]
for short,field in date_fields.items():
    dt,blank,invalid,amb,fmt=parse_dates(opp[field])
    parsed[short]=dt
    flags[f"{short}_missing"]=blank
    flags[f"{short}_invalid"]=invalid
    flags[f"{short}_ambiguous_format"]=amb
    rows.append({"field":field,"missing":int(blank.sum()),"valid":int(dt.notna().sum()),"invalid_nonblank":int(invalid.sum()),"ambiguous_format":int(amb.sum()),"min":str(dt.min().date()),"max":str(dt.max().date())})
    detail=opp.loc[invalid,["source_row","Opportunity ID","Account","Opportunity Stage",field]].rename(columns={field:"raw_date"})
    detail.insert(0,"field",field)
    invalid_detail.append(detail)
    display(fmt.value_counts().rename(field).to_frame())
validity=pd.DataFrame(rows)
invalid_detail=pd.concat(invalid_detail,ignore_index=True)
display(validity)
display(invalid_detail)
print("VALIDITY_JSON",validity.to_json(orient="records"))
print("INVALID_JSON",invalid_detail.to_json(orient="records"))
note("**A — validade:** "+ "; ".join(f"{x.field}: {x.valid} válidas, {x.missing} ausentes, {x.invalid_nonblank} não convertíveis" for x in validity.itertuples())+". Não imputar valores; conferir a lista de datas inválidas e sua linhagem.")
````

**Saída 1 · In [2]**


````text
     Term Start
iso         253
````

**Saída 2 · In [2]**


````text
       Term End
blank       177
iso          76
````

**Saída 3 · In [2]**


````text
          Evaluation End Date
iso                       214
blank                      38
us_slash                    1
````

**Saída 4 · In [2]**


````text
                 field  missing  valid  invalid_nonblank  ambiguous_format  \
0           Term Start        0    251                 2                 0   
1             Term End      177     76                 0                 0   
2  Evaluation End Date       38    214                 1                 0   

          min         max  
0  2025-10-28  2027-02-01  
1  2025-12-27  2027-07-30  
2  2025-12-20  2027-07-07
````

**Saída 5 · In [2]**


````text
                 field  source_row      Opportunity ID  \
0           Term Start         138  006EY0000037UbQYAU   
1           Term Start         139  006EY0000037UbQYAU   
2  Evaluation End Date           2  006EY000002e1uuYAA   

                    Account Opportunity Stage    raw_date  
0      ServerSage Analytics       Closed Lost  2026-06-31  
1      ServerSage Analytics        Closed Won  2026-06-31  
2  CloudLedger Technologies   Data Evaluation   9/31/2026
````

**Saída 6 · In [2]**


````text
VALIDITY_JSON [{"field":"Term Start","missing":0,"valid":251,"invalid_nonblank":2,"ambiguous_format":0,"min":"2025-10-28","max":"2027-02-01"},{"field":"Term End","missing":177,"valid":76,"invalid_nonblank":0,"ambiguous_format":0,"min":"2025-12-27","max":"2027-07-30"},{"field":"Evaluation End Date","missing":38,"valid":214,"invalid_nonblank":1,"ambiguous_format":0,"min":"2025-12-20","max":"2027-07-07"}]
INVALID_JSON [{"field":"Term Start","source_row":138,"Opportunity ID":"006EY0000037UbQYAU","Account":"ServerSage Analytics","Opportunity Stage":"Closed Lost","raw_date":"2026-06-31"},{"field":"Term Start","source_row":139,"Opportunity ID":"006EY0000037UbQYAU","Account":"ServerSage Analytics","Opportunity Stage":"Closed Won","raw_date":"2026-06-31"},{"field":"Evaluation End Date","source_row":2,"Opportunity ID":"006EY000002e1uuYAA","Account":"CloudLedger Technologies","Opportunity Stage":"Data Evaluation","raw_date":"9\/31\/2026"}]
````

**Saída 7 · In [2]**

**A — validade:** Term Start: 251 válidas, 0 ausentes, 2 não convertíveis; Term End: 76 válidas, 177 ausentes, 0 não convertíveis; Evaluation End Date: 214 válidas, 38 ausentes, 1 não convertíveis. Não imputar valores; conferir a lista de datas inválidas e sua linhagem.

## B. Ordem e duração contratual
Só testar ordem quando ambas as datas forem convertíveis. Separar pares ausentes/inválidos de violações. End < Start é inconsistente sob a semântica de vigência; End = Start é alerta, não prova erro. Avaliação posterior ao início pode ser legítima ou indicar outra tentativa; não é uma regra dura. Duração em dias é diferença entre datas, não Sales Cycle Length.

#### In [3] · Python


````python
start,end,ev=(parsed[c] for c in ["start","end","evaluation"])
pair=start.notna()&end.notna()
flags["end_before_start"]=pair & end.lt(start)
flags["end_equals_start"]=pair & end.eq(start)
flags["eval_after_start"]=ev.notna()&start.notna()&ev.gt(start)
flags["eval_after_end"]=ev.notna()&end.notna()&ev.gt(end)
duration=(end-start).dt.days.where(pair & ~flags.end_before_start)
stage=opp["Opportunity Stage"]
comparison=pd.DataFrame({"stage":stage,"rows":1,"valid_contract_pair":pair,"end_before_start":flags.end_before_start,"end_equals_start":flags.end_equals_start,"eval_after_start":flags.eval_after_start,"eval_after_end":flags.eval_after_end})
comparison=comparison.groupby("stage").sum().reset_index()
display(comparison)
display(opp.loc[flags.end_before_start|flags.end_equals_start,["source_row","Opportunity ID","Account","Opportunity Stage","Term Start","Term End","Evaluation End Date"]])
print("ORDER_JSON",comparison.to_json(orient="records"))
print("ORDER_DETAIL_JSON",opp.loc[flags.end_before_start|flags.end_equals_start,["source_row","Opportunity ID","Opportunity Stage","Term Start","Term End"]].to_json(orient="records"))
print("ORDER_UNION",int((flags.end_before_start|flags.end_equals_start).sum()),"IDS",opp.loc[flags.end_before_start|flags.end_equals_start,"Opportunity ID"].nunique())
note(f"**B — ordem:** {int(pair.sum())} pares de datas válidos; {int(flags.end_before_start.sum())} terminam antes do início; {int(flags.end_equals_start.sum())} terminam no mesmo dia. {int(flags.eval_after_start.sum())} avaliações terminam após o início contratual e {int(flags.eval_after_end.sum())} após o fim: alertas, não prova de erro. Não calcular duração de pares inválidos.")
````

**Saída 1 · In [3]**


````text
             stage  rows  valid_contract_pair  end_before_start  \
0      Closed Lost   192                   27                 0   
1       Closed Won    43                   42                 3   
2  Data Evaluation    18                    5                 0   

   end_equals_start  eval_after_start  eval_after_end  
0                 0                14               0  
1                 0                 1               0  
2                 0                 3               0
````

**Saída 2 · In [3]**


````text
     source_row      Opportunity ID              Account Opportunity Stage  \
66           68  006EY000002l1FdYAI   NimbusOps Software        Closed Won   
123         125  006EY0000037lUiYAI  StoreCraft Software        Closed Won   
124         126  006EY000002u2iwYAA  StoreCraft Software        Closed Won   

              Term Start             Term End Evaluation End Date  
66   2026-05-01 00:00:00  2026-04-30 00:00:00                      
123  2026-08-02 00:00:00  2026-08-01 00:00:00                      
124  2026-08-02 00:00:00  2026-08-01 00:00:00
````

**Saída 3 · In [3]**


````text
ORDER_JSON [{"stage":"Closed Lost","rows":192,"valid_contract_pair":27,"end_before_start":0,"end_equals_start":0,"eval_after_start":14,"eval_after_end":0},{"stage":"Closed Won","rows":43,"valid_contract_pair":42,"end_before_start":3,"end_equals_start":0,"eval_after_start":1,"eval_after_end":0},{"stage":"Data Evaluation","rows":18,"valid_contract_pair":5,"end_before_start":0,"end_equals_start":0,"eval_after_start":3,"eval_after_end":0}]
ORDER_DETAIL_JSON [{"source_row":68,"Opportunity ID":"006EY000002l1FdYAI","Opportunity Stage":"Closed Won","Term Start":"2026-05-01 00:00:00","Term End":"2026-04-30 00:00:00"},{"source_row":125,"Opportunity ID":"006EY0000037lUiYAI","Opportunity Stage":"Closed Won","Term Start":"2026-08-02 00:00:00","Term End":"2026-08-01 00:00:00"},{"source_row":126,"Opportunity ID":"006EY000002u2iwYAA","Opportunity Stage":"Closed Won","Term Start":"2026-08-02 00:00:00","Term End":"2026-08-01 00:00:00"}]
ORDER_UNION 3 IDS 3
````

**Saída 4 · In [3]**

**B — ordem:** 74 pares de datas válidos; 3 terminam antes do início; 0 terminam no mesmo dia. 18 avaliações terminam após o início contratual e 0 após o fim: alertas, não prova de erro. Não calcular duração de pares inválidos.

## C. Completude e coerência com estágios
SQL sobre valores brutos para medir preenchimento por status; Python para validade. Um Closed Won é parceria assinada; datas contratuais são esperadas, mas ausência não invalida automaticamente o status. Datas preenchidas para Lost/Evaluation são alertas sem confirmação de finalidade.

#### In [4] · Python


````python
raw_presence=query("""
SELECT "Opportunity Stage" AS stage, COUNT(*) AS rows,
 COUNT(*) FILTER(WHERE trim("Term Start")<>'') AS start_filled,
 COUNT(*) FILTER(WHERE trim("Term End")<>'') AS end_filled,
 COUNT(*) FILTER(WHERE trim("Evaluation End Date")<>'') AS evaluation_filled
FROM opportunities GROUP BY 1 ORDER BY 1
""")
won=stage.eq("Closed Won")
flags["won_missing_start"]=won&flags.start_missing
flags["won_missing_end"]=won&flags.end_missing
flags["won_invalid_start"]=won&flags.start_invalid
flags["won_invalid_end"]=won&flags.end_invalid
flags["nonwon_contract_fields"]=~won & (~flags.start_missing|~flags.end_missing)
flags["won_pair_unusable"]=won & (~pair|flags.end_before_start)
quality=pd.DataFrame({"stage":stage,"rows":1,"start_valid":start.notna(),"end_valid":end.notna(),"evaluation_valid":ev.notna(),"valid_ordered_pair":pair&~flags.end_before_start}).groupby("stage").sum().reset_index()
display(quality)
display(opp.loc[flags.won_pair_unusable,["source_row","Opportunity ID","Account","Data Category","Integration Model","Term Start","Term End"]])
print("STAGE_PRESENCE_JSON",raw_presence.to_json(orient="records"))
print("STAGE_QUALITY_JSON",quality.to_json(orient="records"))
print("WON_UNUSABLE",int(flags.won_pair_unusable.sum()),"IDS",opp.loc[flags.won_pair_unusable,"Opportunity ID"].nunique())
note(f"**C — estágio:** {int(won.sum())} linhas Won; {int(flags.won_pair_unusable.sum())} não permitem duração contratual com ordem válida, abrangendo {opp.loc[flags.won_pair_unusable,'Opportunity ID'].nunique()} IDs. {int(flags.nonwon_contract_fields.sum())} linhas não Won possuem algum campo contratual preenchido. A classificação de estágio deve ser preservada; investigar finalidade das datas.")
````

**Saída 1 · In [4]**


````text
SQL executado:
SELECT "Opportunity Stage" AS stage, COUNT(*) AS rows,
 COUNT(*) FILTER(WHERE trim("Term Start")<>'') AS start_filled,
 COUNT(*) FILTER(WHERE trim("Term End")<>'') AS end_filled,
 COUNT(*) FILTER(WHERE trim("Evaluation End Date")<>'') AS evaluation_filled
FROM opportunities GROUP BY 1 ORDER BY 1

Resultado: 3 linha(s)
````

**Saída 2 · In [4]**


````text
             stage  rows  start_filled  end_filled  evaluation_filled
0      Closed Lost   192           192          28                175
1       Closed Won    43            43          43                 22
2  Data Evaluation    18            18           5                 18
````

**Saída 3 · In [4]**


````text
             stage  rows  start_valid  end_valid  evaluation_valid  \
0      Closed Lost   192          191         28               175   
1       Closed Won    43           42         43                22   
2  Data Evaluation    18           18          5                17   

   valid_ordered_pair  
0                  27  
1                  39  
2                   5
````

**Saída 4 · In [4]**


````text
     source_row      Opportunity ID               Account  \
66           68  006EY000002l1FdYAI    NimbusOps Software   
123         125  006EY0000037lUiYAI   StoreCraft Software   
124         126  006EY000002u2iwYAA   StoreCraft Software   
137         139  006EY0000037UbQYAU  ServerSage Analytics   

                   Data Category     Integration Model           Term Start  \
66   Enterprise Cloud Spend Data  Aggregated Flat File  2026-05-01 00:00:00   
123      SMB Merchant Sales Data  Aggregated Flat File  2026-08-02 00:00:00   
124  E-commerce Transaction Data  Aggregated Flat File  2026-08-02 00:00:00   
137  Enterprise Cloud Spend Data  Aggregated Flat File           2026-06-31   

                Term End  
66   2026-04-30 00:00:00  
123  2026-08-01 00:00:00  
124  2026-08-01 00:00:00  
137  2026-09-24 00:00:00
````

**Saída 5 · In [4]**


````text
STAGE_PRESENCE_JSON [{"stage":"Closed Lost","rows":192,"start_filled":192,"end_filled":28,"evaluation_filled":175},{"stage":"Closed Won","rows":43,"start_filled":43,"end_filled":43,"evaluation_filled":22},{"stage":"Data Evaluation","rows":18,"start_filled":18,"end_filled":5,"evaluation_filled":18}]
STAGE_QUALITY_JSON [{"stage":"Closed Lost","rows":192,"start_valid":191,"end_valid":28,"evaluation_valid":175,"valid_ordered_pair":27},{"stage":"Closed Won","rows":43,"start_valid":42,"end_valid":43,"evaluation_valid":22,"valid_ordered_pair":39},{"stage":"Data Evaluation","rows":18,"start_valid":18,"end_valid":5,"evaluation_valid":17,"valid_ordered_pair":5}]
WON_UNUSABLE 4 IDS 4
````

**Saída 6 · In [4]**

**C — estágio:** 43 linhas Won; 4 não permitem duração contratual com ordem válida, abrangendo 4 IDs. 210 linhas não Won possuem algum campo contratual preenchido. A classificação de estágio deve ser preservada; investigar finalidade das datas.

## D. Variações temporais por ID e alertas relativos ao corte
Comparar datas convertíveis distintas por Opportunity ID, geral e somente Won. Diferenças podem decorrer de categorias/integrações; não escolher min/max como data oficial sem contrato. O corte de 30/11/2026 é candidato para chamadas, não data comprovada de snapshot. Um início futuro pode ser legítimo; avaliação vencida em Data Evaluation é alerta.

#### In [5] · Python


````python
asof=pd.Timestamp("2026-11-30")
flags["won_start_future"]=won & start.gt(asof)
flags["won_end_before_cutoff"]=won & end.lt(asof)
flags["evaluation_past_cutoff"]=stage.eq("Data Evaluation") & ev.lt(asof)
joined=parsed.assign(id=opp["Opportunity ID"],stage=stage)
variation=[]
for label,mask in [("all",pd.Series(True,index=opp.index)),("won_only",won)]:
    g=joined.loc[mask].groupby("id")
    for f in date_fields:
        v=g[f].nunique()
        variation.append({"population":label,"field":f,"ids":len(v),"ids_multiple_valid_dates":int(v.gt(1).sum()),"ids_no_valid_date":int(v.eq(0).sum())})
variation=pd.DataFrame(variation)
display(variation)
alert_rows=[]
for f in ["won_start_future","won_end_before_cutoff","evaluation_past_cutoff"]:
    alert_rows.append({"flag":f,"rows":int(flags[f].sum()),"ids":opp.loc[flags[f],"Opportunity ID"].nunique()})
alerts=pd.DataFrame(alert_rows)
display(alerts)
print("VARIATION_JSON",variation.to_json(orient="records"))
print("ALERTS_JSON",alerts.to_json(orient="records"))
note("**D — variação:** a tabela distingue datas divergentes por ID geral e no subconjunto Won. Datas futuras/passadas em relação ao corte são alertas e não determinam vigência efetiva ou estágio histórico.")
````

**Saída 1 · In [5]**


````text
  population       field  ids  ids_multiple_valid_dates  ids_no_valid_date
0        all       start  160                         8                  1
1        all         end  160                         1                 98
2        all  evaluation  160                        11                 32
3   won_only       start   41                         0                  1
4   won_only         end   41                         0                  0
5   won_only  evaluation   41                         0                 20
````

**Saída 2 · In [5]**


````text
                     flag  rows  ids
0        won_start_future     0    0
1   won_end_before_cutoff    25   24
2  evaluation_past_cutoff    10   10
````

**Saída 3 · In [5]**


````text
VARIATION_JSON [{"population":"all","field":"start","ids":160,"ids_multiple_valid_dates":8,"ids_no_valid_date":1},{"population":"all","field":"end","ids":160,"ids_multiple_valid_dates":1,"ids_no_valid_date":98},{"population":"all","field":"evaluation","ids":160,"ids_multiple_valid_dates":11,"ids_no_valid_date":32},{"population":"won_only","field":"start","ids":41,"ids_multiple_valid_dates":0,"ids_no_valid_date":1},{"population":"won_only","field":"end","ids":41,"ids_multiple_valid_dates":0,"ids_no_valid_date":0},{"population":"won_only","field":"evaluation","ids":41,"ids_multiple_valid_dates":0,"ids_no_valid_date":20}]
ALERTS_JSON [{"flag":"won_start_future","rows":0,"ids":0},{"flag":"won_end_before_cutoff","rows":25,"ids":24},{"flag":"evaluation_past_cutoff","rows":10,"ids":10}]
````

**Saída 4 · In [5]**

**D — variação:** a tabela distingue datas divergentes por ID geral e no subconjunto Won. Datas futuras/passadas em relação ao corte são alertas e não determinam vigência efetiva ou estágio histórico.

## E. Duração contratual observável e impacto nos entregáveis
A distribuição é por linha Won com par válido e ordem coerente, não por contrato único. Mediana, quartis e extremos ajudam a detectar possíveis contratos atípicos, não a definir erro. Não usar datas contratuais como criação ou fechamento da oportunidade.

#### In [6] · Python


````python
import matplotlib.pyplot as plt
x=duration[won].dropna()
if len(x):
    desc=x.describe()
    display(desc.to_frame("duration_days"))
    fig,ax=plt.subplots(figsize=(9,4))
    ax.hist(x,bins="auto",color="#648fbc",edgecolor="white")
    ax.axvline(x.median(),color="#15803d",linewidth=2,label=f"Mediana: {x.median():.0f}")
    ax.axvline(x.mean(),color="#b45309",linestyle="--",linewidth=2,label=f"Média: {x.mean():.1f}")
    ax.set(xlabel="Dias entre Term Start e Term End",ylabel="Linhas Won",title=f"Duração contratual observada | n={len(x)} linhas")
    ax.legend()
    fig.tight_layout()
    plt.show()
    print("DURATION_JSON",desc.to_json())
    note(f"**E — duração:** {len(x)} linhas Won elegíveis para duração diagnóstica; mediana {x.median():.0f} dias, média {x.mean():.1f} dias. Não interpretar como ciclo de venda ou duração por negócio único. A dispersão pode refletir contratos distintos ou replicação por categoria.")
````

**Saída 1 · In [6]**


````text
       duration_days
count      39.000000
mean      219.153846
std       112.021976
min        57.000000
25%       107.500000
50%       211.000000
75%       341.000000
max       364.000000
````

**Saída 2 · In [6]**

![Gráfico da célula 6](assets/cell_06_output_02.png)

**Saída 3 · In [6]**


````text
DURATION_JSON {"count":39.0,"mean":219.1538461538,"std":112.021975866,"min":57.0,"25%":107.5,"50%":211.0,"75%":341.0,"max":364.0}
````

**Saída 4 · In [6]**

**E — duração:** 39 linhas Won elegíveis para duração diagnóstica; mediana 211 dias, média 219.2 dias. Não interpretar como ciclo de venda ou duração por negócio único. A dispersão pode refletir contratos distintos ou replicação por categoria.

## F. Registro de qualidade e decisões candidatas
Separar falhas demonstráveis de alertas. A data inválida deve ser preservada no campo raw e ficar não avaliável em medidas temporais. Não inventar datas. Para pares invertidos, não calcular duração; a validade individual das datas não garante validade conjunta. Não eliminar oportunidades de contagem/status somente porque datas estão inválidas. Não publicar KPIs finais.

#### In [7] · Python


````python
audit=pd.concat([opp[["source_row","Opportunity ID"]],flags],axis=1)
assert len(audit)==len(opp) and audit.source_row.is_unique
audit.to_csv(OUT/"DQ_TEMPORAL_FLAGS.csv",index=False)
invalid_detail.to_csv(OUT/"DQ_TEMPORAL_EXCEPTIONS.csv",index=False)
hard=flags[["start_invalid","end_invalid","evaluation_invalid","end_before_start"]].any(axis=1)
print("HARD_UNION",int(hard.sum()),"IDS",opp.loc[hard,"Opportunity ID"].nunique())
note(f"**F — união de falhas demonstráveis:** {int(hard.sum())} linhas e {opp.loc[hard,'Opportunity ID'].nunique()} IDs com data não convertível ou ordem contratual invertida. As regras se sobrepõem. Ausências, datas futuras e avaliações após início são tratadas separadamente. Próximo: qualidade dos canais, completude condicional e Quality Gate. Nenhum tratamento executado.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Bronze e XLSX preservados. Nenhuma correção aplicada.")
(OUT/"DQ_TEMPORAL_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("TEMPORAL QUALITY TESTS COMPLETE")
````

**Saída 1 · In [7]**


````text
HARD_UNION 6 IDS 5
````

**Saída 2 · In [7]**

**F — união de falhas demonstráveis:** 6 linhas e 5 IDs com data não convertível ou ordem contratual invertida. As regras se sobrepõem. Ausências, datas futuras e avaliações após início são tratadas separadamente. Próximo: qualidade dos canais, completude condicional e Quality Gate. Nenhum tratamento executado.

**Saída 3 · In [7]**

Bronze e XLSX preservados. Nenhuma correção aplicada.

**Saída 4 · In [7]**


````text
TEMPORAL QUALITY TESTS COMPLETE
````

