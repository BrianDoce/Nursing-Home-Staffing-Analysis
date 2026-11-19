-- Grain: one row per facility per quarter.
-- Hours per resident day (HPRD) = total hours / total resident-days, the same method CMS uses.
-- Invalid days (zero census, zero hours, above 12 HPRD) are excluded from every ratio but counted.
CREATE OR REPLACE TABLE mart_facility_quarter AS
WITH params AS (
    -- the repealed 2024 federal minimums
    SELECT 3.48 AS min_total, 0.55 AS min_rn, 2.45 AS min_aide
),
days AS (
    SELECT *,
           NOT (flag_zero_census OR flag_zero_hours OR flag_implausible_hours) AS is_valid
    FROM stg_staffing
),
agg AS (
    SELECT
        ccn,
        cy_qtr,
        any_value(provider_name)                              AS provider_name,
        any_value(state)                                      AS staffing_state,
        any_value(county_name)                                AS county_name,
        any_value(county_fips)                                AS county_fips,

        count(*)                                              AS days_reported,
        count(*) FILTER (WHERE is_valid)                      AS days_valid,
        count(*) FILTER (WHERE NOT is_valid)                  AS days_excluded,
        avg(census) FILTER (WHERE is_valid)                   AS avg_daily_census,

        -- whole quarter
        sum(total_hours) FILTER (WHERE is_valid) / sum(census) FILTER (WHERE is_valid) AS total_hprd,
        sum(rn_hours)    FILTER (WHERE is_valid) / sum(census) FILTER (WHERE is_valid) AS rn_hprd,
        sum(aide_hours)  FILTER (WHERE is_valid) / sum(census) FILTER (WHERE is_valid) AS aide_hprd,
        sum(lpn_hours)   FILTER (WHERE is_valid) / sum(census) FILTER (WHERE is_valid) AS lpn_hprd,

        -- weekdays only
        sum(total_hours) FILTER (WHERE is_valid AND NOT is_weekend)
            / sum(census) FILTER (WHERE is_valid AND NOT is_weekend)                   AS weekday_total_hprd,
        sum(rn_hours)    FILTER (WHERE is_valid AND NOT is_weekend)
            / sum(census) FILTER (WHERE is_valid AND NOT is_weekend)                   AS weekday_rn_hprd,

        -- weekends only
        sum(total_hours) FILTER (WHERE is_valid AND is_weekend)
            / sum(census) FILTER (WHERE is_valid AND is_weekend)                       AS weekend_total_hprd,
        sum(rn_hours)    FILTER (WHERE is_valid AND is_weekend)
            / sum(census) FILTER (WHERE is_valid AND is_weekend)                       AS weekend_rn_hprd,
        sum(aide_hours)  FILTER (WHERE is_valid AND is_weekend)
            / sum(census) FILTER (WHERE is_valid AND is_weekend)                       AS weekend_aide_hprd,

        -- how often the facility clears the total minimum on a given day
        count(*) FILTER (WHERE is_valid AND total_hours / census >= (SELECT min_total FROM params))
                                                              AS days_meeting_total,
        count(*) FILTER (WHERE is_valid AND is_weekend)       AS weekend_days_valid,
        count(*) FILTER (WHERE is_valid AND is_weekend
                         AND total_hours / census >= (SELECT min_total FROM params))
                                                              AS weekend_days_meeting_total
    FROM days
    GROUP BY ccn, cy_qtr
)
SELECT
    a.*,

    -- pass / fail on each minimum (whole quarter)
    a.total_hprd >= p.min_total                               AS meets_total,
    a.rn_hprd    >= p.min_rn                                  AS meets_rn,
    a.aide_hprd  >= p.min_aide                                AS meets_aide,

    CASE
        WHEN a.total_hprd IS NULL THEN 'No valid data'
        WHEN a.total_hprd >= p.min_total AND a.rn_hprd >= p.min_rn AND a.aide_hprd >= p.min_aide
             THEN 'Meets all three'
        WHEN a.total_hprd >= p.min_total THEN 'Meets total only'
        ELSE 'Below total'
    END                                                       AS staffing_group,

    CASE
        WHEN a.weekend_total_hprd IS NULL THEN 'No valid data'
        WHEN a.weekend_total_hprd >= p.min_total AND a.weekend_rn_hprd >= p.min_rn
             AND a.weekend_aide_hprd >= p.min_aide THEN 'Meets all three'
        WHEN a.weekend_total_hprd >= p.min_total THEN 'Meets total only'
        ELSE 'Below total'
    END                                                       AS weekend_staffing_group,

    -- the "hidden by the average" case: passes over the quarter, fails on weekends
    a.total_hprd >= p.min_total AND a.weekend_total_hprd < p.min_total
                                                              AS passes_average_fails_weekend,
    a.weekday_total_hprd - a.weekend_total_hprd               AS weekend_drop_hprd,
    a.days_meeting_total / nullif(a.days_valid, 0)            AS pct_days_meeting_total,
    a.weekend_days_meeting_total / nullif(a.weekend_days_valid, 0)
                                                              AS pct_weekend_days_meeting_total,

    -- size of the gap: extra nurse hours per day needed to reach 3.48
    greatest(p.min_total - a.total_hprd, 0)                   AS total_gap_hprd,
    greatest(p.min_total - a.total_hprd, 0) * a.avg_daily_census
                                                              AS extra_hours_needed_per_day,
    greatest(p.min_total - a.total_hprd, 0) * a.avg_daily_census / 8
                                                              AS extra_8hr_shifts_needed_per_day
FROM agg a
CROSS JOIN params p;
