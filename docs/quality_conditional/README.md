# Data Quality 03.6 | caderno executado

Este documento é gerado diretamente do notebook executado no GitHub Actions. Não há resultados simulados. Cada célula preserva código, ordem, saídas e interpretação.

[Notebook executado (.ipynb)](../../notebooks/executed/03_6_quality_conditional.executed.ipynb)

# 03.6 | Data Quality — completude condicional, domínios e identidade residual

**Teacher:** hipótese, código, output, interpretação, decisão candidata. Enunciado: Consolidated Owner é o responsável único para reporting; Partnerships Owner é o responsável pela oportunidade; Data Strategy Owner trabalha com Partnerships e possui avaliação/integração. Loss Reason descreve o motivo de negócio perdido. Term Start/End são datas contratuais de negócio ganho; Evaluation End Date é fim da avaliação. Dicionário não obriga todos os campos em todas as fases. Regras de exigibilidade inferidas para os indicadores são explicitamente candidatas. Não imputar responsável, categoria, status ou data. Sem Silver.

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
findings=["# Data Quality 03.6 | Completude condicional",f"Commit executado: {os.environ.get('GITHUB_SHA','local')}"]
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

## A. Distinguir completude global de condicional
Um campo vazio não é necessariamente um erro. Agrupar por estágio e calcular o denominador correto. Loss Reason é aplicável a Closed Lost; sua ausência em Won ou Evaluation é esperada. Term Start/End são pertinentes a Won, com validade cronológica já investigada. Evaluation End Date ausente em Lost/Won pode indicar avaliação não documentada ou não realizada; não inferir obrigatoriedade universal. Para Evaluation, ausência é alerta, não prova violação de regra obrigatória.

#### In [2] · Python


````python
coverage=query("""
SELECT "Opportunity Stage" AS stage,COUNT(*) AS rows,
 COUNT(*) FILTER(WHERE trim("Loss Reason")='') AS missing_loss,
 COUNT(*) FILTER(WHERE trim("Term Start")='') AS missing_start,
 COUNT(*) FILTER(WHERE trim("Term End")='') AS missing_end,
 COUNT(*) FILTER(WHERE trim("Evaluation End Date")='') AS missing_eval,
 COUNT(*) FILTER(WHERE trim("Consolidated Owner")='') AS missing_reporting_owner,
 COUNT(*) FILTER(WHERE trim("Partnerships Owner")='') AS missing_partnerships_owner,
 COUNT(*) FILTER(WHERE trim("Data Strategy Owner")='') AS missing_strategy_owner
FROM opportunities GROUP BY 1 ORDER BY 1
""")
print("COVERAGE_JSON",coverage.to_json(orient="records"))
stage=opp["Opportunity Stage"]
won=stage.eq("Closed Won"); lost=stage.eq("Closed Lost"); evaluation=stage.eq("Data Evaluation")
blank={c:opp[c].str.strip().eq("") for c in opp.columns if c!="source_row"}
flags=pd.DataFrame(index=opp.index)
flags["lost_missing_reason"]=lost&blank["Loss Reason"]
flags["nonlost_has_reason"]=~lost&~blank["Loss Reason"]
flags["won_missing_contract"]=won&(blank["Term Start"]|blank["Term End"])
flags["evaluation_missing_end"]=evaluation&blank["Evaluation End Date"]
flags["reporting_owner_missing"]=blank["Consolidated Owner"]
flags["partnerships_owner_missing"]=blank["Partnerships Owner"]
flags["strategy_owner_missing"]=blank["Data Strategy Owner"]
applicability=[]
for name,pop,violation in [
("Loss Reason: Lost",lost,flags.lost_missing_reason),
("Loss Reason: non-Lost should be blank",~lost,flags.nonlost_has_reason),
("Contract dates: Won",won,flags.won_missing_contract),
("Evaluation end: Evaluation (alert)",evaluation,flags.evaluation_missing_end),
("Consolidated Owner: all",pd.Series(True,index=opp.index),flags.reporting_owner_missing)]:
    applicability.append({"rule":name,"applicable_rows":int(pop.sum()),"violating_rows":int(violation.sum()),"affected_ids":opp.loc[violation,"Opportunity ID"].nunique()})
