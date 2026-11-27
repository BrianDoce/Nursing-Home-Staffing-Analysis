-- Grain: one row per facility per quarter (same as mart_facility_quarter).
-- Adds ratings, inspections, penalties, ownership and rurality. This is the main dashboard table.
CREATE OR REPLACE TABLE mart_facility_profile AS
WITH base AS (
    SELECT
        f.*,
        p.ccn IS NOT NULL                                     AS has_provider_record,
        -- when the two CMS files disagree on state, trust the provider file (see issue 16)
        coalesce(p.state, f.staffing_state)                   AS state
    FROM mart_facility_quarter f
    LEFT JOIN stg_provider p USING (ccn)
)
SELECT
    -- identity
    b.ccn,
    b.cy_qtr,
    coalesce(p.provider_name, b.provider_name)                AS provider_name,
    b.state,
    b.state IN ('PR', 'GU', 'VI', 'AS', 'MP')                 AS is_territory,
    b.county_name,
    b.county_fips,
    r.county_fips5,
    b.has_provider_record,

    -- staffing (from mart_facility_quarter)
    b.staffing_group,
        CASE b.staffing_group
        WHEN 'Meets all three'  THEN 1
        WHEN 'Meets total only' THEN 2
        WHEN 'Below total'      THEN 3
        ELSE 4
    END                                                       AS staffing_group_order,
    CASE b.weekend_staffing_group
        WHEN 'Meets all three'  THEN 1
        WHEN 'Meets total only' THEN 2
        WHEN 'Below total'      THEN 3
        ELSE 4
    END                                                       AS weekend_staffing_group_order,
    b.weekend_staffing_group,
    b.meets_total, b.meets_rn, b.meets_aide,
    b.passes_average_fails_weekend,
    b.total_hprd, b.rn_hprd, b.lpn_hprd, b.aide_hprd,
    b.weekday_total_hprd, b.weekend_total_hprd, b.weekend_drop_hprd,
    b.pct_days_meeting_total, b.pct_weekend_days_meeting_total,
    b.total_gap_hprd, b.extra_hours_needed_per_day, b.extra_8hr_shifts_needed_per_day,
    b.avg_daily_census, b.days_valid, b.days_excluded,

    -- facility characteristics (comparison groups and controls)
    p.ownership_type,
    p.ownership_category,
    p.chain_name,
    p.chain_name IS NOT NULL                                  AS is_chain,
    p.certified_beds,
    CASE
        WHEN p.certified_beds IS NULL THEN NULL
        WHEN p.certified_beds < 60    THEN '1. Under 60 beds'
        WHEN p.certified_beds < 120   THEN '2. 60-119 beds'
        ELSE '3. 120+ beds'
    END                                                       AS size_band,
    p.casemix_index,
    p.is_special_focus,

    -- rurality: CMS's yes/no flag plus USDA's 9-level code
    p.is_urban,
    r.rucc_code,
    r.rucc_description,
    r.is_metro,
    CASE
        WHEN r.rucc_code IS NULL         THEN NULL
        WHEN r.rucc_code <= 3            THEN '1. Metro'
        WHEN r.rucc_code IN (4, 6, 8)    THEN '2. Nonmetro, next to a metro area'
        ELSE                                  '3. Nonmetro, remote'
    END                                                       AS rurality,

    -- outcomes (the overall rating includes staffing, so prefer the components)
    p.health_inspection_rating,
    p.qm_rating,
    p.staffing_rating,
    p.overall_rating,
    p.latest_survey_deficiencies,
    p.weighted_health_score,
    p.number_of_fines,
    p.fines_dollars,
    p.total_penalties,
    p.nurse_turnover_pct,

    -- reconciliation against CMS's published figure
    p.cms_total_hprd,
    b.total_hprd - p.cms_total_hprd                           AS diff_vs_cms_total_hprd,
    p.snapshot_date                                           AS provider_snapshot_date
FROM base b
LEFT JOIN stg_provider p    USING (ccn)
LEFT JOIN stg_rural_codes r ON r.state = b.state AND r.county_fips3 = b.county_fips;
