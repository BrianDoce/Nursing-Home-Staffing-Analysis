CREATE OR REPLACE TABLE stg_provider AS
WITH src AS (
    SELECT *
    FROM read_csv('data/nh_provider_info.csv', all_varchar=True, normalize_names=True) 
)
SELECT
    cms_certification_number_ccn AS ccn,
    provider_name,
    state,
    countyparish AS county_name,
    upper(trim(urban)) = 'Y' AS is_urban,
    try_strptime(processing_date, ['%Y-%m-%d', '%m/%d/%Y'])::DATE AS snapshot_date,
    ownership_type,
    CASE
        WHEN ownership_type ILIKE 'For profit%' THEN 'For-profit'
        WHEN ownership_type ILIKE 'Non profit%' THEN 'Non-profit'
        WHEN ownership_type ILIKE 'Government%' THEN 'Government'
        ELSE 'Unknown'
    END AS ownership_category,
    nullif(trim(chain_name), '') AS chain_name,
    TRY_CAST(number_of_certified_beds AS INTEGER) AS certified_beds,
    TRY_CAST(average_number_of_residents_per_day AS DOUBLE) AS avg_residents_per_day,
    TRY_CAST(nursing_casemix_index AS DOUBLE) AS casemix_index,
    UPPER(trim(special_focus_status)) LIKE 'SFF%' AS is_special_focus,
    TRY_CAST(overall_rating AS INTEGER)           AS overall_rating,
    TRY_CAST(health_inspection_rating AS INTEGER) AS health_inspection_rating,
    TRY_CAST(qm_rating AS INTEGER)                AS qm_rating,
    TRY_CAST(staffing_rating AS INTEGER)          AS staffing_rating,
    TRY_CAST(rating_cycle_1_total_number_of_health_deficiencies AS INTEGER) AS latest_survey_deficiencies,
    TRY_CAST(total_weighted_health_survey_score AS DOUBLE) AS weighted_health_score,
    TRY_CAST(number_of_fines AS INTEGER) AS number_of_fines,
    TRY_CAST(total_amount_of_fines_in_dollars AS DOUBLE) AS fines_dollars,
    TRY_CAST(total_number_of_penalties AS INTEGER) AS total_penalties,
    TRY_CAST(reported_total_nurse_staffing_hours_per_resident_per_day AS DOUBLE) AS cms_total_hprd,
    TRY_CAST(reported_rn_staffing_hours_per_resident_per_day AS DOUBLE) AS cms_rn_hprd,
    TRY_CAST(reported_nurse_aide_staffing_hours_per_resident_per_day AS DOUBLE) AS cms_aide_hprd,
    TRY_CAST(total_nursing_staff_turnover AS DOUBLE) AS nurse_turnover_pct

FROM src;