app=pd.DataFrame(applicability)
display(app)
print("APPLICABILITY_JSON",app.to_json(orient="records"))
note("**A — completude condicional:** "+ "; ".join(f"{r.rule}: {r.violating_rows}/{r.applicable_rows} linhas" for r in app.itertuples())+". Preenchimento não certifica validade do valor; datas inválidas já identificadas em 03.4.")
````

**Saída 1 · In [2]**


````text
SQL executado:
SELECT "Opportunity Stage" AS stage,COUNT(*) AS rows,
 COUNT(*) FILTER(WHERE trim("Loss Reason")='') AS missing_loss,
 COUNT(*) FILTER(WHERE trim("Term Start")='') AS missing_start,
 COUNT(*) FILTER(WHERE trim("Term End")='') AS missing_end,
 COUNT(*) FILTER(WHERE trim("Evaluation End Date")='') AS missing_eval,
 COUNT(*) FILTER(WHERE trim("Consolidated Owner")='') AS missing_reporting_owner,
 COUNT(*) FILTER(WHERE trim("Partnerships Owner")='') AS missing_partnerships_owner,
 COUNT(*) FILTER(WHERE trim("Data Strategy Owner")='') AS missing_strategy_owner
FROM opportunities GROUP BY 1 ORDER BY 1

Resultado: 3 linha(s)
````

**Saída 2 · In [2]**


````text
             stage  rows  missing_loss  missing_start  missing_end  \
0      Closed Lost   192             0              0          164   
1       Closed Won    43            43              0            0   
2  Data Evaluation    18            18              0           13   

   missing_eval  missing_reporting_owner  missing_partnerships_owner  \
0            17                        0                          14   
1            21                        0                           3   
2             0                        0                           4   

   missing_strategy_owner  
0                      15  
1                       0  
2                       0
````

**Saída 3 · In [2]**


````text
COVERAGE_JSON [{"stage":"Closed Lost","rows":192,"missing_loss":0,"missing_start":0,"missing_end":164,"missing_eval":17,"missing_reporting_owner":0,"missing_partnerships_owner":14,"missing_strategy_owner":15},{"stage":"Closed Won","rows":43,"missing_loss":43,"missing_start":0,"missing_end":0,"missing_eval":21,"missing_reporting_owner":0,"missing_partnerships_owner":3,"missing_strategy_owner":0},{"stage":"Data Evaluation","rows":18,"missing_loss":18,"missing_start":0,"missing_end":13,"missing_eval":0,"missing_reporting_owner":0,"missing_partnerships_owner":4,"missing_strategy_owner":0}]
````

**Saída 4 · In [2]**


````text
                                    rule  applicable_rows  violating_rows  \
0                      Loss Reason: Lost              192               0   
1  Loss Reason: non-Lost should be blank               61               0   
2                    Contract dates: Won               43               0   
3     Evaluation end: Evaluation (alert)               18               0   
4                Consolidated Owner: all              253               0   

   affected_ids  
0             0  
1             0  
2             0  
3             0  
4             0
````

**Saída 5 · In [2]**


````text
APPLICABILITY_JSON [{"rule":"Loss Reason: Lost","applicable_rows":192,"violating_rows":0,"affected_ids":0},{"rule":"Loss Reason: non-Lost should be blank","applicable_rows":61,"violating_rows":0,"affected_ids":0},{"rule":"Contract dates: Won","applicable_rows":43,"violating_rows":0,"affected_ids":0},{"rule":"Evaluation end: Evaluation (alert)","applicable_rows":18,"violating_rows":0,"affected_ids":0},{"rule":"Consolidated Owner: all","applicable_rows":253,"violating_rows":0,"affected_ids":0}]
````

**Saída 6 · In [2]**

**A — completude condicional:** Loss Reason: Lost: 0/192 linhas; Loss Reason: non-Lost should be blank: 0/61 linhas; Contract dates: Won: 0/43 linhas; Evaluation end: Evaluation (alert): 0/18 linhas; Consolidated Owner: all: 0/253 linhas. Preenchimento não certifica validade do valor; datas inválidas já identificadas em 03.4.

## B. Responsáveis e cobertura de atribuição
O dicionário diferencia funções. Consolidated Owner é o owner de reporting, não necessariamente o substituto correto dos demais. Investigar lacunas conjuntamente por linha e ID, e se os dados da mesma oportunidade permitem recuperar um responsável único. A presença de outro valor no mesmo ID é evidência para revisão, não autorização de preenchimento; pode depender da integração/categoria.

#### In [3] · Python


