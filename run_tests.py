"""Data tests for the staging and mart layers.

TESTS    count rows that break a rule; anything above 0 fails the run.
WARNINGS count things that are expected in real data; they are reported, never failed.
"""
from pathlib import Path
import os
import sys
import duckdb

ROOT = Path(__file__).resolve().parent
os.chdir(ROOT)  # so the data/ path below resolves from the project root

RAW = "read_csv('data/pbj_daily_nurse_staffing.csv', types = {'PROVNUM': 'VARCHAR', 'COUNTY_FIPS': 'VARCHAR', 'WorkDate': 'VARCHAR'})"
FACILITIES = "(SELECT DISTINCT ccn, state, county_fips AS county_fips3 FROM stg_staffing)"

TESTS = {
    # ---- stg_staffing ----
    "staffing: no rows lost or added in staging":
        f"SELECT abs((SELECT count(*) FROM stg_staffing) - (SELECT count(*) FROM {RAW}))",
    "staffing: table is not empty":
        "SELECT CASE WHEN count(*) = 0 THEN 1 ELSE 0 END FROM stg_staffing",
    "staffing: one row per facility per day":
        "SELECT count(*) FROM (SELECT ccn, work_date FROM stg_staffing GROUP BY 1, 2 HAVING count(*) > 1)",
    "staffing: provider number present and 6 characters":
        "SELECT count(*) FROM stg_staffing WHERE ccn IS NULL OR length(ccn) <> 6",
    "staffing: county code present and 3 characters":
        "SELECT count(*) FROM stg_staffing WHERE county_fips IS NULL OR length(county_fips) <> 3",
    "staffing: date present and inside a single quarter":
        "SELECT CASE WHEN count(*) FILTER (WHERE work_date IS NULL) > 0 "
        "OR count(DISTINCT date_trunc('quarter', work_date)) > 1 THEN 1 ELSE 0 END FROM stg_staffing",
    "staffing: census present and not negative":
        "SELECT count(*) FROM stg_staffing WHERE census IS NULL OR census < 0",
    "staffing: hours present and not negative":
        "SELECT count(*) FROM stg_staffing WHERE rn_hours IS NULL OR lpn_hours IS NULL OR aide_hours IS NULL "
        "OR rn_hours < 0 OR lpn_hours < 0 OR aide_hours < 0",
    "staffing: total equals RN + LPN + aide":
        "SELECT count(*) FROM stg_staffing WHERE abs(total_hours - (rn_hours + lpn_hours + aide_hours)) > 0.01",
    "staffing: weekend flag matches the calendar":
        "SELECT count(*) FROM stg_staffing WHERE is_weekend <> (dayname(work_date) IN ('Saturday', 'Sunday'))",
    "staffing: employee + contract hours equal the reported total (source check)":
        f"SELECT count(*) FROM {RAW} WHERE abs(Hrs_RN - (Hrs_RN_emp + Hrs_RN_ctr)) > 0.01 "
        "OR abs(Hrs_LPN - (Hrs_LPN_emp + Hrs_LPN_ctr)) > 0.01 OR abs(Hrs_CNA - (Hrs_CNA_emp + Hrs_CNA_ctr)) > 0.01",

    # ---- stg_provider ----
    "provider: table is not empty":
        "SELECT CASE WHEN count(*) = 0 THEN 1 ELSE 0 END FROM stg_provider",
    "provider: one row per facility":
        "SELECT count(*) FROM (SELECT ccn FROM stg_provider GROUP BY 1 HAVING count(*) > 1)",
    "provider: provider number present and 6 characters":
        "SELECT count(*) FROM stg_provider WHERE ccn IS NULL OR length(ccn) <> 6",
    "provider: ratings between 1 and 5 when present":
        "SELECT count(*) FROM stg_provider WHERE overall_rating NOT BETWEEN 1 AND 5 "
        "OR health_inspection_rating NOT BETWEEN 1 AND 5 OR qm_rating NOT BETWEEN 1 AND 5 "
        "OR staffing_rating NOT BETWEEN 1 AND 5",
    "provider: every ownership type mapped to a category":
        "SELECT count(*) FROM stg_provider WHERE ownership_category IS NULL OR ownership_category = 'Unknown'",
    "provider: a single snapshot date":
        "SELECT CASE WHEN count(DISTINCT snapshot_date) = 1 AND count(*) = count(snapshot_date) THEN 0 ELSE 1 END "
        "FROM stg_provider",
    "provider: fines and penalties not negative":
        "SELECT count(*) FROM stg_provider WHERE fines_dollars < 0 OR number_of_fines < 0 OR total_penalties < 0",

    # ---- stg_rural_codes ----
    "rural codes: table is not empty":
        "SELECT CASE WHEN count(*) = 0 THEN 1 ELSE 0 END FROM stg_rural_codes",
    "rural codes: one row per county":
        "SELECT count(*) FROM (SELECT county_fips5 FROM stg_rural_codes GROUP BY 1 HAVING count(*) > 1)",
    "rural codes: join key (state + 3-digit county) is unique":
        "SELECT count(*) FROM (SELECT state, county_fips3 FROM stg_rural_codes GROUP BY 1, 2 HAVING count(*) > 1)",
    "rural codes: code between 1 and 9 unless USDA marks the county not applicable":
        "SELECT count(*) FROM stg_rural_codes WHERE rucc_description <> 'Not Applicable' "
        "AND (rucc_code IS NULL OR rucc_code NOT BETWEEN 1 AND 9)",

    # ---- mart_facility_quarter ----
    "facility_quarter: one row per facility per quarter":
        "SELECT count(*) FROM (SELECT ccn, cy_qtr FROM mart_facility_quarter GROUP BY 1, 2 HAVING count(*) > 1)",
    "facility_quarter: every staffing facility present":
        "SELECT abs((SELECT count(*) FROM mart_facility_quarter) "
        "- (SELECT count(*) FROM (SELECT DISTINCT ccn, cy_qtr FROM stg_staffing)))",
    "facility_quarter: valid + excluded days equal reported days":
        "SELECT count(*) FROM mart_facility_quarter WHERE days_valid + days_excluded <> days_reported",
    "facility_quarter: hours per resident between 0 and 12":
        "SELECT count(*) FROM mart_facility_quarter WHERE total_hprd < 0 OR total_hprd > 12 "
        "OR rn_hprd < 0 OR aide_hprd < 0",
    "facility_quarter: RN + LPN + aide equal total":
        "SELECT count(*) FROM mart_facility_quarter WHERE abs(total_hprd - (rn_hprd + lpn_hprd + aide_hprd)) > 0.001",
    "facility_quarter: staffing group agrees with the three pass flags":
        "SELECT count(*) FROM mart_facility_quarter WHERE "
        "(staffing_group = 'Meets all three' AND NOT (meets_total AND meets_rn AND meets_aide)) "
        "OR (staffing_group = 'Meets total only' AND (NOT meets_total OR (meets_rn AND meets_aide))) "
        "OR (staffing_group = 'Below total' AND meets_total) "
        "OR staffing_group IS NULL",
    "facility_quarter: no gap recorded for facilities that meet the total":
        "SELECT count(*) FROM mart_facility_quarter WHERE meets_total AND total_gap_hprd > 0",

    # ---- mart_facility_profile ----
    "facility_profile: same row count as facility_quarter (join did not add or drop rows)":
        "SELECT abs((SELECT count(*) FROM mart_facility_profile) - (SELECT count(*) FROM mart_facility_quarter))",
    "facility_profile: one row per facility per quarter":
        "SELECT count(*) FROM (SELECT ccn, cy_qtr FROM mart_facility_profile GROUP BY 1, 2 HAVING count(*) > 1)",
    "facility_profile: state never missing":
        "SELECT count(*) FROM mart_facility_profile WHERE state IS NULL",

    # ---- mart_state_summary / mart_day_of_week ----
    "state_summary: facilities add up to the profile (excluding no valid data)":
        "SELECT abs((SELECT sum(facilities) FROM mart_state_summary) "
        "- (SELECT count(*) FROM mart_facility_profile WHERE staffing_group <> 'No valid data'))",
    "state_summary: shares between 0 and 1":
        "SELECT count(*) FROM mart_state_summary WHERE pct_meets_all_three NOT BETWEEN 0 AND 1 "
        "OR pct_meets_total NOT BETWEEN 0 AND 1",
    "day_of_week: seven days per quarter":
        "SELECT count(*) FROM (SELECT cy_qtr FROM mart_day_of_week GROUP BY 1 HAVING count(*) <> 7)",
}

