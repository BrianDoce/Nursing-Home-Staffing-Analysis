CREATE OR REPLACE TABLE stg_staffing AS
WITH src AS (
    SELECT *
    FROM read_csv('data/pbj_daily_nurse_staffing.csv', types={'PROVNUM': 'VARCHAR', 'COUNTY_FIPS': 
    'VARCHAR', 'WorkDate': 'VARCHAR'})
),
typed AS (
    SELECT
        PROVNUM AS ccn,
        PROVNAME AS provider_name,
        STATE AS state,
        COUNTY_NAME AS county_name,
        COUNTY_FIPS AS county_fips,
        CY_QTR AS cy_qtr,
        strptime(WorkDate, '%Y%m%d')::DATE AS work_date,
        MDScensus::INTEGER AS census,
        (Hrs_RNDON + Hrs_RNadmin + Hrs_RN)::DOUBLE AS rn_hours,
        (Hrs_LPNadmin + Hrs_LPN)::DOUBLE AS lpn_hours,
        (Hrs_CNA + Hrs_NAtrn + Hrs_MedAide)::DOUBLE AS aide_hours
    FROM src
)
SELECT 
    *,
    rn_hours + lpn_hours + aide_hours AS total_hours,
    dayofweek(work_date) IN (0, 6) AS is_weekend,
    census = 0 AS flag_zero_census,
    census > 0 and rn_hours + lpn_hours + aide_hours = 0 AS flag_zero_hours,
    census > 0 and (rn_hours + lpn_hours + aide_hours) / census > 12 AS flag_implausible_hours 
FROM typed;