````python
owner_cols=["Consolidated Owner","Partnerships Owner","Data Strategy Owner"]
missing_roles=pd.DataFrame({c:blank[c] for c in owner_cols})
patterns=missing_roles.apply(lambda row:", ".join(row.index[row]) or "Nenhum",axis=1).value_counts().rename_axis("missing_roles").reset_index(name="rows")
display(patterns)
print("OWNER_PATTERN_JSON",patterns.to_json(orient="records"))
owner_rows=[]
for c in owner_cols:
    groups=opp.groupby("Opportunity ID")[c]
    missing_count=groups.agg(lambda s:s.str.strip().eq("").sum())
    nonblank_count=groups.agg(lambda s:s[s.str.strip().ne("")].nunique())
    n_missing=missing_count.gt(0)
    owner_rows.append({"role":c,"missing_rows":int(blank[c].sum()),"ids_with_missing":int(n_missing.sum()),"ids_all_missing":int((n_missing&nonblank_count.eq(0)).sum()),"ids_missing_with_one_observed_value":int((n_missing&nonblank_count.eq(1)).sum()),"ids_missing_with_multiple_values":int((n_missing&nonblank_count.gt(1)).sum()),"ids_with_conflicting_nonblank_values":int(nonblank_count.gt(1).sum())})
owner_summary=pd.DataFrame(owner_rows)
display(owner_summary)
print("OWNER_SUMMARY_JSON",owner_summary.to_json(orient="records"))
detail=opp.loc[missing_roles.any(axis=1),["source_row","Opportunity ID","Opportunity Stage","Team Name"]+owner_cols]
display(detail)
print("OWNER_UNION",int(missing_roles.any(axis=1).sum()),"IDS",opp.loc[missing_roles.any(axis=1),"Opportunity ID"].nunique())
note("**B — owners:** "+ "; ".join(f"{r.role}: {r.missing_rows} linhas ausentes, {r.ids_all_missing} IDs sem nenhum valor disponível, {r.ids_missing_with_one_observed_value} IDs com um valor disponível em outra linha" for r in owner_summary.itertuples())+". Não substituir automaticamente funções distintas. Atribuição por Consolidated Owner pode ter cobertura diferente de atribuição por função.")
````

**Saída 1 · In [3]**


````text
         missing_roles  rows
0               Nenhum   217
1   Partnerships Owner    21
2  Data Strategy Owner    15
````

**Saída 2 · In [3]**


````text
OWNER_PATTERN_JSON [{"missing_roles":"Nenhum","rows":217},{"missing_roles":"Partnerships Owner","rows":21},{"missing_roles":"Data Strategy Owner","rows":15}]
````

**Saída 3 · In [3]**


````text
                  role  missing_rows  ids_with_missing  ids_all_missing  \
0   Consolidated Owner             0                 0                0   
1   Partnerships Owner            21                17               17   
2  Data Strategy Owner            15                 4                4   

   ids_missing_with_one_observed_value  ids_missing_with_multiple_values  \
0                                    0                                 0   
1                                    0                                 0   
2                                    0                                 0   

   ids_with_conflicting_nonblank_values  
0                                     0  
1                                     0  
2                                     0
````

**Saída 4 · In [3]**


````text
OWNER_SUMMARY_JSON [{"role":"Consolidated Owner","missing_rows":0,"ids_with_missing":0,"ids_all_missing":0,"ids_missing_with_one_observed_value":0,"ids_missing_with_multiple_values":0,"ids_with_conflicting_nonblank_values":0},{"role":"Partnerships Owner","missing_rows":21,"ids_with_missing":17,"ids_all_missing":17,"ids_missing_with_one_observed_value":0,"ids_missing_with_multiple_values":0,"ids_with_conflicting_nonblank_values":0},{"role":"Data Strategy Owner","missing_rows":15,"ids_with_missing":4,"ids_all_missing":4,"ids_missing_with_one_observed_value":0,"ids_missing_with_multiple_values":0,"ids_with_conflicting_nonblank_values":0}]
````

**Saída 5 · In [3]**


````text
     source_row      Opportunity ID Opportunity Stage      Team Name  \
