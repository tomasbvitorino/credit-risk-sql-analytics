-- =====================================================================
-- CREDIT RISK ANALYTICS — SQL PORTFOLIO PROJECT
-- Home Credit Default Risk dataset (Kaggle): application, bureau,
-- previous_application — relational credit risk data
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. DEFAULT RATE BY EXTERNAL CREDIT SCORE QUARTILE
-- EXT_SOURCE_2/3 are normalized external credit scoring sources.
-- Buckets applicants into quartiles and compares default rate.
-- ---------------------------------------------------------------------
WITH scored AS (
    SELECT
        SK_ID_CURR,
        TARGET,
        EXT_SOURCE_2,
        NTILE(4) OVER (ORDER BY EXT_SOURCE_2) AS score_quartile
    FROM application
    WHERE EXT_SOURCE_2 IS NOT NULL
)
SELECT
    score_quartile,
    COUNT(*) AS n_applicants,
    ROUND(100.0 * SUM(TARGET) / COUNT(*), 2) AS default_rate_pct
FROM scored
GROUP BY score_quartile
ORDER BY score_quartile;


-- ---------------------------------------------------------------------
-- 2. CREDIT-TO-INCOME RATIO vs DEFAULT RATE (business risk metric)
-- ---------------------------------------------------------------------
WITH ratios AS (
    SELECT
        SK_ID_CURR,
        TARGET,
        AMT_CREDIT / NULLIF(AMT_INCOME_TOTAL, 0) AS credit_income_ratio
    FROM application
    WHERE AMT_INCOME_TOTAL > 0
),
buckets AS (
    SELECT
        *,
        CASE
            WHEN credit_income_ratio < 2 THEN '<2x'
            WHEN credit_income_ratio < 4 THEN '2-4x'
            WHEN credit_income_ratio < 6 THEN '4-6x'
            ELSE '6x+'
        END AS ratio_bucket
    FROM ratios
)
SELECT
    ratio_bucket,
    COUNT(*) AS n_applicants,
    ROUND(100.0 * SUM(TARGET) / COUNT(*), 2) AS default_rate_pct
FROM buckets
GROUP BY ratio_bucket
ORDER BY
    CASE ratio_bucket WHEN '<2x' THEN 1 WHEN '2-4x' THEN 2 WHEN '4-6x' THEN 3 ELSE 4 END;


-- ---------------------------------------------------------------------
-- 3. BUREAU CREDIT HISTORY: applicants with active overdue credit
-- elsewhere (external delinquency signal) — JOIN + aggregation
-- ---------------------------------------------------------------------
WITH bureau_overdue AS (
    SELECT
        SK_ID_CURR,
        COUNT(*) AS n_active_credits,
        SUM(CASE WHEN CREDIT_DAY_OVERDUE > 0 THEN 1 ELSE 0 END) AS n_overdue_credits,
        SUM(AMT_CREDIT_SUM_DEBT) AS total_external_debt
    FROM bureau
    WHERE CREDIT_ACTIVE = 'Active'
    GROUP BY SK_ID_CURR
)
SELECT
    CASE WHEN bo.n_overdue_credits > 0 THEN 'Has overdue external credit' ELSE 'No overdue external credit' END AS overdue_flag,
    COUNT(DISTINCT a.SK_ID_CURR) AS n_applicants,
    ROUND(100.0 * SUM(a.TARGET) / COUNT(*), 2) AS default_rate_pct
FROM application a
JOIN bureau_overdue bo ON bo.SK_ID_CURR = a.SK_ID_CURR
GROUP BY overdue_flag;


-- ---------------------------------------------------------------------
-- 4. RANK APPLICANTS BY TOTAL EXTERNAL DEBT WITHIN EACH INCOME TYPE
-- (window function: RANK partitioned by segment)
-- ---------------------------------------------------------------------
WITH debt AS (
    SELECT
        a.SK_ID_CURR,
        a.NAME_INCOME_TYPE,
        COALESCE(SUM(b.AMT_CREDIT_SUM_DEBT), 0) AS total_external_debt
    FROM application a
    LEFT JOIN bureau b ON b.SK_ID_CURR = a.SK_ID_CURR AND b.CREDIT_ACTIVE = 'Active'
    WHERE a.NAME_INCOME_TYPE IN ('Working', 'Commercial associate', 'State servant')
    GROUP BY a.SK_ID_CURR, a.NAME_INCOME_TYPE
),
ranked AS (
    SELECT
        *,
        RANK() OVER (PARTITION BY NAME_INCOME_TYPE ORDER BY total_external_debt DESC) AS debt_rank
    FROM debt
)
SELECT NAME_INCOME_TYPE, SK_ID_CURR, ROUND(total_external_debt, 2) AS total_external_debt, debt_rank
FROM ranked
WHERE debt_rank <= 5
ORDER BY NAME_INCOME_TYPE, debt_rank;


