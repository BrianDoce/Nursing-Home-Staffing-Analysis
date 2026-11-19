import duckdb
con = duckdb.connect("nursing.duckdb", read_only=True)

# 1. the two rural code rows that fail the test
con.sql("SELECT * FROM stg_rural_codes WHERE rucc_code IS NULL OR rucc_code NOT BETWEEN 1 AND 9").show()

# 2. the facility with no rural code
con.sql("""SELECT staffing_group, count(*) AS facilities,
       round(avg(health_inspection_rating), 2) AS avg_inspection_rating,
       round(avg(qm_rating), 2) AS avg_quality_rating,
       round(avg(latest_survey_deficiencies), 1) AS avg_deficiencies,
       round(avg(fines_dollars), 0) AS avg_fines
FROM mart_facility_profile
WHERE staffing_group <> 'No valid data'
GROUP BY 1 ORDER BY 1;""").show()

# 3. the facility whose state differs between files
con.sql("""SELECT DISTINCT s.ccn, s.provider_name, s.state AS staffing_state, p.state AS provider_state
           FROM stg_staffing s JOIN stg_provider p USING (ccn) WHERE s.state <> p.state""").show()
for t in ["stg_staffing", "stg_provider", "stg_rural_codes"]:
    print(t, [r[0] for r in con.sql(f"DESCRIBE {t}").fetchall()])
con.close()