24           26  006EY0000037lUiYAZ       Closed Lost  Market Makers   
111         113  006EY000002Zh2OYAS       Closed Lost  Market Makers   
120         122  006EY000002sO8ZYAU        Closed Won    Gold Golems   
121         123  006EY000002Yy5bYAC   Data Evaluation    Gold Golems   
122         124  006EY000002eZt2YAG       Closed Lost    Gold Golems   
131         133  006EY000002g2EbYAI       Closed Lost    Gold Golems   
141         143  006EY000002ecLVYQW   Data Evaluation        Up Only   
142         144  006EY000003DhdoYAC   Data Evaluation    Gold Golems   
143         145  006EY000002bnFZYAY       Closed Lost    Gold Golems   
144         146  006EY000002bnFZYAY       Closed Lost    Gold Golems   
145         147  006EY000002bnFZYAY       Closed Lost    Gold Golems   
146         148  006EY000002bnFZYAY       Closed Lost    Gold Golems   
147         149  006EY000002bnFZYAY       Closed Lost    Gold Golems   
148         150  006EY000002do9DYAI       Closed Lost    Gold Golems   
171         173  006EY000002gaQQYAY   Data Evaluation    Gold Golems   
212         214  006EY000002eUMOYA2        Closed Won  Market Makers   
213         215  006EY000002g3TfYAI       Closed Lost  Market Makers   
215         217  006EY000002ZeV2YAK        Closed Won    Gold Golems   
216         218  006EY000002qcKoYAI       Closed Lost    Gold Golems   
217         219  006EY000002qcKoYAI       Closed Lost    Gold Golems   
218         220  006EY000002qcKoYAI       Closed Lost    Gold Golems   
219         221  006EY000002qcKoYAI       Closed Lost    Gold Golems   
220         222  006EY000002edFCYAY       Closed Lost    Gold Golems   
221         223  006EY000002edFCYAY       Closed Lost    Gold Golems   
222         224  006EY000002qu5LYAQ       Closed Lost    Gold Golems   
223         225  006EY000002edFCYAY       Closed Lost    Gold Golems   
224         226  006EY000002qcKoYAI       Closed Lost    Gold Golems   
225         227  006EY000002edFCYAY       Closed Lost    Gold Golems   
226         228  006EY000002qcKoYAI       Closed Lost    Gold Golems   
227         229  006EY000002qcKoYAI       Closed Lost    Gold Golems   
228         230  006EY000002edFCYAY       Closed Lost    Gold Golems   
229         231  006EY000002qcKoYAI       Closed Lost    Gold Golems   
230         232  006EY000002y6HvYAI       Closed Lost    Gold Golems   
250         252  006EY000002oN8HYAU       Closed Lost  Market Makers   
251         253  006EY000002eTdLYAU       Closed Lost  Market Makers   
252         254  006EY000002eqLkYA9       Closed Lost  Market Makers   

    Consolidated Owner Partnerships Owner Data Strategy Owner  
24         Avery Allen                            Avery Allen  
111        Avery Allen                            Avery Allen  
120   Alexander Walker                       Alexander Walker  
121       Amelia White                           Amelia White  
122       Ethan Harris                           Ethan Harris  
131      Abigail Adams                          Abigail Adams  
141     Mason Thompson                         Mason Thompson  
142       Ethan Harris                           Ethan Harris  
143     Matthew Turner                         Matthew Turner  
144     Matthew Turner                         Matthew Turner  
145     Matthew Turner                         Matthew Turner  
146     Matthew Turner                         Matthew Turner  
147     Matthew Turner                         Matthew Turner  
148     Matthew Turner                         Matthew Turner  
171     Mason Thompson                         Mason Thompson  
212         Zoe Rivera                             Zoe Rivera  
213         Zoe Rivera                             Zoe Rivera  
215       Amelia White                           Amelia White  
216      Sophia Wilson      Sophia Wilson                      
217      Sophia Wilson      Sophia Wilson                      
218      Sophia Wilson      Sophia Wilson                      
219      Sophia Wilson      Sophia Wilson                      
220      Sophia Wilson      Sophia Wilson                      
221      Sophia Wilson      Sophia Wilson                      
222      Sophia Wilson      Sophia Wilson                      
223      Sophia Wilson      Sophia Wilson                      
224      Sophia Wilson      Sophia Wilson                      
225      Sophia Wilson      Sophia Wilson                      
226      Sophia Wilson      Sophia Wilson                      
227      Sophia Wilson      Sophia Wilson                      
228      Sophia Wilson      Sophia Wilson                      
229      Sophia Wilson      Sophia Wilson                      
230      Sophia Wilson      Sophia Wilson                      
250     Mason Thompson                         Mason Thompson  
251     Mason Thompson                         Mason Thompson  
252     Mason Thompson                         Mason Thompson
````

