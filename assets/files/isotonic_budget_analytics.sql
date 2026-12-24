-- Isotonic drink budget project: all SQL in reading order (SQLite).
-- 1. Run part 01, load the raw tables, then parts 02 to 04.
-- 2. Run isotonic_forecast.py, which writes the forecast_week table.
-- 3. Run part 05 to turn the forecast into a budget split.
-- The source data is not included here.

-- 01_schema.sql: tables. Raw tables hold the source files unchanged; everything else is derived in SQL.
PRAGMA foreign_keys = ON;

CREATE TABLE raw_trends (
    source_file    TEXT NOT NULL,
    geo_code       TEXT NOT NULL,          -- 'ID' = Indonesia
    week_start     TEXT NOT NULL,          -- Sunday, as given by Google Trends
    term           TEXT NOT NULL,
    raw_value      TEXT NOT NULL,          -- kept as text because Google can write '<1'
    PRIMARY KEY (source_file, week_start, term)
);

CREATE TABLE raw_trends_map (
    province_name  TEXT PRIMARY KEY,
    map_score      INTEGER NOT NULL        -- 100 = province where the topic has the highest share of searches
);

CREATE TABLE raw_weather_daily (
    geo_code       TEXT NOT NULL,
    city           TEXT NOT NULL,
    obs_date       TEXT NOT NULL,
    temp_max_c     REAL,
    rain_mm        REAL,
    humidity_pct   REAL,
    PRIMARY KEY (city, obs_date)
);

CREATE TABLE raw_races (
    race_id        INTEGER PRIMARY KEY,
    list_year      INTEGER NOT NULL,
    start_date     TEXT NOT NULL,
    end_date       TEXT NOT NULL,
    race_name      TEXT NOT NULL,
    distance       TEXT,
    place          TEXT
);

CREATE TABLE ref_ramadan (
    hijri_year     INTEGER PRIMARY KEY,
    ramadan_start  TEXT NOT NULL,
    eid_date       TEXT NOT NULL,          -- 1 Syawal; Ramadan ends the day before
    status         TEXT NOT NULL CHECK (status IN ('official', 'estimate')),
    source         TEXT NOT NULL
);

-- Maps words in a race's place text to a province. Priority 1 = province name, 2 = city or venue.
CREATE TABLE ref_place_rule (
    pattern        TEXT PRIMARY KEY,
    geo_code       TEXT NOT NULL,
    priority       INTEGER NOT NULL CHECK (priority IN (1, 2))
);

CREATE TABLE dim_province (
    geo_code        TEXT PRIMARY KEY,
    province_name   TEXT NOT NULL UNIQUE,
    population_2025 INTEGER NOT NULL CHECK (population_2025 > 0)
);

CREATE TABLE dim_week (
    week_start      TEXT PRIMARY KEY,
    week_end        TEXT NOT NULL,
    year            INTEGER NOT NULL,
    month           INTEGER NOT NULL,
    ramadan_days    INTEGER NOT NULL,      -- 0 to 7
    eid_week        INTEGER NOT NULL,      -- 1 if Eid al-Fitr falls in this week
    ramadan_status  TEXT,                  -- 'estimate' for dates not yet set by the government
    brand_race_week INTEGER NOT NULL,      -- 1 if Pocari Sweat Run is in this week or starts in the next one
    is_observed     INTEGER NOT NULL,      -- 0 for future weeks used only for forecasting
    is_comparable   INTEGER NOT NULL       -- 0 for the newest weeks, which Google reports on a different basis
);

CREATE TABLE fact_search_week (
    geo_code        TEXT NOT NULL,         -- 'ID' = Indonesia, otherwise dim_province
    week_start      TEXT NOT NULL REFERENCES dim_week (week_start),
    category_index  REAL NOT NULL,         -- 0-100 within this geo only; never compare levels across provinces
    pocari_index    REAL NOT NULL,
    is_zero         INTEGER NOT NULL,      -- 1 = too few searches for Google to report, not zero demand
    PRIMARY KEY (geo_code, week_start)
);

CREATE TABLE bridge_race_province (
    race_id         INTEGER PRIMARY KEY REFERENCES raw_races (race_id),
    geo_code        TEXT,                  -- NULL when no rule matches; 'OTHER' = outside the six provinces
    n_candidates    INTEGER NOT NULL       -- more than 1 = tied rules, left unassigned
);

