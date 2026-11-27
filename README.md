Nursing Home Staffing vs. the Repealed Federal Minimum

How many U.S. nursing homes would have met the federal minimum staffing standard that was withdrawn before it took effect, and do homes above it score better on inspections?

An end-to-end analytics project: Python ingestion, a tested SQL pipeline in DuckDB, and a Power BI dashboard, built on 1.3 million daily staffing records from CMS for 14,474 nursing homes (April–June 2026).

Overview

Key findings
Fewer than 1 in 4 homes would have met the full standard. 3,322 of 14,474 homes (23.0%) met all three minimums: 3.48 total nurse hours per resident per day, 0.55 registered nurse hours and 2.45 nurse aide hours. 9,720 (67.2%) met the 3.48 total alone.
Quarterly averages hide a weekend gap. Of the 9,720 homes that met 3.48 on average, 4,338 (45%) fell below it on weekends. That is 30% of all nursing homes.
Better-staffed homes have better inspection results, with no cliff at the standard. Homes at or above 3.48 averaged 2.98 health inspection stars, against 2.50 for homes below it. Ratings rise steadily with staffing across the range rather than jumping at 3.48.
For-profit homes are the least likely to meet the standard. 14.02% of For-profit homes meet the standard vs. 41.56% of Government vs. 51.14% Non-profit

These are associations, not proof that staffing causes better outcomes. See Limitations.

Background

In May 2024, CMS finalized the first federal minimum staffing standard for nursing homes: 3.48 total nurse hours per resident per day, including 0.55 from registered nurses and 2.45 from nurse aides, plus a registered nurse on site 24 hours a day. The requirements were to phase in from 2026.

The standard was withdrawn by an interim final rule published in December 2025, effective February 2, 2026. Supporters argued it would save lives; opponents argued facilities, especially rural ones, could not hire enough staff. A Senate bill introduced in February 2026 would restore the same thresholds.

This project measures how far homes are from the standard today and whether staffing is associated with the quality measures CMS publishes.

Dashboard
Page	Question it answers
1. Overview	How many homes would have met the standard?
2. The weekend gap	Does the quarterly average hide weekend shortfalls?
3. Staffing and quality	Do better-staffed homes score better on inspections?
4. Who falls short	Which states, ownership types, rural areas and sizes fall short?
5. Facility lookup	Search any home and drill through to its detail
6. Methodology	Sources, definitions, exclusions, validation

The weekend gap Staffing and quality Who falls short

The Power BI file is in dashboard/.

Data
Source	Coverage	Used for
CMS Payroll Based Journal, Daily Nurse Staffing	April 1 – June 30, 2026: 1,317,134 facility-days, 14,474 homes	Nurse hours by role and daily resident count
CMS Nursing Home Provider Information	September 2026 release: 14,686 homes	Star ratings, inspections, fines, ownership, beds, CMS's published staffing figures
USDA Rural-Urban Continuum Codes	2023	Urban or rural classification of each county

All three are public. The data files are not committed to this repo; see How to run it.

Pipeline
CMS and USDA sources
Python ingestion
Raw CSVs
Staging: SQL
Data tests
Marts: SQL
Parquet / CSV exports
Power BI
Layer	What it does
Ingestion (ingestion/)	Pulls the staffing data from the CMS API with paging, retries, backoff, rate limiting, resume after interruption, and a row count check against the API's total
Staging (sql/staging/)	One table per source. Fixes types (identifiers stay text to keep leading zeros), renames columns, rolls up hours by role, flags invalid rows without deleting them
Marts (sql/marts/)	Analysis tables, each with one defined grain
Tests (run_tests.py)	35 tests that fail the run, plus reported counts for coverage, data quality and benchmarks
Marts
Table	One row per	Contents
mart_facility_quarter	facility	Hours per resident (whole quarter, weekday, weekend), pass/fail on each minimum, staffing group, gap to 3.48 in extra 8-hour shifts per day
mart_facility_profile	facility	The above joined to ratings, inspections, fines, ownership, size and rurality
mart_state_summary	state	Share meeting each minimum, median hours, extra shifts needed
mart_day_of_week	day of the week	National hours per resident, Monday to Sunday
How to run it