**Saída 6 · In [3]**


````text
OWNER_UNION 36 IDS 21
````

**Saída 7 · In [3]**

**B — owners:** Consolidated Owner: 0 linhas ausentes, 0 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha; Partnerships Owner: 21 linhas ausentes, 17 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha; Data Strategy Owner: 15 linhas ausentes, 4 IDs sem nenhum valor disponível, 0 IDs com um valor disponível em outra linha. Não substituir automaticamente funções distintas. Atribuição por Consolidated Owner pode ter cobertura diferente de atribuição por função.

## C. Domínios definidos explicitamente e atributos de segmentação
Validar valores apenas contra domínios fechados do enunciado: Opportunity Stage, Partner Status e Opportunity Type. O rótulo de Expansion é uma hipótese de equivalência lexical para a descrição "Expansion of an existing partnership"; exibir valores reais e não transformar. Para demais categorias, nomes de time e canal, listar domínios observados; ausência de lista mestre impede validar acurácia externa. Verificar quantidade de valores anuais não numéricos, ausentes ou negativos; zero é alerta de negócio.

#### In [4] · Python


````python
domain_map={"Opportunity Stage":{"Closed Won","Closed Lost","Data Evaluation"},"Partner Status":{"Signed Partner","Prospect"},"Opportunity Type":{"New Partnership","Expansion","Expansion of an existing partnership"}}
dom=[]
for field,allowed in domain_map.items():
    invalid=~opp[field].isin(allowed)
    flags["unexpected_"+field.lower().replace(" ","_")]=invalid
    counts=opp[field].value_counts(dropna=False).to_dict()
    dom.append({"field":field,"observed":json.dumps(counts,ensure_ascii=False),"unexpected_rows":int(invalid.sum()),"unexpected_values":json.dumps(sorted(set(opp.loc[invalid,field])),ensure_ascii=False)})
dom=pd.DataFrame(dom)
display(dom)
print("DOMAIN_JSON",dom.to_json(orient="records"))
required=["Opportunity ID","Account","Opportunity Stage","Data Category","Integration Model","Team Name","Source Channel","Est. Annual Deal Value"]
required_summary=pd.DataFrame([{"field":c,"missing_rows":int(blank[c].sum()),"distinct_nonblank":int(opp.loc[~blank[c],c].nunique())} for c in required])
display(required_summary)
print("REQUIRED_JSON",required_summary.to_json(orient="records"))
val=pd.to_numeric(opp["Est. Annual Deal Value"],errors="coerce")
flags["annual_value_invalid"]=val.isna()|~val.map(lambda x: abs(x)<float("inf"))|val.lt(0)
flags["annual_value_zero"]=val.eq(0)
print("VALUE_DOMAIN",int(flags.annual_value_invalid.sum()),"ZERO",int(flags.annual_value_zero.sum()))
note("**C — domínio:** "+ "; ".join(f"{r.field}: {r.unexpected_rows} linhas fora dos valores candidatos" for r in dom.itertuples())+f". {int(flags.annual_value_invalid.sum())} valores anuais ausentes/não numéricos/não finitos/negativos; {int(flags.annual_value_zero.sum())} zeros. Os domínios observados não substituem cadastro mestre.")
````

**Saída 1 · In [4]**


````text
               field  \
0  Opportunity Stage   
1     Partner Status   
2   Opportunity Type   

                                                        observed  \
0  {"Closed Lost": 192, "Closed Won": 43, "Data Evaluation": 18}   
1                        {"Prospect": 183, "Signed Partner": 70}   
2                     {"New Partnership": 133, "Expansion": 120}   

   unexpected_rows unexpected_values  
0                0                []  
1                0                []  
2                0                []
````

**Saída 2 · In [4]**


````text
DOMAIN_JSON [{"field":"Opportunity Stage","observed":"{\"Closed Lost\": 192, \"Closed Won\": 43, \"Data Evaluation\": 18}","unexpected_rows":0,"unexpected_values":"[]"},{"field":"Partner Status","observed":"{\"Prospect\": 183, \"Signed Partner\": 70}","unexpected_rows":0,"unexpected_values":"[]"},{"field":"Opportunity Type","observed":"{\"New Partnership\": 133, \"Expansion\": 120}","unexpected_rows":0,"unexpected_values":"[]"}]
````