-- 02_transform.sql: calendar, search facts and race-to-province matching.

-- Calendar: every Sunday from the first Trends week to 13 weeks after the last one.
WITH RECURSIVE bounds AS (
    SELECT MIN(week_start) AS first_week, MAX(week_start) AS last_week FROM raw_trends
), weeks AS (
    SELECT first_week AS week_start FROM bounds
    UNION ALL
    SELECT DATE(week_start, '+7 days') FROM weeks, bounds
    WHERE week_start < DATE(last_week, '+91 days')
)
INSERT INTO dim_week
SELECT w.week_start,
       DATE(w.week_start, '+6 days'),
       CAST(STRFTIME('%Y', w.week_start) AS INTEGER),
       CAST(STRFTIME('%m', w.week_start) AS INTEGER),
       -- Days of overlap between this week and Ramadan.
       COALESCE((SELECT SUM(CAST(JULIANDAY(MIN(DATE(w.week_start, '+6 days'), DATE(r.eid_date, '-1 day')))
                              - JULIANDAY(MAX(w.week_start, r.ramadan_start)) + 1 AS INTEGER))
                 FROM ref_ramadan r
                 WHERE r.ramadan_start <= DATE(w.week_start, '+6 days') AND r.eid_date > w.week_start), 0),
       EXISTS (SELECT 1 FROM ref_ramadan r
               WHERE r.eid_date BETWEEN w.week_start AND DATE(w.week_start, '+6 days')),
       (SELECT MAX(r.status) FROM ref_ramadan r
        WHERE r.ramadan_start <= DATE(w.week_start, '+6 days') AND r.eid_date >= w.week_start),
       EXISTS (SELECT 1 FROM raw_races x
               WHERE LOWER(x.race_name) LIKE 'pocari sweat run%'
                 AND x.start_date <= DATE(w.week_start, '+13 days') AND x.end_date >= w.week_start),
       w.week_start <= b.last_week,
       -- In small provinces the newest three weeks show values Google previously reported as zero.
       w.week_start <= DATE(b.last_week, '-21 days')
FROM weeks w CROSS JOIN bounds b;

-- One row per place and week, with the two search terms as columns.
INSERT INTO fact_search_week
SELECT geo_code, week_start,
       MAX(CASE WHEN term LIKE '%mizone%' THEN v END),
       MAX(CASE WHEN term = 'pocari sweat' THEN v END),
       MAX(CASE WHEN term LIKE '%mizone%' THEN v END) = 0
FROM (SELECT geo_code, week_start, term,
             CASE WHEN raw_value LIKE '<%' THEN 0.5 ELSE CAST(raw_value AS REAL) END AS v
      FROM raw_trends
      WHERE source_file <> 'trends_ID_5terms.csv')
GROUP BY geo_code, week_start;

-- Race to province: province name beats city, then the longest match wins ('pik 2' beats 'pik').
INSERT INTO bridge_race_province
WITH clean AS (
    SELECT race_id,
           ' ' || LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(place,
               ',', ' '), '.', ' '), '-', ' '), '(', ' '), ')', ' '), '/', ' ')) || ' ' AS place_text
    FROM raw_races
), matches AS (
    SELECT c.race_id, r.geo_code,
           RANK() OVER (PARTITION BY c.race_id ORDER BY r.priority, LENGTH(r.pattern) DESC) AS rnk
    FROM clean c
    JOIN ref_place_rule r ON c.place_text LIKE '% ' || r.pattern || ' %'
), best AS (
    SELECT race_id, MIN(geo_code) AS geo_code, COUNT(DISTINCT geo_code) AS n
    FROM matches WHERE rnk = 1 GROUP BY race_id
)
SELECT x.race_id, CASE WHEN b.n = 1 THEN b.geo_code END, COALESCE(b.n, 0)
FROM raw_races x LEFT JOIN best b USING (race_id);

-- 03_views.sql: the views used by the forecast and by Power BI.