Requires Python 3.10+.

bash
python -m venv .venv
.venv\Scripts\activate          # Windows
# source .venv/bin/activate     # macOS / Linux
pip install -r requirements.txt

1. Get the data into a data/ folder with these names:

File	How to get it
data/pbj_daily_nurse_staffing.csv	python ingestion/ingest_pbj.py --out data/pbj_daily_nurse_staffing.csv
data/nh_provider_info.csv	Download the CSV from the Provider Information page. The CMS API refused scripted requests during development, so the bulk download is the reliable route
data/2023-rural-urban-continuum-codes.csv	Download the CSV from the USDA page

2. Build, test and export:

bash
python build.py          # staging, then marts, into nursing.duckdb
python run_tests.py      # exits with an error if any test fails
python export_marts.py   # writes exports/*.parquet and exports/*.csv

3. Open dashboard/nursing_staffing.pbix in Power BI Desktop and refresh, pointing it at the files in exports/ if prompted.

Methodology

Hours per resident per day = total nurse hours ÷ total resident-days across the quarter. This is the method CMS uses; averaging daily ratios gives a slightly different answer.

Roles:

RN hours include directors of nursing and administrative RNs.
Aide hours include certified nurse aides, aides in training and medication aides.
LPN hours count toward the 3.48 total only.

Staffing groups: Meets all three, Meets total only (3.48 or more, but short on RN or aide hours), Below total. Weekday and weekend figures are calculated separately.

Outcomes: CMS health inspection rating, quality measure rating, deficiencies on the latest inspection, and fines. The overall star rating is not used because it already includes a staffing component, which would partly compare staffing with itself.

Data cleaning
2,353 facility-days (0.18%) were excluded as reporting errors: 97 with no residents, 1,392 with residents but no nurse hours, and 864 above 12 hours per resident. They are flagged in staging and excluded in the marts, so the counts stay visible.
One home (Guam Memorial Hospital Authority) is listed as Hawaii in the staffing file and Guam in the provider file. When the two files disagree, the mart uses the provider file's state. After the correction, every home matched a rural code.
7 homes in the staffing file have no provider record, so they have no ratings. 126 provider records have no health inspection rating and 198 have no quality rating, mostly homes too new to rate.
Validation
Against CMS's published figures: calculated total hours per resident matched the figure CMS publishes within 0.25 hours for 14,248 of 14,306 homes (99.6%). Before removing invalid days, every home matched; the 58 differences are most likely homes affected by the exclusions above, which CMS's figure does not remove.
Against an independent benchmark: a 2024 KFF analysis of earlier data found about 19% of homes met all three minimums and nearly 60% met the 3.48 total. This analysis finds 23.0% and 67.2% for Q2 2026: the same pattern, somewhat higher, which would fit staffing having risen since KFF's data period. The project does not test why.
Limitations
Association, not causation. Better-staffed homes may differ in ownership, size, resident needs or state Medicaid funding. No controls have been applied yet.
Mismatched time windows. One quarter of staffing is compared with inspection ratings built from roughly three years of inspections.
The 24-hour RN requirement is not tested. The data has daily hours, not shift times.
Resident counts come from clinical assessments and can lag actual admissions and discharges.
One quarter only. Seasonal patterns are not captured.
What I'd do next
Add more quarters and track whether the share meeting the standard is changing.
Fit a regression of inspection outcomes on staffing with controls for state, ownership, size and case mix.
Compare homes that meet the standard with their own employees against those relying on agency staff.
Add a facility-level day-of-week mart so the detail page can show each home's weekly pattern.
Repository structure
├── ingestion/          Python scripts that download the source data
├── sql/
│   ├── staging/        one cleaned table per source
│   └── marts/          analysis tables used by the dashboard
├── build.py            runs the SQL layers in order
├── run_tests.py        data tests
├── export_marts.py     exports marts for Power BI
├── dashboard/          screenshots and the Power BI file
└── docs/               issues log: problems found and how they were fixed

The issues log records every problem hit during the build, from encoding errors to a build script that reported success after running nothing, with the cause and fix for each.

Built by Brian Docena · Data is public and published by CMS and USDA.