**Saída 3 · In [4]**


````text
                    field  missing_rows  distinct_nonblank
0          Opportunity ID             0                160
1                 Account             0                 83
2       Opportunity Stage             0                  3
3           Data Category             0                 19
4       Integration Model             0                  3
5               Team Name             0                  5
6          Source Channel             0                  7
7  Est. Annual Deal Value             0                 72
````

**Saída 4 · In [4]**


````text
REQUIRED_JSON [{"field":"Opportunity ID","missing_rows":0,"distinct_nonblank":160},{"field":"Account","missing_rows":0,"distinct_nonblank":83},{"field":"Opportunity Stage","missing_rows":0,"distinct_nonblank":3},{"field":"Data Category","missing_rows":0,"distinct_nonblank":19},{"field":"Integration Model","missing_rows":0,"distinct_nonblank":3},{"field":"Team Name","missing_rows":0,"distinct_nonblank":5},{"field":"Source Channel","missing_rows":0,"distinct_nonblank":7},{"field":"Est. Annual Deal Value","missing_rows":0,"distinct_nonblank":72}]
VALUE_DOMAIN 0 ZERO 0
````

**Saída 5 · In [4]**

**C — domínio:** Opportunity Stage: 0 linhas fora dos valores candidatos; Partner Status: 0 linhas fora dos valores candidatos; Opportunity Type: 0 linhas fora dos valores candidatos. 0 valores anuais ausentes/não numéricos/não finitos/negativos; 0 zeros. Os domínios observados não substituem cadastro mestre.

## D. Identidade residual: formatos de Opportunity ID e candidatos a erro de digitação
O enunciado exige ID único, mas não determina um formato. A distribuição de comprimento e prefixo pode revelar anomalias. Investigar IDs cujo formato difere do predominante e se uma alteração simples de um caractere produz um ID já existente, comparando conta, valor, atributos e categorias. Não corrigir com base só em similaridade; uma coincidência de atributos é evidência, não confirmação de chave externa.

#### In [5] · Python


````python
ids=opp["Opportunity ID"].drop_duplicates()
id_profile=ids.to_frame("id").assign(length=ids.str.len(),prefix=ids.str[:3])
id_lengths=id_profile.groupby(["length","prefix"]).size().rename("ids").reset_index()
display(id_lengths)
print("ID_FORMAT_JSON",id_lengths.to_json(orient="records"))
modal_length=int(ids.str.len().mode().iloc[0])
odd=ids[ids.str.len().ne(modal_length)]
id_set=set(ids)
pairs=[]
for raw_id in odd:
    for pos in range(len(raw_id)):
        candidate=raw_id[:pos]+raw_id[pos+1:]
        if candidate in id_set:
            left=opp[opp["Opportunity ID"].eq(raw_id)]
            right=opp[opp["Opportunity ID"].eq(candidate)]
            compare=[c for c in opp.columns if c not in ["source_row","Opportunity ID","Data Category"]]
            same_fields=[c for c in compare if set(left[c])==set(right[c])]
            distinct=[c for c in compare if set(left[c])!=set(right[c])]
            cats1=set(left["Data Category"]); cats2=set(right["Data Category"])
            pairs.append({"anomalous_id":raw_id,"candidate_id":candidate,"removed_position":pos,"anomalous_rows":len(left),"candidate_rows":len(right),"same_account":set(left.Account)==set(right.Account),"same_value":set(left["Est. Annual Deal Value"])==set(right["Est. Annual Deal Value"]),"same_stage":set(left["Opportunity Stage"])==set(right["Opportunity Stage"]),"same_fields":len(same_fields),"compared_fields":len(compare),"different_fields":"; ".join(distinct),"anomalous_categories":"; ".join(sorted(cats1)),"candidate_categories":"; ".join(sorted(cats2)),"overlap_categories":len(cats1&cats2)})
pairs=pd.DataFrame(pairs)
display(pairs)
print("ID_CANDIDATES_JSON",pairs.to_json(orient="records"))
flags["id_format_length_alert"]=opp["Opportunity ID"].str.len().ne(modal_length)
if len(pairs):
    candidates=set(pairs["anomalous_id"])|set(pairs["candidate_id"])
    display(opp.loc[opp["Opportunity ID"].isin(candidates)])