-- Which provinces have enough data to forecast? Rule: at least 70% non-zero weeks in every year from 2022.
CREATE VIEW v_province_eligibility AS
WITH by_year AS (
    SELECT f.geo_code, w.year, 100.0 * AVG(1 - f.is_zero) AS pct_nonzero
    FROM fact_search_week f JOIN dim_week w USING (week_start)
    WHERE f.geo_code <> 'ID' AND w.is_comparable = 1 AND w.year >= 2022
    GROUP BY f.geo_code, w.year
), overall AS (
    SELECT f.geo_code, 100.0 * AVG(1 - f.is_zero) AS pct_nonzero
    FROM fact_search_week f JOIN dim_week w USING (week_start)
    WHERE w.is_comparable = 1 GROUP BY f.geo_code
)
SELECT p.geo_code, p.province_name, p.population_2025, m.map_score,
       ROUND(o.pct_nonzero, 1) AS pct_nonzero_all,
       ROUND(MIN(y.pct_nonzero), 1) AS pct_nonzero_worst_year,
       CASE WHEN o.geo_code IS NULL THEN 'map only (weekly data not exported)'
            WHEN MIN(y.pct_nonzero) >= 70 THEN 'forecast'
            ELSE 'map only (too many zero weeks)' END AS decision
FROM dim_province p
LEFT JOIN raw_trends_map m USING (province_name)
LEFT JOIN overall o USING (geo_code)
LEFT JOIN by_year y USING (geo_code)
GROUP BY p.geo_code;

-- Weather: average the cities each day, then the days each week. Partial weeks stay NULL.
CREATE VIEW v_weather_week AS
WITH daily AS (
    SELECT geo_code, obs_date, AVG(temp_max_c) AS t, AVG(rain_mm) AS r, AVG(humidity_pct) AS h
    FROM raw_weather_daily WHERE temp_max_c IS NOT NULL
    GROUP BY geo_code, obs_date
)
SELECT d.geo_code, w.week_start, COUNT(*) AS days_available,
       CASE WHEN COUNT(*) = 7 THEN ROUND(AVG(t), 2) END AS temp_max_c,
       CASE WHEN COUNT(*) = 7 THEN ROUND(SUM(r), 1) END AS rain_mm,
       CASE WHEN COUNT(*) = 7 THEN ROUND(AVG(h), 1) END AS humidity_pct
FROM daily d JOIN dim_week w ON d.obs_date BETWEEN w.week_start AND w.week_end
GROUP BY d.geo_code, w.week_start;

-- Races per province and week. list_share = share of that year's list, because list coverage grew over time.
CREATE VIEW v_race_week AS
WITH per_year AS (SELECT list_year, COUNT(*) AS n FROM raw_races GROUP BY list_year)
SELECT b.geo_code, w.week_start, COUNT(*) AS race_count,
       ROUND(SUM(100.0 / y.n), 3) AS list_share_pct
FROM raw_races x
JOIN bridge_race_province b USING (race_id)
JOIN per_year y USING (list_year)
JOIN dim_week w ON x.start_date BETWEEN w.week_start AND w.week_end
WHERE b.geo_code IS NOT NULL AND b.geo_code <> 'OTHER'
GROUP BY b.geo_code, w.week_start;

-- Main table: one row per forecast province and week, including 13 future weeks with known calendar facts.
CREATE VIEW v_province_week AS
SELECT p.geo_code, p.province_name, w.week_start, w.year, w.month, w.is_observed, w.is_comparable,
       f.category_index, f.pocari_index, f.is_zero,
       ROUND(AVG(f.category_index) OVER last4, 2)  AS avg_4wk,
       CASE WHEN COUNT(f.category_index) OVER last52 = 52
            THEN ROUND(AVG(f.category_index) OVER last52, 2) END AS avg_52wk,
       LAG(f.category_index, 52) OVER byweek AS same_week_last_year,
       wx.temp_max_c, wx.rain_mm, wx.humidity_pct,
       w.ramadan_days, w.eid_week, w.ramadan_status, w.brand_race_week,
       -- Future race counts are unknown, so they stay NULL instead of 0.
       CASE WHEN w.is_observed = 1 THEN COALESCE(r.race_count, 0) END AS race_count,
       CASE WHEN w.is_observed = 1 THEN COALESCE(r.list_share_pct, 0) END AS race_list_share_pct
