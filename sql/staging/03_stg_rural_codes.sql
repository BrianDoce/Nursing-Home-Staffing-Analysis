CREATE OR REPLACE TABLE stg_rural_codes AS
WITH src AS (
    SELECT * 
    FROM read_csv('data/2023-rural-urban-continuum-codes.csv', all_varchar = true, encoding = 'latin-1')
)
SELECT
    lpad(fips, 5, '0') AS county_fips5,
    RIGHT(lpad(fips, 5, '0'), 3) AS county_fips3,
    any_value(state) AS state,
    any_value(County_Name) AS county_name,
    MAX(TRY_CAST("Value" AS INTEGER)) FILTER (WHERE "Attribute" = 'RUCC_2023') AS rucc_code,
    MAX("Value") FILTER (WHERE "Attribute" = 'Description') AS rucc_description,
    MAX(TRY_CAST("Value" AS INTEGER)) FILTER (WHERE "Attribute" = 'Population_2020') AS population_2020,
    MAX(TRY_CAST("Value" AS INTEGER)) FILTER (WHERE "Attribute" = 'RUCC_2023') <= 3 AS is_metro

FROM src
GROUP BY fips;