note(f"**D — identidade residual:** comprimento modal {modal_length}; {len(odd)} IDs com comprimento distinto; {len(pairs)} pares candidatos por remoção de um caractere. Conferir atributos e categorias. A chave anômala não será alterada nesta investigação; o enunciado não impõe padrão externo de ID.")
````

**Saída 1 · In [5]**


````text
   length prefix  ids
0      18    006  159
1      19    900    1
````

**Saída 2 · In [5]**


````text
ID_FORMAT_JSON [{"length":18,"prefix":"006","ids":159},{"length":19,"prefix":"900","ids":1}]
````

**Saída 3 · In [5]**


````text
          anomalous_id        candidate_id  removed_position  anomalous_rows  \
0  9006EY000002qcKoYAI  006EY000002qcKoYAI                 0               1   

   candidate_rows  same_account  same_value  same_stage  same_fields  \
0               8         False       False        True            7   

   compared_fields  \
0               15   

                                                                                                                       different_fields  \
0  Account; Est. Annual Deal Value; Data Strategy Owner; Term Start; Evaluation End Date; Opportunity Type; Loss Reason; Source Channel   

  anomalous_categories  \
0  Travel Booking Data   

                                                                                                                                    candidate_categories  \
0  China E-commerce Data; China Retail Logistics Data; E-commerce Transaction Data; Food Delivery Order Data; Livestream Commerce Data; Marketplace S...   

   overlap_categories  
0                   0
````

**Saída 4 · In [5]**


````text
ID_CANDIDATES_JSON [{"anomalous_id":"9006EY000002qcKoYAI","candidate_id":"006EY000002qcKoYAI","removed_position":0,"anomalous_rows":1,"candidate_rows":8,"same_account":false,"same_value":false,"same_stage":true,"same_fields":7,"compared_fields":15,"different_fields":"Account; Est. Annual Deal Value; Data Strategy Owner; Term Start; Evaluation End Date; Opportunity Type; Loss Reason; Source Channel","anomalous_categories":"Travel Booking Data","candidate_categories":"China E-commerce Data; China Retail Logistics Data; E-commerce Transaction Data; Food Delivery Order Data; Livestream Commerce Data; Marketplace Seller Data; Payments Processing Data; Southeast Asia E-commerce Data","overlap_categories":0}]
````

**Saída 5 · In [5]**


````text
     source_row              Account Est. Annual Deal Value  \
83           85    OrderLoop Systems                 195000   
216         218  ArtisanCart Systems                 100000   
217         219  ArtisanCart Systems                 100000   
218         220  ArtisanCart Systems                 100000   
219         221  ArtisanCart Systems                 100000   
224         226  ArtisanCart Systems                 100000   
226         228  ArtisanCart Systems                 100000   
227         229  ArtisanCart Systems                 100000   
229         231  ArtisanCart Systems                 100000   

    Consolidated Owner Partnerships Owner Data Strategy Owner  \
83       Sophia Wilson      Sophia Wilson        Ethan Harris   
216      Sophia Wilson      Sophia Wilson                       
217      Sophia Wilson      Sophia Wilson                       
218      Sophia Wilson      Sophia Wilson                       
219      Sophia Wilson      Sophia Wilson                       
224      Sophia Wilson      Sophia Wilson                       
226      Sophia Wilson      Sophia Wilson                       
227      Sophia Wilson      Sophia Wilson                       
229      Sophia Wilson      Sophia Wilson                       

          Opportunity ID Opportunity Stage                   Data Category  \
83   9006EY000002qcKoYAI       Closed Lost             Travel Booking Data   
216   006EY000002qcKoYAI       Closed Lost         Marketplace Seller Data   
217   006EY000002qcKoYAI       Closed Lost        Livestream Commerce Data   
218   006EY000002qcKoYAI       Closed Lost     China Retail Logistics Data   
219   006EY000002qcKoYAI       Closed Lost  Southeast Asia E-commerce Data   
224   006EY000002qcKoYAI       Closed Lost        Food Delivery Order Data   
226   006EY000002qcKoYAI       Closed Lost     E-commerce Transaction Data   
227   006EY000002qcKoYAI       Closed Lost           China E-commerce Data   
229   006EY000002qcKoYAI       Closed Lost        Payments Processing Data   

              Term Start Term End    Team Name Partner Status  \
