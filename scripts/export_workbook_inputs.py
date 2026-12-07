"""Export verified formula-workbook inputs and independent references. GitHub Actions compute."""
from pathlib import Path
import hashlib,json
import duckdb,pandas as pd
ROOT=Path.cwd()
OUT=ROOT/"outputs"/"workbook_inputs"
OUT.mkdir(parents=True,exist_ok=True)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
con=duckdb.connect(":memory:")
con.execute("CREATE SCHEMA gold")
con.execute("CREATE SCHEMA mart")
for folder,name,prefix in [("gold","dimensions_manifest.csv","gold."),("gold","facts_manifest.csv","gold."),("silver","silver_manifest.csv",""),("marts","marts_manifest.csv","mart.")]:
    d=ROOT/"data"/folder
    for row in pd.read_csv(d/name).itertuples():
        path=d/(row.table+".parquet")
        assert sha(path)==row.parquet_sha256
        con.execute(f"CREATE VIEW {prefix}{row.table} AS SELECT * FROM read_parquet('"+str(path).replace("'","''")+"')")
        assert con.execute(f"SELECT COUNT(*) FROM {prefix}{row.table}").fetchone()[0]==row.rows
exports={
"opportunities":"""SELECT opportunity_id,account,status,annual_deal_value,partnerships_owner,data_strategy_owner,team_name,source_channel,term_start,term_end,opportunity_type,partner_status,consolidated_owner,categories_json,loss_reasons_observed_json,observed_stages_json,integration_models_json,source_rows_json,dq_stage_conflict,dq_id_format_alert,dq_owner_missing,term_start_raw_values_json,term_end_raw_values_json,evaluation_end_raw_values_json,source_sha256 FROM mart.opportunity_detail ORDER BY opportunity_id""",
"category_links":"""SELECT b.opportunity_id,d.category_name AS data_category,b.source_rows_json FROM gold.bridge_opportunity_category b JOIN gold.dim_category d USING(category_key) ORDER BY 2,1""",
"calls":"""SELECT f.call_id,a.account_name AS account,o.owner_label AS owner,d.calendar_date AS call_date,f.source_row,f.source_sha256 FROM gold.fact_call f JOIN gold.dim_account a USING(account_key) JOIN gold.dim_owner o ON f.call_owner_key=o.owner_key JOIN gold.dim_date d ON f.call_date_key=d.date_key ORDER BY f.call_id""",
"activity":"""SELECT d.channel_name AS source_channel,q.quarter_label AS quarter,f.outreach_volume,f.meetings_held,f.source_row,f.source_sha256 FROM gold.fact_channel_activity f JOIN gold.dim_channel d USING(channel_key) JOIN gold.dim_quarter q USING(quarter_key) ORDER BY 1,2""",
"category_accounts":"""SELECT DISTINCT d.category_name AS data_category,a.account_name AS account FROM gold.bridge_opportunity_category b JOIN gold.dim_category d USING(category_key) JOIN gold.fact_opportunity f USING(opportunity_id) JOIN gold.dim_account a USING(account_key) ORDER BY 1,2""",
"team_accounts":"""SELECT DISTINCT team_name,account FROM mart.opportunity_detail ORDER BY 1,2""",
"attributes":"""WITH src AS (
SELECT account,opportunity_id,'Partnerships Owner' AS attribute,partnerships_owner AS value FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Data Strategy Owner',data_strategy_owner FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Team Name',team_name FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Source Channel',source_channel FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Opportunity Type',opportunity_type FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Term Start',CAST(term_start AS VARCHAR) FROM mart.opportunity_detail
UNION ALL SELECT account,opportunity_id,'Term End',CAST(term_end AS VARCHAR) FROM mart.opportunity_detail
UNION ALL SELECT o.account,o.opportunity_id,'Data Category(s)',b.data_category FROM mart.opportunity_detail o JOIN opportunity_category b USING(opportunity_id)
UNION ALL SELECT o.account,o.opportunity_id,'Loss Reason',d.loss_reason FROM mart.opportunity_detail o JOIN opportunity_detail d USING(opportunity_id) WHERE o.status='Closed Lost' AND d.opportunity_stage='Closed Lost'
)
SELECT account,attribute,value,string_agg(DISTINCT opportunity_id,' | ' ORDER BY opportunity_id) AS source_ids FROM src WHERE value IS NOT NULL AND trim(value)<>'' GROUP BY 1,2,3 ORDER BY 1,2,3""",
"reference_accounts":"SELECT * FROM mart.account_tracker ORDER BY account",
"reference_channel":"SELECT * FROM mart.channel_performance ORDER BY is_total DESC,source_channel",
"reference_team":"SELECT * FROM mart.team_performance ORDER BY is_total DESC,team_name",
"reference_category":"SELECT * FROM mart.category_performance ORDER BY is_total DESC,data_category",
"exceptions":"SELECT source_row,unique_id_raw,account_raw,owner_raw,date_raw,exception_reason,source_sha256 FROM call_exceptions ORDER BY source_row",
}
# Keep exceptions column naming aligned with the published Silver schema.
for name,sql in exports.items():
    path=OUT/(name+".csv")
    con.execute(f"COPY ({sql}) TO ? (FORMAT CSV, HEADER)",[str(path)])
    print(name,con.execute(f"SELECT COUNT(*) FROM ({sql})").fetchone()[0],sha(path))
assert con.execute("SELECT COUNT(*) FROM mart.opportunity_detail").fetchone()[0]==160
assert con.execute("SELECT COUNT(*) FROM gold.fact_call").fetchone()[0]==499
assert con.execute("SELECT COUNT(*) FROM gold.fact_channel_activity").fetchone()[0]==35
assert con.execute("SELECT COUNT(*) FROM gold.bridge_opportunity_category").fetchone()[0]==246
manifest={p.name:sha(p) for p in OUT.glob("*.csv")}
(OUT/"manifest.json").write_text(json.dumps(manifest,indent=2))
con.close()