# (label, query for the count, query for the denominator used in the percentage)
N_ROWS = "SELECT count(*) FROM stg_staffing"
N_FAC = "SELECT count(DISTINCT ccn) FROM stg_staffing"
N_PROV = "SELECT count(*) FROM stg_provider"
N_MART = "SELECT count(*) FROM mart_facility_profile WHERE staffing_group <> 'No valid data'"

WARNINGS = [
    # data quality
    ("staffing days with zero census", "SELECT count(*) FROM stg_staffing WHERE flag_zero_census", N_ROWS),
    ("staffing days with residents but zero nurse hours", "SELECT count(*) FROM stg_staffing WHERE flag_zero_hours", N_ROWS),
    ("staffing days above 12 hours per resident", "SELECT count(*) FROM stg_staffing WHERE flag_implausible_hours", N_ROWS),
    ("facilities missing days in the quarter",
     "SELECT count(*) FROM (SELECT ccn FROM stg_staffing GROUP BY 1 "
     "HAVING count(*) < (SELECT count(DISTINCT work_date) FROM stg_staffing))", N_FAC),
    # join coverage
    ("staffing facilities with no provider record",
     f"SELECT count(*) FROM {FACILITIES} s ANTI JOIN stg_provider p USING (ccn)", N_FAC),
    ("provider records with no staffing data",
     f"SELECT count(*) FROM stg_provider p ANTI JOIN {FACILITIES} s USING (ccn)", N_PROV),
    ("staffing facilities with no rural code (before state correction)",
     f"SELECT count(*) FROM {FACILITIES} s ANTI JOIN stg_rural_codes r USING (state, county_fips3)", N_FAC),
    ("matched facilities whose state differs between files",
     f"SELECT count(*) FROM {FACILITIES} s JOIN stg_provider p USING (ccn) WHERE s.state <> p.state", N_FAC),
    ("provider records with no health inspection rating",
     "SELECT count(*) FROM stg_provider WHERE health_inspection_rating IS NULL", N_PROV),
    ("provider records with no quality measure rating",
     "SELECT count(*) FROM stg_provider WHERE qm_rating IS NULL", N_PROV),
    # marts
    ("mart facilities with no valid staffing data",
     "SELECT count(*) FROM mart_facility_profile WHERE staffing_group = 'No valid data'",
     "SELECT count(*) FROM mart_facility_profile"),
    ("mart facilities with no rural code (after state correction)",
     "SELECT count(*) FROM mart_facility_profile WHERE rucc_code IS NULL",
     "SELECT count(*) FROM mart_facility_profile"),
    ("mart facilities differing from CMS's published total by more than 0.25",
     "SELECT count(*) FROM mart_facility_profile WHERE abs(diff_vs_cms_total_hprd) > 0.25",
     "SELECT count(*) FROM mart_facility_profile WHERE diff_vs_cms_total_hprd IS NOT NULL"),
    # benchmarks: KFF found 19% met all three and nearly 60% met the 3.48 total (2023 data)
    ("BENCHMARK facilities meeting all three minimums (KFF 2024: about 19%)",
     "SELECT count(*) FROM mart_facility_profile WHERE staffing_group = 'Meets all three'", N_MART),
    ("BENCHMARK facilities meeting the 3.48 total (KFF 2024: nearly 60%)",
     "SELECT count(*) FROM mart_facility_profile WHERE meets_total", N_MART),
    ("NEW facilities that pass on average but fall below 3.48 on weekends",
     "SELECT count(*) FROM mart_facility_profile WHERE passes_average_fails_weekend", N_MART),
]


def scalar(con, sql):
    return con.execute(sql).fetchone()[0]


con = duckdb.connect(str(ROOT / "nursing.duckdb"), read_only=True)
passed = failed = errors = 0
for name, sql in TESTS.items():
    try:
        n = scalar(con, sql)
    except duckdb.Error as exc:  # a broken test should not hide the results of the others
        errors += 1
        print(f"ERROR {name}\n      {str(exc).splitlines()[0]}")
        continue
    if n == 0:
        passed += 1
        print(f"PASS  {name}")
    else:
        failed += 1
        print(f"FAIL  {name}  ({n:,})")

print()
for name, sql, denominator_sql in WARNINGS:
    try:
        n, d = scalar(con, sql), scalar(con, denominator_sql)
        share = f" ({n / d:.2%})" if d else ""
        print(f"INFO  {name}: {n:,} of {d:,}{share}")
    except duckdb.Error as exc:
        errors += 1
        print(f"ERROR {name}\n      {str(exc).splitlines()[0]}")
con.close()

print(f"\n{passed} passed, {failed} failed, {errors} errors")
sys.exit(1 if failed or errors else 0)
