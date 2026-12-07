# Silver 04 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/04_silver.executed.ipynb)

# 04 | Construção da Silver
**Teacher:** implementar o contrato de entrada aprovado com restrições em 03.7. Bronze e XLSX são imutáveis; transformar com Python e persistir DuckDB/Parquet. Não criar Gold, KPIs finais ou planilha de entrega nesta etapa. Premissas: ID textual original, estágio Ambiguous para conflito, valor anual estimado uma vez por ID (moeda desconhecida), corte das chamadas 30/11/2026. Dados de detalhe permanecem disponíveis para revisão. A publicação em data/silver usa Parquet; banco DuckDB é artefato da execução.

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
calls=pd.read_csv(BRONZE/"call_data.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
calls.insert(0,"source_row",range(2,len(calls)+2))
channels=pd.read_csv(BRONZE/"channel_activity.csv",dtype=str,keep_default_na=False,skip_blank_lines=False)
channels.insert(0,"source_row",range(2,len(channels)+2))
con.register("calls",calls)
con.register("channels",channels)
assert con.execute('SELECT COUNT(*) FROM bronze.bronze.opportunity_data').fetchone()[0] == len(opp)+1
findings=["# Data Quality 04 | Silver",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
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
from decimal import Decimal
import re
import shutil
SILVER=ROOT/"data/silver"
SILVER.mkdir(parents=True,exist_ok=True)
CUTOFF=pd.Timestamp("2026-11-30")
assert len(opp)==253 and len(calls)==867 and len(channels)==35
rules=pd.read_csv(ROOT/"docs/quality_gate/DQ_GATE_RULES.csv",dtype=str)
assert len(rules)==19 and rules.rule_id.is_unique and rules.source_sha256.eq(source_hash).all()
print("Quality Gate:",len(rules),"regras | corte",CUTOFF.date())
````

**Saída 1 · In [1]**


````text
DuckDB 1.5.6 | Linhas Opportunity Data 253 | SHA256 42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
Quality Gate: 19 regras | corte 2026-11-30
````

## A. Preparar tipagem e linhagem
A mesma função de interpretação temporal testada em 03.4 é reutilizada. Não tentar corrigir datas impossíveis; não substituir nulo por zero. Preservar todos os campos brutos com sufixo _raw e linha da planilha. Flags publicadas são ligadas por chave, com cobertura exata e checagem independente das regras críticas. Flags são diagnósticas, não features preditivas point-in-time.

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

def snake(s):
    return re.sub(r"[^a-z0-9]+","_",s.lower()).strip("_")
def raw_frame(df,sheet):
    raw=df.rename(columns={c:snake(c)+"_raw" for c in df.columns if c!="source_row"}).copy()
    raw["source_sheet"]=sheet
    raw["source_sha256"]=source_hash
    return raw
def nullable(s):
    return s.astype("string").mask(s.str.strip().eq(""))
def read_flags(path,key,expected):
    df=pd.read_csv(ROOT/"docs"/path)
    assert df[key].is_unique and set(df[key].astype(str))==set(expected.astype(str)),path
    return df
def attach_row_flags(base,other,prefix,original_id=None):
    assert base.source_row.is_unique and other.source_row.is_unique
    if original_id:
        compare=base[["source_row",original_id]].merge(other[["source_row","Opportunity ID"]],on="source_row",validate="one_to_one")
        assert compare[original_id].eq(compare["Opportunity ID"]).all()
    data=other.drop(columns=[c for c in ["Opportunity ID","Source Channel","Quarter"] if c in other])
    data=data.rename(columns={c:prefix+c for c in data if c!="source_row"})
    result=base.merge(data,on="source_row",how="left",validate="one_to_one",indicator=True)
    assert result._merge.eq("both").all() and len(result)==len(base)
    return result.drop(columns="_merge")
tf=read_flags("quality_temporal/DQ_TEMPORAL_FLAGS.csv","source_row",opp.source_row)
co=read_flags("quality_conditional/DQ_CONDITIONAL_FLAGS.csv","source_row",opp.source_row)
fo=read_flags("quality_forensic/DQ_FORENSIC_FLAGS.csv","Opportunity ID",opp["Opportunity ID"].drop_duplicates())
cf=read_flags("quality_calls/DQ_CALL_FLAGS.csv","source_row",calls.source_row)
ch=read_flags("quality_channels/DQ_CHANNEL_FLAGS.csv","source_row",channels.source_row)
def check_mask(left,right):
    assert left.astype(bool).reset_index(drop=True).equals(right.astype(bool).reset_index(drop=True))
def json_set(s):
    return json.dumps(sorted(set(str(v) for v in s if pd.notna(v) and str(v).strip())),ensure_ascii=False,separators=(",",":"))
def single(s):
    values=s.dropna().unique()
    return values[0] if len(values)==1 else None
display(pd.DataFrame([{"sidecar":k,"rows":len(v)} for k,v in {"temporal":tf,"conditional":co,"forensic":fo,"calls":cf,"channels":ch}.items()]))
note("**A:** parser explícito, raw e linhagem preservados; cinco sidecars ligados por chave, sem confiar em posição de linha.")
````

**Saída 1 · In [2]**


````text
       sidecar  rows
0     temporal   253
1  conditional   253
2     forensic   160
3        calls   867
4     channels    35
````

**Saída 2 · In [2]**

**A:** parser explícito, raw e linhagem preservados; cinco sidecars ligados por chave, sem confiar em posição de linha.

## B. Opportunity Detail
Uma linha por combinação observada de ID, categoria e integração. Preservar 253 linhas e todos os campos raw. Datas parseadas são diferentes de datas contratuais analíticas: estas últimas só são aplicáveis a linhas Closed Won. Pares invertidos permanecem como datas individuais observadas, com duração nula. Valor anual tipado Decimal, repetido no detalhe: não é medida aditiva nesse grão.

#### In [3] · Python


````python
def build_detail():
    d=raw_frame(opp,"Opportunity Data")
    for col in ["Opportunity ID","Account","Opportunity Stage","Data Category","Integration Model","Team Name","Source Channel","Consolidated Owner","Partnerships Owner","Data Strategy Owner","Partner Status","Opportunity Type","Loss Reason"]:
        d[snake(col)]=nullable(opp[col])
    d["annual_deal_value"]=opp["Est. Annual Deal Value"].map(Decimal)
    assert d.annual_deal_value.map(lambda v:v.is_finite() and v>0).all()
    for field in ["Term Start","Term End","Evaluation End Date"]:
        dt,blank,invalid,amb,fmt=parse_dates(opp[field])
        d[snake(field)+"_parsed"]=dt.dt.normalize()
        d["dq_"+snake(field)+"_invalid"]=invalid
        d["dq_"+snake(field)+"_ambiguous_format"]=amb
    won=d.opportunity_stage.eq("Closed Won")
    d["contract_start"]=d.term_start_parsed.where(won)
    d["contract_end"]=d.term_end_parsed.where(won)
    pair=d.contract_start.notna()&d.contract_end.notna()
    order_bad=pair&d.contract_end.lt(d.contract_start)
    d["contract_duration_days"]=(d.contract_end-d.contract_start).dt.days.where(pair&~order_bad).astype("Int64")
    d["loss_reason"]=d.loss_reason.where(d.opportunity_stage.eq("Closed Lost"))
    d=attach_row_flags(d,tf,"dq_temporal_",original_id="opportunity_id")
    d=attach_row_flags(d,co,"dq_conditional_",original_id="opportunity_id")
    f=fo.rename(columns={"Opportunity ID":"opportunity_id",**{c:"dq_id_"+c for c in fo if c!="Opportunity ID"}})
    d=d.merge(f,on="opportunity_id",how="left",validate="many_to_one",indicator=True)
    assert d._merge.eq("both").all()
    d=d.drop(columns="_merge")
    check_mask(d.dq_term_start_invalid,d.dq_temporal_start_invalid)
    check_mask(d.dq_term_end_invalid,d.dq_temporal_end_invalid)
    check_mask(d.dq_evaluation_end_date_invalid,d.dq_temporal_evaluation_invalid)
    check_mask(order_bad,d.dq_temporal_end_before_start & won)
    assert d.source_row.is_unique and not d.duplicated(["opportunity_id","data_category","integration_model"]).any()
    return d.sort_values("source_row").reset_index(drop=True)
detail=build_detail()
display(detail[["source_row","opportunity_id","account","opportunity_stage","data_category","integration_model","annual_deal_value","contract_start","contract_end","contract_duration_days"]].head(8))
display(detail.loc[detail.dq_term_start_invalid|detail.dq_evaluation_end_date_invalid|detail.dq_temporal_end_before_start,["source_row","opportunity_id","term_start_raw","term_end_raw","evaluation_end_date_raw","contract_duration_days"]])
note(f"**B:** {len(detail)} linhas de detalhe; {detail.contract_duration_days.notna().sum()} linhas Won com duração calculável. Datas originais, parsed e flags preservados.")
````

**Saída 1 · In [3]**


````text
   source_row      opportunity_id                   account opportunity_stage  \
0           2  006EY000002e1uuYAA  CloudLedger Technologies   Data Evaluation   
1           3  006EY000002qW2pYAE  CloudLedger Technologies        Closed Won   
2           4  006EY000002y5hzYAA        SpendGrid Software       Closed Lost   
3           5  006EY000002fBZQYA2        SpendGrid Software       Closed Lost   
4           6  006EY000002fjiLYAZ           Signalwood Data        Closed Won   
5           7  006EY000002ra1GYAQ    AndesCart Technologies       Closed Lost   
6           8  006EY000002xEDOYA2    AndesCart Technologies       Closed Lost   
7           9  006EY000002uKG6YAM         Covalent Insights   Data Evaluation   

                    data_category      integration_model annual_deal_value  \
0     Enterprise Cloud Spend Data   Aggregated Flat File             25000   
1     Enterprise Cloud Spend Data   Aggregated Flat File            305000   
2     Enterprise Cloud Spend Data   Aggregated Flat File             26167   
3     Enterprise Cloud Spend Data   Aggregated Flat File             26167   
4           Multi-Dataset Package  Multi-Dataset License            253500   
5  Latin America Marketplace Data   Aggregated Flat File             80000   
6     Enterprise Cloud Spend Data   Aggregated Flat File             80000   
7           Multi-Dataset Package  Multi-Dataset License             60000   

  contract_start contract_end  contract_duration_days  
0            NaT          NaT                    <NA>  
1     2026-07-31   2027-04-30                     273  
2            NaT          NaT                    <NA>  
3            NaT          NaT                    <NA>  
4     2026-05-09   2026-10-31                     175  
5            NaT          NaT                    <NA>  
6            NaT          NaT                    <NA>  
7            NaT          NaT                    <NA>
````

**Saída 2 · In [3]**


````text
     source_row      opportunity_id       term_start_raw         term_end_raw  \
0             2  006EY000002e1uuYAA  2026-09-28 00:00:00  2027-04-30 00:00:00   
66           68  006EY000002l1FdYAI  2026-05-01 00:00:00  2026-04-30 00:00:00   
123         125  006EY0000037lUiYAI  2026-08-02 00:00:00  2026-08-01 00:00:00   
124         126  006EY000002u2iwYAA  2026-08-02 00:00:00  2026-08-01 00:00:00   
136         138  006EY0000037UbQYAU           2026-06-31  2026-09-24 00:00:00   
137         139  006EY0000037UbQYAU           2026-06-31  2026-09-24 00:00:00   

    evaluation_end_date_raw  contract_duration_days  
0                 9/31/2026                    <NA>  
66                                             <NA>  
123                                            <NA>  
124                                            <NA>  
136     2026-01-15 00:00:00                    <NA>  
137     2026-07-07 00:00:00                    <NA>
````

**Saída 3 · In [3]**

**B:** 253 linhas de detalhe; 39 linhas Won com duração calculável. Datas originais, parsed e flags preservados.

## C. Opportunity e associações de categoria
Uma linha por ID. Validar atributos singulares antes de consolidar: conta, time, canal, owner de reporting e valor. Preservar conjuntos de categorias, integrações e atributos divergentes como JSON ordenado; nunca escolher primeira linha arbitrariamente. Status analítico Ambiguous é classificação criada para o case. Contrato escalar só quando status consolidado é Won e todas as linhas têm os mesmos dois valores de data não nulos; duração depende de ordem válida. Loss Reason escalar apenas em Lost com um único motivo, conjuntos preservados inclusive em casos ambíguos. Valor único por ID é premissa explícita do Gate.

#### In [4] · Python


````python
def build_opportunity(d):
    rows=[]
    for oid,g in d.groupby("opportunity_id",sort=True):
        for field in ["account","team_name","source_channel","consolidated_owner","annual_deal_value","partner_status","opportunity_type","partnerships_owner","data_strategy_owner"]:
            assert g[field].nunique(dropna=True)<=1,(oid,field)
        for field in ["account","team_name","source_channel","consolidated_owner","annual_deal_value"]:
            assert g[field].notna().all() and g[field].nunique()==1,(oid,field)
        states=sorted(g.opportunity_stage.unique())
        status=states[0] if len(states)==1 else "Ambiguous"
        record={"opportunity_id":oid,"account":single(g.account),"team_name":single(g.team_name),"source_channel":single(g.source_channel),"consolidated_owner":single(g.consolidated_owner),"partnerships_owner":single(g.partnerships_owner),"data_strategy_owner":single(g.data_strategy_owner),"partner_status":single(g.partner_status),"opportunity_type":single(g.opportunity_type),"analytic_status":status,"annual_deal_value":single(g.annual_deal_value),"detail_rows":len(g),"source_rows_json":json.dumps(sorted(g.source_row.tolist()),separators=(",",":")),"source_sha256":source_hash,"observed_stages_json":json_set(g.opportunity_stage),"categories_json":json_set(g.data_category),"integration_models_json":json_set(g.integration_model),"loss_reasons_observed_json":json_set(g.loss_reason),"term_start_raw_values_json":json_set(g.term_start_raw),"term_end_raw_values_json":json_set(g.term_end_raw),"evaluation_end_raw_values_json":json_set(g.evaluation_end_date_raw),"loss_reason":single(g.loss_reason) if status=="Closed Lost" else None,"dq_stage_conflict":len(states)>1,"dq_id_format_alert":bool(g.dq_conditional_id_format_length_alert.any()),"dq_owner_missing":bool(g.dq_conditional_partnerships_owner_missing.any() or g.dq_conditional_strategy_owner_missing.any())}
        complete_pair=status=="Closed Won" and g.contract_start.notna().all() and g.contract_end.notna().all() and g.contract_start.nunique()==1 and g.contract_end.nunique()==1
        record["contract_start"]=single(g.contract_start) if complete_pair else None
        record["contract_end"]=single(g.contract_end) if complete_pair else None
        record["contract_duration_days"]=single(g.contract_duration_days) if complete_pair and g.contract_duration_days.notna().all() else None
        rows.append(record)
    result=pd.DataFrame(rows)
    for c in ["contract_start","contract_end"]: result[c]=pd.to_datetime(result[c])
    result["contract_duration_days"]=result.contract_duration_days.astype("Int64")
    return result
def build_category(d):
    return d.groupby(["opportunity_id","data_category"],sort=True).agg(detail_rows=("source_row","size"),source_rows_json=("source_row",lambda s:json.dumps(sorted(s.tolist()),separators=(",",":")))).reset_index().assign(source_sha256=source_hash)
opportunity=build_opportunity(detail)
category=build_category(detail)
display(opportunity[["opportunity_id","account","analytic_status","annual_deal_value","detail_rows","categories_json"]].head(8))
display(opportunity.loc[opportunity.dq_stage_conflict,["opportunity_id","account","observed_stages_json","analytic_status","annual_deal_value"]])
display(category.head())
note(f"**C:** {len(opportunity)} IDs e {len(category)} associações ID-categoria; {int(opportunity.dq_stage_conflict.sum())} IDs Ambiguous. Valor anual único por ID; nenhuma alocação monetária inventada por categoria.")
````

**Saída 1 · In [4]**


````text
       opportunity_id                   account  analytic_status  \
0  006EY000002UZKXYA4        SplitPay Financial      Closed Lost   
1  006EY000002UZKXYAL         Measurelane Group      Closed Lost   
2  006EY000002XybjYAC         DataHarvest Group       Closed Won   
3  006EY000002XyoaYAC  Keystone Data Collective  Data Evaluation   
4  006EY000002Y9qCYAG    Claritas Commerce Data      Closed Lost   
5  006EY000002Y9qCYAP   ShopStream Technologies      Closed Lost   
6  006EY000002Y9qCYAS   ShopStream Technologies      Closed Lost   
7  006EY000002YVSRYA4       Panorama Data Group       Closed Won   

  annual_deal_value  detail_rows  \
0            690000            5   
1           1045000            1   
2            850000            1   
3             50000            1   
4            345600            1   
5            775000            1   
6            775000            4   
7           1188900            1   

                                                                                                                                    categories_json  
0  ["BNPL Loan Origination Data","E-commerce Transaction Data","Enterprise Cloud Spend Data","Food Delivery Order Data","Payments Processing Data"]  
1                                                                                                                         ["Multi-Dataset Package"]  
2                                                                                                                   ["Enterprise Cloud Spend Data"]  
3                                                                                                                         ["Multi-Dataset Package"]  
4                                                                                                                         ["Multi-Dataset Package"]  
5                                                                                                                         ["Multi-Dataset Package"]  
6                                ["BNPL Loan Origination Data","Enterprise Cloud Spend Data","Food Delivery Order Data","Payments Processing Data"]  
7                                                                                                                         ["Multi-Dataset Package"]
````

**Saída 2 · In [4]**


````text
         opportunity_id               account          observed_stages_json  \
64   006EY000002fCDRYA2  FareHarbor Analytics  ["Closed Lost","Closed Won"]   
93   006EY000002l1FdYAI    NimbusOps Software  ["Closed Lost","Closed Won"]   
100  006EY000002ojDcYAI    TallyStack Systems  ["Closed Lost","Closed Won"]   
150  006EY0000033Rz3YAE    NimbusOps Software  ["Closed Lost","Closed Won"]   
151  006EY0000037UbQYAU  ServerSage Analytics  ["Closed Lost","Closed Won"]   

    analytic_status annual_deal_value  
64        Ambiguous            293000  
93        Ambiguous             65000  
100       Ambiguous            155000  
150       Ambiguous             65000  
151       Ambiguous            396667
````

**Saída 3 · In [4]**


````text
       opportunity_id                data_category  detail_rows  \
0  006EY000002UZKXYA4   BNPL Loan Origination Data            1   
1  006EY000002UZKXYA4  E-commerce Transaction Data            1   
2  006EY000002UZKXYA4  Enterprise Cloud Spend Data            1   
3  006EY000002UZKXYA4     Food Delivery Order Data            1   
4  006EY000002UZKXYA4     Payments Processing Data            1   

  source_rows_json  \
0             [44]   
1             [45]   
2             [46]   
3             [47]   
4             [48]   

                                                      source_sha256  
0  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede  
1  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede  
2  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede  
3  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede  
4  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede
````

**Saída 4 · In [4]**

**C:** 160 IDs e 246 associações ID-categoria; 5 IDs Ambiguous. Valor anual único por ID; nenhuma alocação monetária inventada por categoria.

## D. Call Data
Preservar todas as 867 linhas. IDs continuam texto, campos vazios viram nulo analítico, Date original preservado. Elegibilidade estrita: ID preenchido e único, conta correspondente, data válida. Owner não é requisito para contagem por conta. Janelas de dias (corte − N meses, corte]. Exceções são uma seleção da tabela original, sem exclusão física, e os motivos podem se sobrepor.

#### In [5] · Python


````python
def build_calls():
    d=raw_frame(calls,"Call Data")
    for c in ["Unique ID","Account","Owner"]: d[snake(c)]=nullable(calls[c])
    dt,blank,invalid,amb,fmt=parse_dates(calls.Date)
    d["call_date"]=dt.dt.normalize()
    d["dq_invalid_date"]=invalid
    d["dq_missing_identity"]=d.unique_id.isna()|d.account.isna()
    d["dq_unique_nonblank_id"]=d.unique_id.notna()&~d.unique_id.duplicated(keep=False)
    d["dq_matched_account"]=d.account.isin(set(opp.Account))
    d["eligible_account_call"]=d.dq_unique_nonblank_id&d.dq_matched_account&d.call_date.notna()
    d["eligible_owner_call"]=d.eligible_account_call&d.owner.notna()
    d["in_last_6_months"]=d.eligible_account_call&d.call_date.gt(CUTOFF-pd.DateOffset(months=6))&d.call_date.le(CUTOFF)
    d["in_last_12_months"]=d.eligible_account_call&d.call_date.gt(CUTOFF-pd.DateOffset(months=12))&d.call_date.le(CUTOFF)
    d["window_cutoff"]=CUTOFF
    d=attach_row_flags(d,cf,"dq_call_")
    check_mask(d.eligible_account_call,d.dq_call_eligible_account_call_candidate)
    check_mask(d.dq_invalid_date,d.dq_call_invalid_date)
    d["exception_reason"]=pd.Series(pd.NA,index=d.index,dtype="string")
    m=~d.eligible_account_call
    d.loc[m,"exception_reason"]=d.loc[m].apply(lambda row:";".join(reason for condition,reason in [(row.dq_missing_identity,"missing_identity"),(row.dq_invalid_date,"invalid_date"),(pd.isna(row.call_date) and not row.dq_invalid_date,"missing_date"),(pd.notna(row.account) and not row.dq_matched_account,"unmatched_account"),(pd.notna(row.unique_id) and not row.dq_unique_nonblank_id,"duplicate_id")] if condition),axis=1)
    assert d.loc[m,"exception_reason"].str.len().gt(0).all()
    return d.sort_values("source_row").reset_index(drop=True)
call_data=build_calls()
exceptions=call_data.loc[~call_data.eligible_account_call].copy()
display(call_data[["source_row","unique_id","account","call_date","eligible_account_call","in_last_6_months","in_last_12_months"]].head())
display(exceptions.exception_reason.value_counts().rename("rows").to_frame())
note(f"**D:** {len(call_data)} linhas preservadas, {int(call_data.eligible_account_call.sum())} elegíveis e {len(exceptions)} exceções. Janelas: {int(call_data.in_last_6_months.sum())} e {int(call_data.in_last_12_months.sum())} chamadas observáveis. Exceções não são chamadas atribuídas nem exclusões da Bronze.")
````

**Saída 1 · In [5]**


````text
   source_row unique_id                   account  call_date  \
0           2         1  CloudLedger Technologies 2025-12-17   
1           3         2       MeterPoint Software 2026-01-29   
2           4         3            Signal Foundry 2026-10-11   
3           5         4         Covalent Insights 2026-03-22   
4           6         5          Vectorpath Group 2026-05-17   

   eligible_account_call  in_last_6_months  in_last_12_months  
0                   True             False               True  
1                   True             False               True  
2                   True              True               True  
3                   True             False               True  
4                   True             False               True
````

**Saída 2 · In [5]**


````text
                               rows
exception_reason                   
missing_identity                364
missing_identity;invalid_date     3
invalid_date                      1
````

**Saída 3 · In [5]**

**D:** 867 linhas preservadas, 499 elegíveis e 368 exceções. Janelas: 242 e 499 chamadas observáveis. Exceções não são chamadas atribuídas nem exclusões da Bronze.

## E. Channel Activity
Uma linha por canal-trimestre. Tipar contagens como inteiros somente após validar valores não negativos, finitos e inteiros. Preservar zeros e extremos. Quarter Start é data derivada da etiqueta do trimestre, não data de evento. Não presumir cobertura integral do trimestre. Não fazer join com oportunidades neste estágio.

#### In [6] · Python


````python
def build_channels():
    d=raw_frame(channels,"Channel Activity")
    d["source_channel"]=nullable(channels["Source Channel"])
    d["quarter"]=nullable(channels.Quarter)
    assert d.quarter.str.fullmatch(r"\d{4} Q[1-4]").all()
    d["quarter_start"]=pd.PeriodIndex(d.quarter.str.replace(" ","",regex=False),freq="Q").start_time
    for raw,new in [("Outreach Volume","outreach_volume"),("Meetings Held","meetings_held")]:
        x=pd.to_numeric(channels[raw],errors="raise")
        assert x.notna().all() and x.ge(0).all() and x.mod(1).eq(0).all()
        d[new]=x.astype("int64")
    d=attach_row_flags(d,ch,"dq_channel_")
    d["outreach_denominator_positive"]=d.outreach_volume.gt(0)
    assert not d.duplicated(["source_channel","quarter"]).any()
    return d.sort_values("source_row").reset_index(drop=True)
channel_activity=build_channels()
display(channel_activity[["source_channel","quarter","quarter_start","outreach_volume","meetings_held","dq_channel_outreach_iqr_candidate"]])
note(f"**E:** {len(channel_activity)} registros, {int(channel_activity.dq_channel_outreach_iqr_candidate.sum())} extremos preservados e {int((~channel_activity.outreach_denominator_positive).sum())} denominador zero. Sem imputação ou winsorização.")
````

**Saída 1 · In [6]**


````text
                   source_channel  quarter quarter_start  outreach_volume  \
0                   Cold Outbound  2025 Q4    2025-10-01              420   
1                   Cold Outbound  2026 Q1    2026-01-01              520   
2                   Cold Outbound  2026 Q2    2026-04-01              560   
3                   Cold Outbound  2026 Q3    2026-07-01              480   
4                   Cold Outbound  2026 Q4    2026-10-01              430   
5                      Conference  2025 Q4    2025-10-01               24   
6                      Conference  2026 Q1    2026-01-01               85   
7                      Conference  2026 Q2    2026-04-01               52   
8                      Conference  2026 Q3    2026-07-01               96   
9                      Conference  2026 Q4    2026-10-01               48   
10               Referral Partner  2025 Q4    2025-10-01                9   
11               Referral Partner  2026 Q1    2026-01-01               13   
12               Referral Partner  2026 Q2    2026-04-01               15   
13               Referral Partner  2026 Q3    2026-07-01               14   
14               Referral Partner  2026 Q4    2026-10-01               13   
15                        Advisor  2025 Q4    2025-10-01                8   
16                        Advisor  2026 Q1    2026-01-01               10   
17                        Advisor  2026 Q2    2026-04-01               12   
18                        Advisor  2026 Q3    2026-07-01               11   
19                        Advisor  2026 Q4    2026-10-01               11   
20          Warm Intro (Internal)  2025 Q4    2025-10-01               18   
21          Warm Intro (Internal)  2026 Q1    2026-01-01               22   
22          Warm Intro (Internal)  2026 Q2    2026-04-01               26   
23          Warm Intro (Internal)  2026 Q3    2026-07-01               27   
24          Warm Intro (Internal)  2026 Q4    2026-10-01               25   
25  Warm Intro (Investor Network)  2025 Q4    2025-10-01                6   
26  Warm Intro (Investor Network)  2026 Q1    2026-01-01                8   
27  Warm Intro (Investor Network)  2026 Q2    2026-04-01                9   
28  Warm Intro (Investor Network)  2026 Q3    2026-07-01                9   
29  Warm Intro (Investor Network)  2026 Q4    2026-10-01                9   
30                 Expert Network  2025 Q4    2025-10-01                0   
31                 Expert Network  2026 Q1    2026-01-01                5   
32                 Expert Network  2026 Q2    2026-04-01                7   
33                 Expert Network  2026 Q3    2026-07-01                8   
34                 Expert Network  2026 Q4    2026-10-01                6   

    meetings_held  dq_channel_outreach_iqr_candidate  
0              14                               True  
1              19                               True  
2              22                               True  
3              20                               True  
4              17                               True  
5               5                              False  
6              20                               True  
7              12                              False  
8              23                               True  
9              11                              False  
10              5                              False  
11              8                              False  
12              9                              False  
13              9                              False  
14              8                              False  
15              4                              False  
16              5                              False  
17              6                              False  
18              6                              False  
19              5                              False  
20              7                              False  
21              9                              False  
22             10                              False  
23             11                              False  
24              9                              False  
25              3                              False  
26              4                              False  
27              5                              False  
28              5                              False  
29              5                              False  
30              0                              False  
31              3                              False  
32              4                              False  
33              4                              False  
34              3                              False
````

**Saída 2 · In [6]**

**E:** 35 registros, 7 extremos preservados e 1 denominador zero. Sem imputação ou winsorização.

## F. Persistência tipada
Guardar as seis tabelas em DuckDB (schema silver) e exportar Parquet ordenado. Forçar DECIMAL(38,6) para valor anual e DATE para datas, não floats. Raw é texto; campos ausentes analíticos permanecem SQL NULL. Gerar manifest com hashes de Parquet, linhas e tipos. Não publicar arquivo binário DuckDB no Git; publicar Parquet e manifest, disponibilizar DuckDB via artifact. Reexecução substitui tabelas, não acrescenta linhas. Banco binário pode variar internamente; idempotência será verificada por igualdade dos hashes Parquet e reconciliação lógica.

#### In [7] · Python


````python
tables={"opportunity_detail":detail,"opportunity":opportunity,"opportunity_category":category,"call_data":call_data,"call_exceptions":exceptions,"channel_activity":channel_activity}
def qid(s): return '"'+s.replace('"','""')+'"'
def persist(tables,dest):
    dest.mkdir(parents=True,exist_ok=True)
    db=dest/"silver.duckdb"
    with duckdb.connect(str(db)) as cx:
        cx.execute("CREATE SCHEMA IF NOT EXISTS silver.silver")
        manifest=[]
        for name,df in tables.items():
            cx.register("input_df",df)
            datecols=[c for c in df if pd.api.types.is_datetime64_any_dtype(df[c])]
            selections=[]
            for c in df:
                col=qid(c)
                if c=="annual_deal_value": expr=f"CAST({col} AS DECIMAL(38,6)) AS {col}"
                elif c in datecols: expr=f"CAST({col} AS DATE) AS {col}"
                else: expr=col
                selections.append(expr)
            sql=f"CREATE OR REPLACE TABLE silver.silver.{qid(name)} AS SELECT "+", ".join(selections)+" FROM input_df"
            print("SQL executado:",sql)
            cx.execute(sql)
            cx.unregister("input_df")
            order={"opportunity":"opportunity_id","opportunity_category":"opportunity_id, data_category"}.get(name,"source_row")
            target=dest/(name+".parquet")
            if target.exists(): target.unlink()
            cx.execute(f"COPY (SELECT * FROM silver.silver.{qid(name)} ORDER BY {order}) TO ? (FORMAT PARQUET, COMPRESSION ZSTD)",[str(target)])
            rows=cx.execute(f"SELECT COUNT(*) FROM silver.silver.{qid(name)}").fetchone()[0]
            types=cx.execute(f"DESCRIBE silver.silver.{qid(name)}").df()
            assert rows==len(df)
            manifest.append({"table":name,"rows":rows,"columns":len(types),"parquet_sha256":hashlib.sha256(target.read_bytes()).hexdigest(),"source_sha256":source_hash,"schema_json":json.dumps(dict(zip(types.column_name,types.column_type)),sort_keys=True,separators=(",",":"))})
    manifest=pd.DataFrame(manifest).sort_values("table").reset_index(drop=True)
    manifest.to_csv(dest/"silver_manifest.csv",index=False)
    return manifest
manifest=persist(tables,SILVER)
display(manifest[["table","rows","columns","parquet_sha256"]])
note("**F:** seis tabelas materializadas em DuckDB e Parquet com manifest de linhagem e schema.")
````

**Saída 1 · In [7]**


````text
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity_detail" AS SELECT "source_row", "account_raw", "est_annual_deal_value_raw", "consolidated_owner_raw", "partnerships_owner_raw", "data_strategy_owner_raw", "opportunity_id_raw", "opportunity_stage_raw", "data_category_raw", "term_start_raw", "term_end_raw", "team_name_raw", "partner_status_raw", "integration_model_raw", "evaluation_end_date_raw", "opportunity_type_raw", "loss_reason_raw", "source_channel_raw", "source_sheet", "source_sha256", "opportunity_id", "account", "opportunity_stage", "data_category", "integration_model", "team_name", "source_channel", "consolidated_owner", "partnerships_owner", "data_strategy_owner", "partner_status", "opportunity_type", "loss_reason", CAST("annual_deal_value" AS DECIMAL(38,6)) AS "annual_deal_value", CAST("term_start_parsed" AS DATE) AS "term_start_parsed", "dq_term_start_invalid", "dq_term_start_ambiguous_format", CAST("term_end_parsed" AS DATE) AS "term_end_parsed", "dq_term_end_invalid", "dq_term_end_ambiguous_format", CAST("evaluation_end_date_parsed" AS DATE) AS "evaluation_end_date_parsed", "dq_evaluation_end_date_invalid", "dq_evaluation_end_date_ambiguous_format", CAST("contract_start" AS DATE) AS "contract_start", CAST("contract_end" AS DATE) AS "contract_end", "contract_duration_days", "dq_temporal_start_missing", "dq_temporal_start_invalid", "dq_temporal_start_ambiguous_format", "dq_temporal_end_missing", "dq_temporal_end_invalid", "dq_temporal_end_ambiguous_format", "dq_temporal_evaluation_missing", "dq_temporal_evaluation_invalid", "dq_temporal_evaluation_ambiguous_format", "dq_temporal_end_before_start", "dq_temporal_end_equals_start", "dq_temporal_eval_after_start", "dq_temporal_eval_after_end", "dq_temporal_won_missing_start", "dq_temporal_won_missing_end", "dq_temporal_won_invalid_start", "dq_temporal_won_invalid_end", "dq_temporal_nonwon_contract_fields", "dq_temporal_won_pair_unusable", "dq_temporal_won_start_future", "dq_temporal_won_end_before_cutoff", "dq_temporal_evaluation_past_cutoff", "dq_conditional_lost_missing_reason", "dq_conditional_nonlost_has_reason", "dq_conditional_won_missing_contract", "dq_conditional_evaluation_missing_end", "dq_conditional_reporting_owner_missing", "dq_conditional_partnerships_owner_missing", "dq_conditional_strategy_owner_missing", "dq_conditional_unexpected_opportunity_stage", "dq_conditional_unexpected_partner_status", "dq_conditional_unexpected_opportunity_type", "dq_conditional_annual_value_invalid", "dq_conditional_annual_value_zero", "dq_conditional_id_format_length_alert", "dq_id_stage_conflict", "dq_id_term_start_conflict", "dq_id_term_end_conflict", "dq_id_multi_integration", "dq_id_evaluation_end_conflict", "dq_id_loss_reason_conflict", "dq_id_repeated_pair", "dq_id_flag_count" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity" AS SELECT "opportunity_id", "account", "team_name", "source_channel", "consolidated_owner", "partnerships_owner", "data_strategy_owner", "partner_status", "opportunity_type", "analytic_status", CAST("annual_deal_value" AS DECIMAL(38,6)) AS "annual_deal_value", "detail_rows", "source_rows_json", "source_sha256", "observed_stages_json", "categories_json", "integration_models_json", "loss_reasons_observed_json", "term_start_raw_values_json", "term_end_raw_values_json", "evaluation_end_raw_values_json", "loss_reason", "dq_stage_conflict", "dq_id_format_alert", "dq_owner_missing", CAST("contract_start" AS DATE) AS "contract_start", CAST("contract_end" AS DATE) AS "contract_end", "contract_duration_days" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity_category" AS SELECT "opportunity_id", "data_category", "detail_rows", "source_rows_json", "source_sha256" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."call_data" AS SELECT "source_row", "unique_id_raw", "account_raw", "owner_raw", "date_raw", "source_sheet", "source_sha256", "unique_id", "account", "owner", CAST("call_date" AS DATE) AS "call_date", "dq_invalid_date", "dq_missing_identity", "dq_unique_nonblank_id", "dq_matched_account", "eligible_account_call", "eligible_owner_call", "in_last_6_months", "in_last_12_months", CAST("window_cutoff" AS DATE) AS "window_cutoff", "dq_call_missing_id", "dq_call_missing_account", "dq_call_missing_owner", "dq_call_missing_date", "dq_call_invalid_date", "dq_call_ambiguous_date_format", "dq_call_exact_duplicate_group", "dq_call_matched_account", "dq_call_unique_nonblank_id", "dq_call_eligible_account_call_candidate", "dq_call_eligible_owner_candidate", "exception_reason" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."call_exceptions" AS SELECT "source_row", "unique_id_raw", "account_raw", "owner_raw", "date_raw", "source_sheet", "source_sha256", "unique_id", "account", "owner", CAST("call_date" AS DATE) AS "call_date", "dq_invalid_date", "dq_missing_identity", "dq_unique_nonblank_id", "dq_matched_account", "eligible_account_call", "eligible_owner_call", "in_last_6_months", "in_last_12_months", CAST("window_cutoff" AS DATE) AS "window_cutoff", "dq_call_missing_id", "dq_call_missing_account", "dq_call_missing_owner", "dq_call_missing_date", "dq_call_invalid_date", "dq_call_ambiguous_date_format", "dq_call_exact_duplicate_group", "dq_call_matched_account", "dq_call_unique_nonblank_id", "dq_call_eligible_account_call_candidate", "dq_call_eligible_owner_candidate", "exception_reason" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."channel_activity" AS SELECT "source_row", "source_channel_raw", "quarter_raw", "outreach_volume_raw", "meetings_held_raw", "source_sheet", "source_sha256", "source_channel", "quarter", CAST("quarter_start" AS DATE) AS "quarter_start", "outreach_volume", "meetings_held", "dq_channel_outreach_missing", "dq_channel_outreach_invalid", "dq_channel_outreach_negative", "dq_channel_outreach_fraction", "dq_channel_outreach_zero", "dq_channel_meetings_missing", "dq_channel_meetings_invalid", "dq_channel_meetings_negative", "dq_channel_meetings_fraction", "dq_channel_meetings_zero", "dq_channel_meeting_without_outreach", "dq_channel_meetings_gt_outreach", "dq_channel_outreach_without_meetings", "dq_channel_outreach_iqr_candidate", "dq_channel_invalid_quarter_format", "dq_channel_duplicate_key", "dq_channel_missing_key", "outreach_denominator_positive" FROM input_df
````

**Saída 2 · In [7]**


````text
                  table  rows  columns  \
0             call_data   867       32   
1       call_exceptions   368       32   
2      channel_activity    35       30   
3           opportunity   160       28   
4  opportunity_category   246        5   
5    opportunity_detail   253       89   

                                                     parquet_sha256  
0  eb67acce24bf4af8e9476113fd8357236b4b53cf1962deec028adaf349cb38f6  
1  0496d398c3fb7bce6efa43cd73d6b290dbeb8dca2d78437c6d0205885b327287  
2  c794e94968bead0844f992d4bdef0710a93f92d893a038ac7b6299078de203d7  
3  835e9ba368ccd8306ad5d0e99e1a742c116381b6637f70cff07c8c091502567c  
4  aaf819cce952dea72a21e3fba892594afc7aeb03fc8cf0b3531289975fe0410f  
5  fdc21e42bf5fbb810d97d7af4da0643ea91e6922e602a30b704cea8743467fc4
````

**Saída 3 · In [7]**

**F:** seis tabelas materializadas em DuckDB e Parquet com manifest de linhagem e schema.

## G. Testes de aceitação técnicos
Testar reconciliação de linhas, valores, estados, exceções, flags, integridade referencial e cardinalidade. Validar preservação de cada campo raw em relação ao CSV da Bronze. Usar agregações independentes por conta/canal; não criar KPI final. Comparar valores monetários como Decimal. Verificar que cada arquivo Parquet corresponde à tabela materializada.

#### In [8] · Python


````python
tests=[]
def verify(name,actual,expected):
    ok=bool(actual==expected)
    tests.append({"test":name,"actual":str(actual),"expected":str(expected),"passed":ok})
    assert ok,(name,actual,expected)
def verify_raw(d,raw,name):
    for field in raw.columns:
        if field=="source_row": continue
        verify(name+" raw "+field,bool(d[snake(field)+"_raw"].reset_index(drop=True).eq(raw[field].reset_index(drop=True)).all()),True)
verify_raw(detail,opp,"opportunity")
verify_raw(call_data,calls,"calls")
verify_raw(channel_activity,channels,"channel")
con.close()
con=duckdb.connect(str(SILVER/"silver.duckdb"),read_only=True)
counts=query("""
SELECT 'opportunity_detail' AS table_name, COUNT(*) AS n FROM silver.silver.opportunity_detail
UNION ALL SELECT 'opportunity',COUNT(*) FROM silver.silver.opportunity
UNION ALL SELECT 'opportunity_category',COUNT(*) FROM silver.silver.opportunity_category
UNION ALL SELECT 'call_data',COUNT(*) FROM silver.silver.call_data
UNION ALL SELECT 'call_exceptions',COUNT(*) FROM silver.silver.call_exceptions
UNION ALL SELECT 'channel_activity',COUNT(*) FROM silver.silver.channel_activity
""")
for name,expected in {"opportunity_detail":253,"opportunity":160,"opportunity_category":246,"call_data":867,"call_exceptions":368,"channel_activity":35}.items():
    verify(name+" row count",int(counts.loc[counts.table_name.eq(name),"n"].iloc[0]),expected)
def scalar(sql):
    print("SQL executado:",sql)
    result=con.execute(sql).fetchone()[0]
    print("Resultado:",result)
    return result
verify("unique opportunity ID",scalar("SELECT COUNT(DISTINCT opportunity_id) FROM silver.silver.opportunity"),160)
verify("unique detail triple",scalar("SELECT COUNT(DISTINCT (opportunity_id,data_category,integration_model)) FROM silver.silver.opportunity_detail"),253)
verify("unique category pair",scalar("SELECT COUNT(DISTINCT (opportunity_id,data_category)) FROM silver.silver.opportunity_category"),246)
verify("unique channel quarter",scalar("SELECT COUNT(DISTINCT (source_channel,quarter)) FROM silver.silver.channel_activity"),35)
verify("accounts",scalar("SELECT COUNT(DISTINCT account) FROM silver.silver.opportunity"),83)
verify("detail references opportunity",scalar("SELECT COUNT(*) FROM silver.silver.opportunity_detail d LEFT JOIN silver.silver.opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL"),0)
verify("category references opportunity",scalar("SELECT COUNT(*) FROM silver.silver.opportunity_category c LEFT JOIN silver.silver.opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL"),0)
verify("detail lineage matches opportunity",scalar("SELECT COUNT(*) FROM silver.silver.opportunity o JOIN (SELECT opportunity_id, COUNT(*) n FROM silver.silver.opportunity_detail GROUP BY 1) d USING(opportunity_id) WHERE o.detail_rows<>d.n"),0)
verify("category lineage",scalar("SELECT SUM(detail_rows) FROM silver.silver.opportunity_category"),253)
verify("annual value detail raw grain",scalar("SELECT SUM(annual_deal_value) FROM silver.silver.opportunity_detail"),Decimal("101525276"))
verify("annual value one per ID",scalar("SELECT SUM(annual_deal_value) FROM silver.silver.opportunity"),Decimal("57423170"))
verify("ambiguous IDs",scalar("SELECT COUNT(*) FROM silver.silver.opportunity WHERE analytic_status='Ambiguous'"),5)
verify("ambiguous value",scalar("SELECT SUM(annual_deal_value) FROM silver.silver.opportunity WHERE analytic_status='Ambiguous'"),Decimal("974667"))
status=query("SELECT analytic_status,COUNT(*) AS ids,SUM(annual_deal_value) AS annual_value FROM silver.silver.opportunity GROUP BY 1 ORDER BY 1")
verify("status population",dict(zip(status.analytic_status,status.ids)),{"Ambiguous":5,"Closed Lost":101,"Closed Won":36,"Data Evaluation":18})
verify("anomalous ID kept",scalar("SELECT COUNT(*) FROM silver.silver.opportunity WHERE dq_id_format_alert"),1)
verify("role-missing IDs",scalar("SELECT COUNT(*) FROM silver.silver.opportunity WHERE dq_owner_missing"),21)
verify("invalid date cells",scalar("SELECT SUM(CAST(dq_term_start_invalid AS INT)+CAST(dq_term_end_invalid AS INT)+CAST(dq_evaluation_end_date_invalid AS INT)) FROM silver.silver.opportunity_detail"),3)
verify("inverted contract pairs",scalar("SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE dq_temporal_end_before_start"),3)
verify("invalid order duration null",scalar("SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE dq_temporal_end_before_start AND contract_duration_days IS NOT NULL"),0)
verify("non-won contractual date absent",scalar("SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE opportunity_stage<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)"),0)
verify("observed Won valid durations",scalar("SELECT COUNT(contract_duration_days) FROM silver.silver.opportunity_detail"),39)
verify("eligible calls",scalar("SELECT COUNT(*) FROM silver.silver.call_data WHERE eligible_account_call"),499)
verify("eligible call IDs distinct",scalar("SELECT COUNT(DISTINCT unique_id) FROM silver.silver.call_data WHERE eligible_account_call"),499)
verify("call exception coverage",scalar("SELECT COUNT(*) FROM silver.silver.call_data c LEFT JOIN silver.silver.call_exceptions e USING(source_row) WHERE (NOT c.eligible_account_call AND e.source_row IS NULL) OR (c.eligible_account_call AND e.source_row IS NOT NULL)"),0)
verify("invalid calls",scalar("SELECT COUNT(*) FROM silver.silver.call_data WHERE dq_invalid_date"),4)
verify("6 months",scalar("SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_6_months"),242)
verify("12 months",scalar("SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_12_months"),499)
verify("6m subset 12m",scalar("SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_6_months AND NOT in_last_12_months"),0)
verify("outreach total",scalar("SELECT SUM(outreach_volume) FROM silver.silver.channel_activity"),3016)
verify("meetings total",scalar("SELECT SUM(meetings_held) FROM silver.silver.channel_activity"),310)
verify("outreach extremes",scalar("SELECT COUNT(*) FROM silver.silver.channel_activity WHERE dq_channel_outreach_iqr_candidate"),7)
verify("zero denom",scalar("SELECT COUNT(*) FROM silver.silver.channel_activity WHERE NOT outreach_denominator_positive"),1)
verify("all opportunity channels in activity",scalar("SELECT COUNT(*) FROM silver.silver.opportunity o WHERE NOT EXISTS(SELECT 1 FROM silver.silver.channel_activity c WHERE c.source_channel=o.source_channel)"),0)
verify("eligible call accounts in opportunities",scalar("SELECT COUNT(*) FROM silver.silver.call_data c WHERE eligible_account_call AND NOT EXISTS(SELECT 1 FROM silver.silver.opportunity o WHERE o.account=c.account)"),0)
for name in tables:
    # EXCEPT ALL in both directions: equality of persisted data, including multiplicity.
    path=str(SILVER/(name+".parquet"))
    sql=f"SELECT COUNT(*) FROM ((SELECT * FROM silver.silver.{qid(name)} EXCEPT ALL SELECT * FROM read_parquet(?)) UNION ALL (SELECT * FROM read_parquet(?) EXCEPT ALL SELECT * FROM silver.silver.{qid(name)}))"
    verify(name+" parquet roundtrip",con.execute(sql,[path,path]).fetchone()[0],0)
display(pd.DataFrame(tests))
note(f"**G:** {len(tests)} verificações técnicas concluídas; linhas, chaves, valores, flags e Parquet reconciliados. Os testes confirmam implementação sob as políticas documentadas, não acurácia comercial externa.")
````

**Saída 1 · In [8]**


````text
SQL executado:
SELECT 'opportunity_detail' AS table_name, COUNT(*) AS n FROM silver.silver.opportunity_detail
UNION ALL SELECT 'opportunity',COUNT(*) FROM silver.silver.opportunity
UNION ALL SELECT 'opportunity_category',COUNT(*) FROM silver.silver.opportunity_category
UNION ALL SELECT 'call_data',COUNT(*) FROM silver.silver.call_data
UNION ALL SELECT 'call_exceptions',COUNT(*) FROM silver.silver.call_exceptions
UNION ALL SELECT 'channel_activity',COUNT(*) FROM silver.silver.channel_activity

Resultado: 6 linha(s)
````

**Saída 2 · In [8]**


````text
             table_name    n
0    opportunity_detail  253
1           opportunity  160
2  opportunity_category  246
3             call_data  867
4       call_exceptions  368
5      channel_activity   35
````

**Saída 3 · In [8]**


````text
SQL executado: SELECT COUNT(DISTINCT opportunity_id) FROM silver.silver.opportunity
Resultado: 160
SQL executado: SELECT COUNT(DISTINCT (opportunity_id,data_category,integration_model)) FROM silver.silver.opportunity_detail
Resultado: 253
SQL executado: SELECT COUNT(DISTINCT (opportunity_id,data_category)) FROM silver.silver.opportunity_category
Resultado: 246
SQL executado: SELECT COUNT(DISTINCT (source_channel,quarter)) FROM silver.silver.channel_activity
Resultado: 35
SQL executado: SELECT COUNT(DISTINCT account) FROM silver.silver.opportunity
Resultado: 83
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity_detail d LEFT JOIN silver.silver.opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity_category c LEFT JOIN silver.silver.opportunity o USING(opportunity_id) WHERE o.opportunity_id IS NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity o JOIN (SELECT opportunity_id, COUNT(*) n FROM silver.silver.opportunity_detail GROUP BY 1) d USING(opportunity_id) WHERE o.detail_rows<>d.n
Resultado: 0
SQL executado: SELECT SUM(detail_rows) FROM silver.silver.opportunity_category
Resultado: 253
SQL executado: SELECT SUM(annual_deal_value) FROM silver.silver.opportunity_detail
Resultado: 101525276.000000
SQL executado: SELECT SUM(annual_deal_value) FROM silver.silver.opportunity
Resultado: 57423170.000000
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity WHERE analytic_status='Ambiguous'
Resultado: 5
SQL executado: SELECT SUM(annual_deal_value) FROM silver.silver.opportunity WHERE analytic_status='Ambiguous'
Resultado: 974667.000000
SQL executado:
SELECT analytic_status,COUNT(*) AS ids,SUM(annual_deal_value) AS annual_value FROM silver.silver.opportunity GROUP BY 1 ORDER BY 1

Resultado: 4 linha(s)
````

**Saída 4 · In [8]**


````text
   analytic_status  ids  annual_value
0        Ambiguous    5      974667.0
1      Closed Lost  101    39482334.0
2       Closed Won   36    15989661.0
3  Data Evaluation   18      976508.0
````

**Saída 5 · In [8]**


````text
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity WHERE dq_id_format_alert
Resultado: 1
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity WHERE dq_owner_missing
Resultado: 21
SQL executado: SELECT SUM(CAST(dq_term_start_invalid AS INT)+CAST(dq_term_end_invalid AS INT)+CAST(dq_evaluation_end_date_invalid AS INT)) FROM silver.silver.opportunity_detail
Resultado: 3
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE dq_temporal_end_before_start
Resultado: 3
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE dq_temporal_end_before_start AND contract_duration_days IS NOT NULL
Resultado: 0
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity_detail WHERE opportunity_stage<>'Closed Won' AND (contract_start IS NOT NULL OR contract_end IS NOT NULL)
Resultado: 0
SQL executado: SELECT COUNT(contract_duration_days) FROM silver.silver.opportunity_detail
Resultado: 39
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data WHERE eligible_account_call
Resultado: 499
SQL executado: SELECT COUNT(DISTINCT unique_id) FROM silver.silver.call_data WHERE eligible_account_call
Resultado: 499
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data c LEFT JOIN silver.silver.call_exceptions e USING(source_row) WHERE (NOT c.eligible_account_call AND e.source_row IS NULL) OR (c.eligible_account_call AND e.source_row IS NOT NULL)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data WHERE dq_invalid_date
Resultado: 4
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_6_months
Resultado: 242
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_12_months
Resultado: 499
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data WHERE in_last_6_months AND NOT in_last_12_months
Resultado: 0
SQL executado: SELECT SUM(outreach_volume) FROM silver.silver.channel_activity
Resultado: 3016
SQL executado: SELECT SUM(meetings_held) FROM silver.silver.channel_activity
Resultado: 310
SQL executado: SELECT COUNT(*) FROM silver.silver.channel_activity WHERE dq_channel_outreach_iqr_candidate
Resultado: 7
SQL executado: SELECT COUNT(*) FROM silver.silver.channel_activity WHERE NOT outreach_denominator_positive
Resultado: 1
SQL executado: SELECT COUNT(*) FROM silver.silver.opportunity o WHERE NOT EXISTS(SELECT 1 FROM silver.silver.channel_activity c WHERE c.source_channel=o.source_channel)
Resultado: 0
SQL executado: SELECT COUNT(*) FROM silver.silver.call_data c WHERE eligible_account_call AND NOT EXISTS(SELECT 1 FROM silver.silver.opportunity o WHERE o.account=c.account)
Resultado: 0
````

**Saída 6 · In [8]**


````text
                                       test  \
0                   opportunity raw Account   
1    opportunity raw Est. Annual Deal Value   
2        opportunity raw Consolidated Owner   
3        opportunity raw Partnerships Owner   
4       opportunity raw Data Strategy Owner   
5            opportunity raw Opportunity ID   
6         opportunity raw Opportunity Stage   
7             opportunity raw Data Category   
8                opportunity raw Term Start   
9                  opportunity raw Term End   
10                opportunity raw Team Name   
11           opportunity raw Partner Status   
12        opportunity raw Integration Model   
13      opportunity raw Evaluation End Date   
14         opportunity raw Opportunity Type   
15              opportunity raw Loss Reason   
16           opportunity raw Source Channel   
17                      calls raw Unique ID   
18                        calls raw Account   
19                          calls raw Owner   
20                           calls raw Date   
21               channel raw Source Channel   
22                      channel raw Quarter   
23              channel raw Outreach Volume   
24                channel raw Meetings Held   
25             opportunity_detail row count   
26                    opportunity row count   
27           opportunity_category row count   
28                      call_data row count   
29                call_exceptions row count   
30               channel_activity row count   
31                    unique opportunity ID   
32                     unique detail triple   
33                     unique category pair   
34                   unique channel quarter   
35                                 accounts   
36            detail references opportunity   
37          category references opportunity   
38       detail lineage matches opportunity   
39                         category lineage   
40            annual value detail raw grain   
41                  annual value one per ID   
42                            ambiguous IDs   
43                          ambiguous value   
44                        status population   
45                        anomalous ID kept   
46                         role-missing IDs   
47                       invalid date cells   
48                  inverted contract pairs   
49              invalid order duration null   
50          non-won contractual date absent   
51             observed Won valid durations   
52                           eligible calls   
53               eligible call IDs distinct   
54                  call exception coverage   
55                            invalid calls   
56                                 6 months   
57                                12 months   
58                            6m subset 12m   
59                           outreach total   
60                           meetings total   
61                        outreach extremes   
62                               zero denom   
63     all opportunity channels in activity   
64  eligible call accounts in opportunities   
65     opportunity_detail parquet roundtrip   
66            opportunity parquet roundtrip   
67   opportunity_category parquet roundtrip   
68              call_data parquet roundtrip   
69        call_exceptions parquet roundtrip   
70       channel_activity parquet roundtrip   

                                                                           actual  \
0                                                                            True   
1                                                                            True   
2                                                                            True   
3                                                                            True   
4                                                                            True   
5                                                                            True   
6                                                                            True   
7                                                                            True   
8                                                                            True   
9                                                                            True   
10                                                                           True   
11                                                                           True   
12                                                                           True   
13                                                                           True   
14                                                                           True   
15                                                                           True   
16                                                                           True   
17                                                                           True   
18                                                                           True   
19                                                                           True   
20                                                                           True   
21                                                                           True   
22                                                                           True   
23                                                                           True   
24                                                                           True   
25                                                                            253   
26                                                                            160   
27                                                                            246   
28                                                                            867   
29                                                                            368   
30                                                                             35   
31                                                                            160   
32                                                                            253   
33                                                                            246   
34                                                                             35   
35                                                                             83   
36                                                                              0   
37                                                                              0   
38                                                                              0   
39                                                                            253   
40                                                               101525276.000000   
41                                                                57423170.000000   
42                                                                              5   
43                                                                  974667.000000   
44  {'Ambiguous': 5, 'Closed Lost': 101, 'Closed Won': 36, 'Data Evaluation': 18}   
45                                                                              1   
46                                                                             21   
47                                                                              3   
48                                                                              3   
49                                                                              0   
50                                                                              0   
51                                                                             39   
52                                                                            499   
53                                                                            499   
54                                                                              0   
55                                                                              4   
56                                                                            242   
57                                                                            499   
58                                                                              0   
59                                                                           3016   
60                                                                            310   
61                                                                              7   
62                                                                              1   
63                                                                              0   
64                                                                              0   
65                                                                              0   
66                                                                              0   
67                                                                              0   
68                                                                              0   
69                                                                              0   
70                                                                              0   

                                                                         expected  \
0                                                                            True   
1                                                                            True   
2                                                                            True   
3                                                                            True   
4                                                                            True   
5                                                                            True   
6                                                                            True   
7                                                                            True   
8                                                                            True   
9                                                                            True   
10                                                                           True   
11                                                                           True   
12                                                                           True   
13                                                                           True   
14                                                                           True   
15                                                                           True   
16                                                                           True   
17                                                                           True   
18                                                                           True   
19                                                                           True   
20                                                                           True   
21                                                                           True   
22                                                                           True   
23                                                                           True   
24                                                                           True   
25                                                                            253   
26                                                                            160   
27                                                                            246   
28                                                                            867   
29                                                                            368   
30                                                                             35   
31                                                                            160   
32                                                                            253   
33                                                                            246   
34                                                                             35   
35                                                                             83   
36                                                                              0   
37                                                                              0   
38                                                                              0   
39                                                                            253   
40                                                                      101525276   
41                                                                       57423170   
42                                                                              5   
43                                                                         974667   
44  {'Ambiguous': 5, 'Closed Lost': 101, 'Closed Won': 36, 'Data Evaluation': 18}   
45                                                                              1   
46                                                                             21   
47                                                                              3   
48                                                                              3   
49                                                                              0   
50                                                                              0   
51                                                                             39   
52                                                                            499   
53                                                                            499   
54                                                                              0   
55                                                                              4   
56                                                                            242   
57                                                                            499   
58                                                                              0   
59                                                                           3016   
60                                                                            310   
61                                                                              7   
62                                                                              1   
63                                                                              0   
64                                                                              0   
65                                                                              0   
66                                                                              0   
67                                                                              0   
68                                                                              0   
69                                                                              0   
70                                                                              0   

    passed  
0     True  
1     True  
2     True  
3     True  
4     True  
5     True  
6     True  
7     True  
8     True  
9     True  
10    True  
11    True  
12    True  
13    True  
14    True  
15    True  
16    True  
17    True  
18    True  
19    True  
20    True  
21    True  
22    True  
23    True  
24    True  
25    True  
26    True  
27    True  
28    True  
29    True  
30    True  
31    True  
32    True  
33    True  
34    True  
35    True  
36    True  
37    True  
38    True  
39    True  
40    True  
41    True  
42    True  
43    True  
44    True  
45    True  
46    True  
47    True  
48    True  
49    True  
50    True  
51    True  
52    True  
53    True  
54    True  
55    True  
56    True  
57    True  
58    True  
59    True  
60    True  
61    True  
62    True  
63    True  
64    True  
65    True  
66    True  
67    True  
68    True  
69    True  
70    True
````

**Saída 7 · In [8]**

**G:** 71 verificações técnicas concluídas; linhas, chaves, valores, flags e Parquet reconciliados. Os testes confirmam implementação sob as políticas documentadas, não acurácia comercial externa.

## H. Idempotência e imutabilidade
Executar novamente as funções de transformação a partir dos mesmos DataFrames brutos, não reutilizar as tabelas transformadas. Persistir novamente no mesmo destino com CREATE OR REPLACE; comparar hashes de todos os Parquet e do manifest, além de reconciliar a Bronze. Não exigir igualdade de bytes do arquivo DuckDB, cuja organização interna pode variar. Fechar conexão de leitura antes da substituição.

#### In [9] · Python


````python
con.close()
before_manifest_hash=hashlib.sha256((SILVER/"silver_manifest.csv").read_bytes()).hexdigest()
d2=build_detail()
o2=build_opportunity(d2)
b2=build_category(d2)
c2=build_calls()
h2=build_channels()
second={"opportunity_detail":d2,"opportunity":o2,"opportunity_category":b2,"call_data":c2,"call_exceptions":c2.loc[~c2.eligible_account_call].copy(),"channel_activity":h2}
manifest2=persist(second,SILVER)
for name in tables:
    pd.testing.assert_frame_equal(tables[name].reset_index(drop=True),second[name].reset_index(drop=True))
    verify(name+" repeated parquet hash",manifest.loc[manifest.table.eq(name),"parquet_sha256"].iloc[0],manifest2.loc[manifest2.table.eq(name),"parquet_sha256"].iloc[0])
verify("manifest repeated hash",hashlib.sha256((SILVER/"silver_manifest.csv").read_bytes()).hexdigest(),before_manifest_hash)
verify("Bronze hashes unchanged",all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items()),True)
verify("source SHA256 unchanged",hashlib.sha256(source.read_bytes()).hexdigest(),source_hash)
audit=pd.DataFrame(tests)
audit.to_csv(OUT/"SILVER_VALIDATION.csv",index=False)
display(audit.tail(9))
print("SILVER_METRICS_JSON",json.dumps({"tables":dict(zip(manifest2.table,manifest2.rows.astype(int))),"tests":len(audit),"passed":int(audit.passed.sum()),"idempotent_parquet":True,"bronze_unchanged":True,"source_unchanged":True}))
note(f"**H:** {len(audit)} verificações aprovadas, seis hashes Parquet e manifest idênticos após nova transformação e substituição das tabelas. Bronze e XLSX intactos. Silver implementada e validada tecnicamente; Quality Gate de saída (revisão formal de riscos e handoff) ainda é etapa separada. Nenhum KPI final ou Gold produzido.")
(OUT/"SILVER_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("SILVER_BUILD_AND_TECHNICAL_VALIDATION_COMPLETE")
````

**Saída 1 · In [9]**


````text
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity_detail" AS SELECT "source_row", "account_raw", "est_annual_deal_value_raw", "consolidated_owner_raw", "partnerships_owner_raw", "data_strategy_owner_raw", "opportunity_id_raw", "opportunity_stage_raw", "data_category_raw", "term_start_raw", "term_end_raw", "team_name_raw", "partner_status_raw", "integration_model_raw", "evaluation_end_date_raw", "opportunity_type_raw", "loss_reason_raw", "source_channel_raw", "source_sheet", "source_sha256", "opportunity_id", "account", "opportunity_stage", "data_category", "integration_model", "team_name", "source_channel", "consolidated_owner", "partnerships_owner", "data_strategy_owner", "partner_status", "opportunity_type", "loss_reason", CAST("annual_deal_value" AS DECIMAL(38,6)) AS "annual_deal_value", CAST("term_start_parsed" AS DATE) AS "term_start_parsed", "dq_term_start_invalid", "dq_term_start_ambiguous_format", CAST("term_end_parsed" AS DATE) AS "term_end_parsed", "dq_term_end_invalid", "dq_term_end_ambiguous_format", CAST("evaluation_end_date_parsed" AS DATE) AS "evaluation_end_date_parsed", "dq_evaluation_end_date_invalid", "dq_evaluation_end_date_ambiguous_format", CAST("contract_start" AS DATE) AS "contract_start", CAST("contract_end" AS DATE) AS "contract_end", "contract_duration_days", "dq_temporal_start_missing", "dq_temporal_start_invalid", "dq_temporal_start_ambiguous_format", "dq_temporal_end_missing", "dq_temporal_end_invalid", "dq_temporal_end_ambiguous_format", "dq_temporal_evaluation_missing", "dq_temporal_evaluation_invalid", "dq_temporal_evaluation_ambiguous_format", "dq_temporal_end_before_start", "dq_temporal_end_equals_start", "dq_temporal_eval_after_start", "dq_temporal_eval_after_end", "dq_temporal_won_missing_start", "dq_temporal_won_missing_end", "dq_temporal_won_invalid_start", "dq_temporal_won_invalid_end", "dq_temporal_nonwon_contract_fields", "dq_temporal_won_pair_unusable", "dq_temporal_won_start_future", "dq_temporal_won_end_before_cutoff", "dq_temporal_evaluation_past_cutoff", "dq_conditional_lost_missing_reason", "dq_conditional_nonlost_has_reason", "dq_conditional_won_missing_contract", "dq_conditional_evaluation_missing_end", "dq_conditional_reporting_owner_missing", "dq_conditional_partnerships_owner_missing", "dq_conditional_strategy_owner_missing", "dq_conditional_unexpected_opportunity_stage", "dq_conditional_unexpected_partner_status", "dq_conditional_unexpected_opportunity_type", "dq_conditional_annual_value_invalid", "dq_conditional_annual_value_zero", "dq_conditional_id_format_length_alert", "dq_id_stage_conflict", "dq_id_term_start_conflict", "dq_id_term_end_conflict", "dq_id_multi_integration", "dq_id_evaluation_end_conflict", "dq_id_loss_reason_conflict", "dq_id_repeated_pair", "dq_id_flag_count" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity" AS SELECT "opportunity_id", "account", "team_name", "source_channel", "consolidated_owner", "partnerships_owner", "data_strategy_owner", "partner_status", "opportunity_type", "analytic_status", CAST("annual_deal_value" AS DECIMAL(38,6)) AS "annual_deal_value", "detail_rows", "source_rows_json", "source_sha256", "observed_stages_json", "categories_json", "integration_models_json", "loss_reasons_observed_json", "term_start_raw_values_json", "term_end_raw_values_json", "evaluation_end_raw_values_json", "loss_reason", "dq_stage_conflict", "dq_id_format_alert", "dq_owner_missing", CAST("contract_start" AS DATE) AS "contract_start", CAST("contract_end" AS DATE) AS "contract_end", "contract_duration_days" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."opportunity_category" AS SELECT "opportunity_id", "data_category", "detail_rows", "source_rows_json", "source_sha256" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."call_data" AS SELECT "source_row", "unique_id_raw", "account_raw", "owner_raw", "date_raw", "source_sheet", "source_sha256", "unique_id", "account", "owner", CAST("call_date" AS DATE) AS "call_date", "dq_invalid_date", "dq_missing_identity", "dq_unique_nonblank_id", "dq_matched_account", "eligible_account_call", "eligible_owner_call", "in_last_6_months", "in_last_12_months", CAST("window_cutoff" AS DATE) AS "window_cutoff", "dq_call_missing_id", "dq_call_missing_account", "dq_call_missing_owner", "dq_call_missing_date", "dq_call_invalid_date", "dq_call_ambiguous_date_format", "dq_call_exact_duplicate_group", "dq_call_matched_account", "dq_call_unique_nonblank_id", "dq_call_eligible_account_call_candidate", "dq_call_eligible_owner_candidate", "exception_reason" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."call_exceptions" AS SELECT "source_row", "unique_id_raw", "account_raw", "owner_raw", "date_raw", "source_sheet", "source_sha256", "unique_id", "account", "owner", CAST("call_date" AS DATE) AS "call_date", "dq_invalid_date", "dq_missing_identity", "dq_unique_nonblank_id", "dq_matched_account", "eligible_account_call", "eligible_owner_call", "in_last_6_months", "in_last_12_months", CAST("window_cutoff" AS DATE) AS "window_cutoff", "dq_call_missing_id", "dq_call_missing_account", "dq_call_missing_owner", "dq_call_missing_date", "dq_call_invalid_date", "dq_call_ambiguous_date_format", "dq_call_exact_duplicate_group", "dq_call_matched_account", "dq_call_unique_nonblank_id", "dq_call_eligible_account_call_candidate", "dq_call_eligible_owner_candidate", "exception_reason" FROM input_df
SQL executado: CREATE OR REPLACE TABLE silver.silver."channel_activity" AS SELECT "source_row", "source_channel_raw", "quarter_raw", "outreach_volume_raw", "meetings_held_raw", "source_sheet", "source_sha256", "source_channel", "quarter", CAST("quarter_start" AS DATE) AS "quarter_start", "outreach_volume", "meetings_held", "dq_channel_outreach_missing", "dq_channel_outreach_invalid", "dq_channel_outreach_negative", "dq_channel_outreach_fraction", "dq_channel_outreach_zero", "dq_channel_meetings_missing", "dq_channel_meetings_invalid", "dq_channel_meetings_negative", "dq_channel_meetings_fraction", "dq_channel_meetings_zero", "dq_channel_meeting_without_outreach", "dq_channel_meetings_gt_outreach", "dq_channel_outreach_without_meetings", "dq_channel_outreach_iqr_candidate", "dq_channel_invalid_quarter_format", "dq_channel_duplicate_key", "dq_channel_missing_key", "outreach_denominator_positive" FROM input_df
````

**Saída 2 · In [9]**


````text
                                          test  \
71    opportunity_detail repeated parquet hash   
72           opportunity repeated parquet hash   
73  opportunity_category repeated parquet hash   
74             call_data repeated parquet hash   
75       call_exceptions repeated parquet hash   
76      channel_activity repeated parquet hash   
77                      manifest repeated hash   
78                     Bronze hashes unchanged   
79                     source SHA256 unchanged   

                                                              actual  \
71  fdc21e42bf5fbb810d97d7af4da0643ea91e6922e602a30b704cea8743467fc4   
72  835e9ba368ccd8306ad5d0e99e1a742c116381b6637f70cff07c8c091502567c   
73  aaf819cce952dea72a21e3fba892594afc7aeb03fc8cf0b3531289975fe0410f   
74  eb67acce24bf4af8e9476113fd8357236b4b53cf1962deec028adaf349cb38f6   
75  0496d398c3fb7bce6efa43cd73d6b290dbeb8dca2d78437c6d0205885b327287   
76  c794e94968bead0844f992d4bdef0710a93f92d893a038ac7b6299078de203d7   
77  b0462795db5a87feb11b54d580d98c0ea632456c09e295518cee1914c457b25f   
78                                                              True   
79  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede   

                                                            expected  passed  
71  fdc21e42bf5fbb810d97d7af4da0643ea91e6922e602a30b704cea8743467fc4    True  
72  835e9ba368ccd8306ad5d0e99e1a742c116381b6637f70cff07c8c091502567c    True  
73  aaf819cce952dea72a21e3fba892594afc7aeb03fc8cf0b3531289975fe0410f    True  
74  eb67acce24bf4af8e9476113fd8357236b4b53cf1962deec028adaf349cb38f6    True  
75  0496d398c3fb7bce6efa43cd73d6b290dbeb8dca2d78437c6d0205885b327287    True  
76  c794e94968bead0844f992d4bdef0710a93f92d893a038ac7b6299078de203d7    True  
77  b0462795db5a87feb11b54d580d98c0ea632456c09e295518cee1914c457b25f    True  
78                                                              True    True  
79  42d4124869885eb2cafee69b2ef0340d1de4a627b4ea90078da6a0130cb2cede    True
````

**Saída 3 · In [9]**


````text
SILVER_METRICS_JSON {"tables": {"call_data": 867, "call_exceptions": 368, "channel_activity": 35, "opportunity": 160, "opportunity_category": 246, "opportunity_detail": 253}, "tests": 80, "passed": 80, "idempotent_parquet": true, "bronze_unchanged": true, "source_unchanged": true}
````

**Saída 4 · In [9]**

**H:** 80 verificações aprovadas, seis hashes Parquet e manifest idênticos após nova transformação e substituição das tabelas. Bronze e XLSX intactos. Silver implementada e validada tecnicamente; Quality Gate de saída (revisão formal de riscos e handoff) ainda é etapa separada. Nenhum KPI final ou Gold produzido.

**Saída 5 · In [9]**


````text
SILVER_BUILD_AND_TECHNICAL_VALIDATION_COMPLETE
````