83   2027-01-29 00:00:00           Gold Golems       Prospect   
216  2026-07-01 00:00:00           Gold Golems       Prospect   
217  2026-07-01 00:00:00           Gold Golems       Prospect   
218  2026-07-01 00:00:00           Gold Golems       Prospect   
219  2026-07-01 00:00:00           Gold Golems       Prospect   
224  2026-01-15 00:00:00           Gold Golems       Prospect   
226  2026-01-15 00:00:00           Gold Golems       Prospect   
227  2026-07-01 00:00:00           Gold Golems       Prospect   
229  2026-01-15 00:00:00           Gold Golems       Prospect   

        Integration Model  Evaluation End Date Opportunity Type  \
83   Aggregated Flat File  2026-01-14 00:00:00  New Partnership   
216  Aggregated Flat File  2026-07-01 00:00:00        Expansion   
217  Aggregated Flat File  2026-07-01 00:00:00        Expansion   
218  Aggregated Flat File  2026-07-01 00:00:00        Expansion   
219  Aggregated Flat File  2026-07-01 00:00:00        Expansion   
224  Aggregated Flat File  2026-01-14 00:00:00        Expansion   
226  Aggregated Flat File  2026-01-14 00:00:00        Expansion   
227  Aggregated Flat File  2026-07-01 00:00:00        Expansion   
229  Aggregated Flat File  2026-01-14 00:00:00        Expansion   

                                  Loss Reason Source Channel  
83   Product - Doesn't answer key question(s)        Advisor  
216                         Error / Duplicate  Cold Outbound  
217                         Error / Duplicate  Cold Outbound  
218                         Error / Duplicate  Cold Outbound  
219                         Error / Duplicate  Cold Outbound  
224         Price/Budget - Budget constraints  Cold Outbound  
226         Price/Budget - Budget constraints  Cold Outbound  
227                         Error / Duplicate  Cold Outbound  
229         Price/Budget - Budget constraints  Cold Outbound
````

**Saída 6 · In [5]**

**D — identidade residual:** comprimento modal 18; 1 IDs com comprimento distinto; 1 pares candidatos por remoção de um caractere. Conferir atributos e categorias. A chave anômala não será alterada nesta investigação; o enunciado não impõe padrão externo de ID.

## E. Disposição e registro
As flags de ausência de owners, domínios, formato e completude são independentes. A contagem por linha e por ID não deve ser somada. Preparar registros de evidência para o Quality Gate. Caso surja identidade anômala, impacto em contagens deve ser revisado antes da aprovação do gate. Nenhum tratamento persistente.

#### In [6] · Python


````python
audit=pd.concat([opp[["source_row","Opportunity ID"]],flags],axis=1)
assert len(audit)==len(opp) and audit.source_row.is_unique
audit.to_csv(OUT/"DQ_CONDITIONAL_FLAGS.csv",index=False)
pairs.to_csv(OUT/"DQ_ID_CANDIDATES.csv",index=False)
note("**Disposição candidata:** aplicar obrigatoriedade por estágio/uso, preservar owners por função, nunca imputar owner de outra função. Manter valores monetários no grão de oportunidade sob premissa validada. Investigar identidade anômala no gate; validar todos os tratamentos, riscos residuais e elegibilidade por KPI antes de Silver.")
con.close()
assert all(hashlib.sha256((BRONZE/name).read_bytes()).hexdigest()==h for name,h in hashes.items())
assert hashlib.sha256(source.read_bytes()).hexdigest()==source_hash
note("Fonte e Bronze preservadas. Nenhuma correção aplicada. Próxima etapa: Quality Gate.")
(OUT/"DQ_CONDITIONAL_FINDINGS.md").write_text("\n\n".join(findings)+"\n",encoding="utf-8")
print("CONDITIONAL QUALITY TESTS COMPLETE")
````

**Saída 1 · In [6]**

**Disposição candidata:** aplicar obrigatoriedade por estágio/uso, preservar owners por função, nunca imputar owner de outra função. Manter valores monetários no grão de oportunidade sob premissa validada. Investigar identidade anômala no gate; validar todos os tratamentos, riscos residuais e elegibilidade por KPI antes de Silver.

**Saída 2 · In [6]**

Fonte e Bronze preservadas. Nenhuma correção aplicada. Próxima etapa: Quality Gate.

**Saída 3 · In [6]**


````text
CONDITIONAL QUALITY TESTS COMPLETE
````

