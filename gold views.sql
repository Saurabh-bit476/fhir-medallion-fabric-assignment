-- 1. Gold Patient Dimension (Current Active Records Only)
CREATE OR ALTER VIEW vw_gold_patient_dim AS
SELECT
    patient_id,
    LTRIM(RTRIM(CONCAT(COALESCE(given_name, ''), ' ', COALESCE(family_name, '')))) AS full_name,
    gender,
    birth_date,
    fhir_last_updated,
    effective_start_date,
    extraction_timestamp
FROM silver_patient_scd2
WHERE is_current = 1;
GO

-- 2. Gold Encounter Fact (Joined with Current Patient Dimension)
CREATE OR ALTER VIEW vw_gold_encounter_fact AS
SELECT
    e.encounter_id,
    e.patient_id,
    p.full_name AS patient_name,
    p.gender AS patient_gender,
    e.status AS encounter_status,
    e.class_code AS encounter_class,
    e.period_start,
    e.period_end,
    e.effective_start_date
FROM silver_encounter_scd2 e
LEFT JOIN vw_gold_patient_dim p
    ON e.patient_id = p.patient_id
WHERE e.is_current = 1;
GO

-- 3. Gold Observation Fact
CREATE OR ALTER VIEW vw_gold_observation_fact AS
SELECT
    o.observation_id,
    o.patient_id,
    o.encounter_id,
    o.status AS observation_status,
    o.code_text AS observation_type,
    o.value_quantity,
    o.value_unit,
    o.effective_datetime,
    o.effective_start_date
FROM silver_observation_scd2 o
WHERE o.is_current = 1;
GO

-- 4. Gold Condition Fact
CREATE OR ALTER VIEW vw_gold_condition_fact AS
SELECT
    c.condition_id,
    c.patient_id,
    c.encounter_id,
    c.clinical_status,
    c.code_text AS condition_name,
    c.recorded_date,
    c.effective_start_date
FROM silver_condition_scd2 c
WHERE c.is_current = 1;
GO