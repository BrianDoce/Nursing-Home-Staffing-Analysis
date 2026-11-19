-- Grain: one row per day of the week per quarter. Shows the weekend dip nationally.
CREATE OR REPLACE TABLE mart_day_of_week AS
SELECT
    cy_qtr,
    isodow(work_date)                                     AS day_number,      -- 1 = Monday ... 7 = Sunday
    dayname(work_date)                                    AS day_name,
    any_value(is_weekend)                                 AS is_weekend,
    count(*)                                              AS facility_days,
    sum(total_hours) / sum(census)                        AS total_hprd,
    sum(rn_hours)    / sum(census)                        AS rn_hprd,
    sum(aide_hours)  / sum(census)                        AS aide_hprd,
    avg((total_hours / census < 3.48)::INT)               AS pct_facility_days_below_total
FROM stg_staffing
WHERE NOT (flag_zero_census OR flag_zero_hours OR flag_implausible_hours)
GROUP BY cy_qtr, day_number, day_name;