FROM v_province_eligibility p
CROSS JOIN dim_week w
LEFT JOIN fact_search_week f ON f.geo_code = p.geo_code AND f.week_start = w.week_start
LEFT JOIN v_weather_week wx ON wx.geo_code = p.geo_code AND wx.week_start = w.week_start
LEFT JOIN v_race_week r ON r.geo_code = p.geo_code AND r.week_start = w.week_start
WHERE p.decision = 'forecast'
WINDOW byweek AS (PARTITION BY p.geo_code ORDER BY w.week_start),
       last4  AS (PARTITION BY p.geo_code ORDER BY w.week_start ROWS BETWEEN 3 PRECEDING AND CURRENT ROW),
       last52 AS (PARTITION BY p.geo_code ORDER BY w.week_start ROWS BETWEEN 51 PRECEDING AND CURRENT ROW);

-- How much of national interest is about the Pocari Sweat Run race or the Mizone motorbike?
CREATE VIEW v_national_noise AS
SELECT week_start,
       MAX(CASE WHEN term LIKE 'pocari sweat + mizone%' THEN v END) AS category_index,
       MAX(CASE WHEN term = 'pocari sweat run' THEN v END) AS race_searches,
       MAX(CASE WHEN term LIKE 'exotic mizone%' THEN v END) AS motorbike_searches,
       MAX(CASE WHEN term LIKE 'pocari sweat + mizone%' THEN v END)
         - MAX(CASE WHEN term = 'pocari sweat run' THEN v END)
         - MAX(CASE WHEN term LIKE 'exotic mizone%' THEN v END) AS drink_interest
FROM (SELECT week_start, term,
             CASE WHEN raw_value LIKE '<%' THEN 0.5 ELSE CAST(raw_value AS REAL) END AS v
      FROM raw_trends WHERE source_file = 'trends_ID_5terms.csv')
GROUP BY week_start;

-- Baselines to beat: average absolute miss over the last 104 comparable weeks, using only data known at the time.
CREATE VIEW v_baseline_score AS
WITH horizons(h) AS (VALUES (8), (12)),
test_weeks AS (
    SELECT week_start FROM dim_week WHERE is_comparable = 1 ORDER BY week_start DESC LIMIT 104
)
SELECT t.province_name, h.h AS weeks_ahead, COUNT(*) AS n_weeks,
       ROUND(AVG(ABS(t.category_index - o.avg_52wk)), 2) AS miss_52wk_average,
       ROUND(AVG(ABS(t.category_index - t.same_week_last_year)), 2) AS miss_same_week_last_year,
       ROUND(AVG(ABS(t.category_index - o.avg_4wk)), 2) AS miss_4wk_average,
       ROUND(100 * AVG(ABS(t.category_index - o.avg_52wk)) / AVG(t.category_index), 1) AS miss_52wk_pct_of_level
FROM v_province_week t
JOIN test_weeks tw USING (week_start)
CROSS JOIN horizons h
JOIN v_province_week o ON o.geo_code = t.geo_code
                      AND o.week_start = DATE(t.week_start, '-' || (7 * h.h) || ' days')
GROUP BY t.province_name, h.h;

-- 04_quality_checks.sql: each check returns the number of bad rows. Every 'error' check must be 0.
CREATE VIEW v_quality_checks AS
SELECT 'population total differs from the published national total' AS check_name, 'error' AS severity,
       ABS((SELECT SUM(population_2025) FROM dim_province) - 284667253) AS bad_rows
UNION ALL SELECT 'week does not start on Sunday', 'error',
       (SELECT COUNT(*) FROM dim_week WHERE STRFTIME('%w', week_start) <> '0')
UNION ALL SELECT 'place with a missing Trends week', 'error',
       (SELECT COUNT(*) FROM (SELECT geo_code FROM fact_search_week GROUP BY geo_code
                              HAVING COUNT(*) <> (SELECT SUM(is_observed) FROM dim_week)))
UNION ALL SELECT 'search index outside 0-100', 'error',
       (SELECT COUNT(*) FROM fact_search_week WHERE category_index NOT BETWEEN 0 AND 100
                                                 OR pocari_index NOT BETWEEN 0 AND 100)
UNION ALL SELECT 'Pocari above the whole category (Indonesia)', 'error',
       (SELECT COUNT(*) FROM fact_search_week WHERE pocari_index > category_index AND geo_code = 'ID')
-- One term cannot really exceed the group that contains it. In provinces with few searches this
-- shows the size of Google's sampling noise, so it is reported instead of corrected.
UNION ALL SELECT 'Pocari above the whole category (provinces, sampling noise)', 'warning',
       (SELECT COUNT(*) FROM fact_search_week WHERE pocari_index > category_index AND geo_code <> 'ID')
