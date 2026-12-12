-- Requires gold dimensions with PK and Silver views in search path.
CREATE TABLE gold.fact_opportunity (
 opportunity_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 team_key INTEGER NOT NULL REFERENCES gold.dim_team(team_key),
 status_key INTEGER NOT NULL REFERENCES gold.dim_status(status_key),
 reporting_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 partnerships_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 strategy_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 contract_start_date_key INTEGER REFERENCES gold.dim_date(date_key),
 contract_end_date_key INTEGER REFERENCES gold.dim_date(date_key),
 annual_deal_value DECIMAL(38,6) NOT NULL CHECK (annual_deal_value>0),
 opportunity_count INTEGER NOT NULL CHECK (opportunity_count=1),
 contract_duration_days BIGINT CHECK (contract_duration_days>=0),
 opportunity_type VARCHAR, partner_status VARCHAR, loss_reason VARCHAR,
 observed_stages_json VARCHAR NOT NULL, categories_json VARCHAR NOT NULL,
 integration_models_json VARCHAR NOT NULL, loss_reasons_observed_json VARCHAR NOT NULL,
 term_start_raw_values_json VARCHAR NOT NULL, term_end_raw_values_json VARCHAR NOT NULL,
 evaluation_end_raw_values_json VARCHAR NOT NULL,
 detail_rows BIGINT NOT NULL, source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 dq_stage_conflict BOOLEAN NOT NULL, dq_id_format_alert BOOLEAN NOT NULL, dq_owner_missing BOOLEAN NOT NULL
);

CREATE TABLE gold.fact_call (
 call_id VARCHAR PRIMARY KEY,
 account_key INTEGER NOT NULL REFERENCES gold.dim_account(account_key),
 call_owner_key INTEGER NOT NULL REFERENCES gold.dim_owner(owner_key),
 call_date_key INTEGER NOT NULL REFERENCES gold.dim_date(date_key),
 call_count INTEGER NOT NULL CHECK (call_count=1),
 in_last_6_months BOOLEAN NOT NULL, in_last_12_months BOOLEAN NOT NULL,
 window_cutoff DATE NOT NULL, source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL
);

CREATE TABLE gold.fact_channel_activity (
 channel_key INTEGER NOT NULL REFERENCES gold.dim_channel(channel_key),
 quarter_key INTEGER NOT NULL REFERENCES gold.dim_quarter(quarter_key),
 outreach_volume BIGINT NOT NULL CHECK (outreach_volume>=0),
 meetings_held BIGINT NOT NULL CHECK (meetings_held>=0),
 outreach_denominator_positive BOOLEAN NOT NULL,
 dq_outreach_iqr_candidate BOOLEAN NOT NULL,
 source_row BIGINT NOT NULL UNIQUE, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(channel_key,quarter_key)
);

CREATE TABLE gold.bridge_opportunity_category (
 opportunity_id VARCHAR NOT NULL REFERENCES gold.fact_opportunity(opportunity_id),
 category_key INTEGER NOT NULL REFERENCES gold.dim_category(category_key),
 detail_rows BIGINT NOT NULL CHECK (detail_rows>0),
 source_rows_json VARCHAR NOT NULL, source_sha256 VARCHAR NOT NULL,
 PRIMARY KEY(opportunity_id,category_key)
);
