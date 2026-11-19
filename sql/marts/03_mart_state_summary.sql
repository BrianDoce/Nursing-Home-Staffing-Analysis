-- Grain: one row per state per quarter. For the map and state rankings.
CREATE OR REPLACE TABLE mart_state_summary AS
SELECT
    state,
    cy_qtr,
    any_value(is_territory)                                               AS is_territory,
    count(*)                                                              AS facilities,
    avg((staffing_group = 'Meets all three')::INT)                        AS pct_meets_all_three,
    avg(meets_total::INT)                                                 AS pct_meets_total,
    avg(meets_rn::INT)                                                    AS pct_meets_rn,
    avg(meets_aide::INT)                                                  AS pct_meets_aide,
    avg((weekend_staffing_group = 'Meets all three')::INT)                AS pct_weekend_meets_all_three,
    avg(passes_average_fails_weekend::INT)                                AS pct_passes_average_fails_weekend,
    median(total_hprd)                                                    AS median_total_hprd,
    median(weekend_drop_hprd)                                             AS median_weekend_drop_hprd,
    sum(extra_hours_needed_per_day)                                       AS extra_hours_needed_per_day,
    sum(extra_8hr_shifts_needed_per_day)                                  AS extra_8hr_shifts_needed_per_day,
    avg(health_inspection_rating)                                         AS avg_health_inspection_rating,
    avg(qm_rating)                                                        AS avg_qm_rating
FROM mart_facility_profile
WHERE staffing_group <> 'No valid data'
GROUP BY state, cy_qtr;