UNION ALL SELECT 'two Indonesia exports disagree', 'error',
       (SELECT COUNT(*) FROM v_national_noise n JOIN fact_search_week f USING (week_start)
        WHERE f.geo_code = 'ID' AND n.category_index <> f.category_index)
UNION ALL SELECT 'map province missing from dim_province', 'error',
       (SELECT COUNT(*) FROM raw_trends_map WHERE province_name NOT IN (SELECT province_name FROM dim_province))
UNION ALL SELECT 'Ramadan not 29 or 30 days', 'error',
       (SELECT COUNT(*) FROM ref_ramadan WHERE JULIANDAY(eid_date) - JULIANDAY(ramadan_start) NOT IN (29, 30))
UNION ALL SELECT 'duplicate province-week in main view', 'error',
       (SELECT COUNT(*) - COUNT(DISTINCT geo_code || week_start) FROM v_province_week)
UNION ALL SELECT 'comparable week without weather', 'error',
       (SELECT COUNT(*) FROM v_province_week WHERE is_comparable = 1 AND temp_max_c IS NULL)
UNION ALL SELECT 'race with an end before its start', 'error',
       (SELECT COUNT(*) FROM raw_races WHERE end_date < start_date)
UNION ALL SELECT 'race listed more than once', 'warning',
       (SELECT COUNT(*) - COUNT(DISTINCT start_date || LOWER(race_name) || LOWER(COALESCE(place, ''))) FROM raw_races)
UNION ALL SELECT 'race with no province match (includes virtual races)', 'warning',
       (SELECT COUNT(*) FROM bridge_race_province WHERE n_candidates = 0)
UNION ALL SELECT 'race matching two provinces equally', 'warning',
       (SELECT COUNT(*) FROM bridge_race_province WHERE n_candidates > 1)
UNION ALL SELECT 'future Ramadan week based on an estimated date', 'warning',
       (SELECT COUNT(*) FROM dim_week WHERE is_observed = 0 AND ramadan_status = 'estimate');

-- 05_priority.sql: turn the forecast into a suggested budget split. Read after running forecast.py.

-- WHERE: each province's share of map interest and of population, among the forecast provinces.
CREATE VIEW v_province_share AS
SELECT geo_code,
       CASE geo_code WHEN 'ID-JK' THEN 'Jakarta' WHEN 'ID-JB' THEN 'West Java' WHEN 'ID-JT' THEN 'Central Java'
                     WHEN 'ID-JI' THEN 'East Java' WHEN 'ID-BT' THEN 'Banten' ELSE province_name END AS province,
       map_score, population_2025,
       1.0 * map_score / SUM(map_score) OVER () AS interest_share,
       1.0 * population_2025 / SUM(population_2025) OVER () AS population_share,
       CASE WHEN pct_nonzero_worst_year < 95 THEN 'Lower: noisy search data' ELSE 'Normal' END AS confidence
FROM v_province_eligibility
WHERE decision = 'forecast';

-- Does the ranking survive other weights? interest_weight 50 is the starting point.
CREATE VIEW v_weight_sensitivity AS
WITH weights(interest_weight) AS (VALUES (0), (25), (50), (75), (100)),
scored AS (
    SELECT w.interest_weight, s.province,
           (w.interest_weight * s.interest_share + (100 - w.interest_weight) * s.population_share) AS budget_pct
    FROM v_province_share s CROSS JOIN weights w
)
SELECT interest_weight, province, ROUND(budget_pct, 1) AS budget_pct,
       RANK() OVER (PARTITION BY interest_weight ORDER BY budget_pct DESC) AS rank_in_weight
FROM scored;

-- WHEN: weeks with a higher forecast, compared with the province's own yearly average, get more.
-- One row per province and week. week_share adds up to 1 within each province.
CREATE VIEW v_budget_plan AS
SELECT s.province, f.week_start, f.forecast, f.low, f.high, f.vs_52wk_average_pct,
       s.interest_share, s.population_share,
       (1 + f.vs_52wk_average_pct / 100) / SUM(1 + f.vs_52wk_average_pct / 100) OVER (PARTITION BY f.geo_code)
           AS week_share,
       w.ramadan_days, w.eid_week, s.confidence
FROM forecast_week f
JOIN v_province_share s USING (geo_code)
JOIN dim_week w USING (week_start);
