FHIR API Data Ingestion & Medallion Lakehouse Architecture (Microsoft Fabric)
1. Project Overview
This project implements an end-to-end, metadata-driven Medallion Lakehouse Architecture (Raw → Bronze → Silver → Gold) in Microsoft Fabric to incrementally ingest, version, transform, and model healthcare data from the public HAPI FHIR R4 API ([https://hapi.fhir.org/baseR4](https://hapi.fhir.org/baseR4)).

Core FHIR Resources Modeled
Patient: Demographics (patient_id, given_name, family_name, gender, birth_date)

Encounter: Clinical visits (encounter_id, patient_id, status, class_code, period_start, period_end)

Observation: Clinical measurements and vitals (observation_id, patient_id, encounter_id, status, code_text, value_quantity, value_unit, effective_datetime)

Condition: Patient diagnoses (condition_id, patient_id, encounter_id, clinical_status, code_text, recorded_date)

2. Medallion Architecture Layers
1. Raw Layer (Files/raw/fhir/<Resource>/ingestion_date=YYYY-MM-DD/page_N.json)
Fetches incremental records across a configurable 3-day window (_lastUpdated filter) while automatically following FHIR link[relation="next"] pagination tokens.

Stores unmodified API JSON responses in OneLake bucketed by resource type and ingestion date.

2. Bronze Layer (bronze_<resource>_raw Delta Tables)
Parses raw JSON entries into structured Delta tables (bronze_patient_raw, bronze_encounter_raw, bronze_observation_raw, bronze_condition_raw).

Appends ingestion lineage and audit metadata columns to every record:

extraction_timestamp: Exact UTC timestamp when the API endpoint was called.

saved_timestamp: Exact UTC timestamp when the raw payload was persisted to storage.

api_url_or_params: Full request URL and query parameters executed.

ingestion_date: Partition/bucket date (YYYY-MM-DD).

3. Silver Layer (silver_<resource>_scd2 Delta Tables)
Uses Apache Spark (02_transform_silver_scd2.ipynb) to flatten nested FHIR JSON fields, standardize references (e.g., stripping Patient/ and Encounter/ prefixes), and deduplicate records per business key (patient_id, encounter_id, observation_id, condition_id).

Implements Slowly Changing Dimension Type 2 (SCD Type 2) historical versioning using a SHA-256 row_hash over tracked business attributes:

row_hash: Hash of tracked columns to detect attribute changes between daily loads.

effective_start_date: Timestamp when the record version became active.

effective_end_date: Timestamp when the version expired (9999-12-31 23:59:59 for active records).

is_current: Boolean flag (true for current active version, false for historical versions).

4. Gold Layer (vw_gold_* SQL Views)
Built in the Fabric SQL Analytics Endpoint (sql/gold_views.sql) over active (is_current = 1) Silver records for BI and reporting:

vw_gold_patient_dim

vw_gold_encounter_fact

vw_gold_observation_fact

vw_gold_condition_fact

3. Data Orchestration & Logging (pl_fhir_medallion_orchestration)
The Fabric Data Pipeline executes 8 parameterized Notebook activities sequentially using On success dependencies to preserve referential integrity across entities:

Bronze_Patient ➔ Silver_Patient ➔ Bronze_Encounter ➔ Silver_Encounter ➔ Bronze_Observation ➔ Silver_Observation ➔ Bronze_Condition ➔ Silver_Condition

Zero Hardcoding: All API URLs, resource lists, date ranges, page sizes, and paths are externalized in config/pipeline_config.json and passed dynamically via resource_name parameters.

Audit Logging (etl_pipeline_audit): Every Bronze and Silver run logs run_id, layer, resource_name, ingestion_date, records_processed, api_called_at, saved_at, and status into a central Delta audit table.

4. Data Model & Table Relationships
vw_gold_encounter_fact.patient_id ➔ vw_gold_patient_dim.patient_id (Many-to-One)

vw_gold_observation_fact.patient_id ➔ vw_gold_patient_dim.patient_id (Many-to-One)

vw_gold_observation_fact.encounter_id ➔ vw_gold_encounter_fact.encounter_id (Many-to-One)

vw_gold_condition_fact.patient_id ➔ vw_gold_patient_dim.patient_id (Many-to-One)

vw_gold_condition_fact.encounter_id ➔ vw_gold_encounter_fact.encounter_id (Many-to-One)

5. Repository Structure
config/pipeline_config.json — Externalized API & date-window configuration

notebooks/01_ingest_fhir_raw_bronze.ipynb — Paginated FHIR extraction, Raw JSON archival & Bronze Delta load

notebooks/02_transform_silver_scd2.ipynb — Spark JSON flattening, deduplication & SCD Type 2 merge

pipeline/pl_fhir_medallion_orchestration.json — Exported Microsoft Fabric Data Pipeline definition

sql/gold_views.sql — Gold layer SQL Analytics Endpoint views

docs/ — Pipeline execution, Lakehouse & SQL verification screenshots

README.md — Project documentation

6. How to Run
Create a Lakehouse named lh_fhir_analytics in Microsoft Fabric and upload config/pipeline_config.json to Files/config/pipeline_config.json.

Import notebooks/01_ingest_fhir_raw_bronze.ipynb and notebooks/02_transform_silver_scd2.ipynb, attaching lh_fhir_analytics as the default Lakehouse.

Import or configure pl_fhir_medallion_orchestration with the 8 sequential notebook activities (Patient → Encounter → Observation → Condition) and trigger Run.

Switch lh_fhir_analytics to the SQL analytics endpoint and execute sql/gold_views.sql to create the Gold reporting views.