-- ---------------------------------------------------------------------
-- 5. PREVIOUS APPLICATION APPROVAL RATE BY LOAN PURPOSE
-- ---------------------------------------------------------------------
SELECT
    NAME_CASH_LOAN_PURPOSE,
    COUNT(*) AS n_applications,
    SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Approved' THEN 1 ELSE 0 END) AS n_approved,
    ROUND(100.0 * SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Approved' THEN 1 ELSE 0 END) / COUNT(*), 2) AS approval_rate_pct
FROM previous_application
WHERE NAME_CASH_LOAN_PURPOSE NOT IN ('XAP', 'XNA')
GROUP BY NAME_CASH_LOAN_PURPOSE
HAVING COUNT(*) > 500
ORDER BY approval_rate_pct DESC;


-- ---------------------------------------------------------------------
-- 6. REPEAT CUSTOMERS: default rate for applicants with prior loans
-- vs first-time applicants (correlated subquery)
-- ---------------------------------------------------------------------
SELECT
    CASE
        WHEN EXISTS (
            SELECT 1 FROM previous_application p WHERE p.SK_ID_CURR = a.SK_ID_CURR
        ) THEN 'Repeat applicant'
        ELSE 'First-time applicant'
    END AS applicant_type,
    COUNT(*) AS n_applicants,
    ROUND(100.0 * SUM(TARGET) / COUNT(*), 2) AS default_rate_pct
FROM application a
GROUP BY applicant_type;


-- ---------------------------------------------------------------------
-- 7. AGE GROUP vs EMPLOYMENT LENGTH vs DEFAULT RATE
-- (DAYS_BIRTH / DAYS_EMPLOYED are negative day counts from application date)
-- ---------------------------------------------------------------------
WITH derived AS (
    SELECT
        TARGET,
        CAST(-DAYS_BIRTH / 365.25 AS INTEGER) AS age_years,
        CASE
            WHEN DAYS_EMPLOYED > 0 THEN NULL  -- anomalous placeholder value (365243) means unemployed/pensioner
            ELSE CAST(-DAYS_EMPLOYED / 365.25 AS INTEGER)
        END AS years_employed
    FROM application
)
SELECT
    CASE
        WHEN age_years < 30 THEN '<30'
        WHEN age_years < 40 THEN '30-39'
        WHEN age_years < 50 THEN '40-49'
        WHEN age_years < 60 THEN '50-59'
        ELSE '60+'
    END AS age_group,
    ROUND(AVG(years_employed), 1) AS avg_years_employed,
    COUNT(*) AS n_applicants,
    ROUND(100.0 * SUM(TARGET) / COUNT(*), 2) AS default_rate_pct
FROM derived
GROUP BY age_group
ORDER BY age_group;


-- ---------------------------------------------------------------------
-- 8. MONTHLY TREND OF PREVIOUS LOAN DECISIONS (approved vs refused)
-- DAYS_DECISION is negative days relative to current application;
-- converted to a relative month bucket for trend visualization
-- ---------------------------------------------------------------------
WITH decisions AS (
    SELECT
        NAME_CONTRACT_STATUS,
        CAST(-DAYS_DECISION / 30 AS INTEGER) AS months_before_current_app
    FROM previous_application
    WHERE NAME_CONTRACT_STATUS IN ('Approved', 'Refused')
)
SELECT
    months_before_current_app,
    SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Approved' THEN 1 ELSE 0 END) AS approved,
    SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Refused' THEN 1 ELSE 0 END) AS refused,
    ROUND(100.0 * SUM(CASE WHEN NAME_CONTRACT_STATUS = 'Refused' THEN 1 ELSE 0 END) / COUNT(*), 2) AS refusal_rate_pct
FROM decisions
WHERE months_before_current_app BETWEEN 0 AND 36
GROUP BY months_before_current_app
ORDER BY months_before_current_app;


-- ---------------------------------------------------------------------
-- 9. RUNNING TOTAL OF EXTERNAL CREDIT EXPOSURE OVER TIME (per applicant
-- sample) — window function: cumulative sum ordered by credit start date
-- ---------------------------------------------------------------------
SELECT
    SK_ID_CURR,
    DAYS_CREDIT,
    AMT_CREDIT_SUM,
    SUM(AMT_CREDIT_SUM) OVER (
        PARTITION BY SK_ID_CURR
        ORDER BY DAYS_CREDIT
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_credit_exposure
FROM bureau
WHERE SK_ID_CURR IN (SELECT SK_ID_CURR FROM bureau GROUP BY SK_ID_CURR HAVING COUNT(*) >= 5 LIMIT 3)
ORDER BY SK_ID_CURR, DAYS_CREDIT;


-- ---------------------------------------------------------------------
-- 10. HOUSING TYPE + EDUCATION: default rate matrix (pivot-style)
-- ---------------------------------------------------------------------
SELECT
    NAME_HOUSING_TYPE,
    NAME_EDUCATION_TYPE,
    COUNT(*) AS n_applicants,
    ROUND(100.0 * SUM(TARGET) / COUNT(*), 2) AS default_rate_pct
FROM application
GROUP BY NAME_HOUSING_TYPE, NAME_EDUCATION_TYPE
HAVING COUNT(*) > 200
ORDER BY default_rate_pct DESC
LIMIT 15;
