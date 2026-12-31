-- A. Data load and source data (GL extract)
--- A1	Every voucher balances:	every voucher balances: debits = credits, so the amounts (AccountingCurrencyAmount) in each voucher sum to 0
WITH voucher_table AS (
	SELECT DataAreaId, 
			Voucher, 
			SUM(AccountingCurrencyAmount) as voucher_sum
	FROM GeneralJournalAccountEntry
	GROUP BY DataAreaId, Voucher
	)

SELECT
    'A1'                                              AS check_id,
    'Every voucher balances'                          AS check_name,
    COUNT(*)                                          AS vouchers_tested,
    SUM(CASE WHEN ABS(voucher_sum) > 0.005 THEN 1 ELSE 0 END) AS vouchers_unbalanced,
    CASE WHEN SUM(CASE WHEN ABS(voucher_sum) > 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END                  AS result
FROM voucher_table;

---A2	Every voucher balances in CHF? ReportingCurrencyAmount per Voucher = 0
WITH voucher_totals AS (
    SELECT
        DataAreaId,
        Voucher,
        SUM(ReportingCurrencyAmount) AS voucher_sum_chf
    FROM GeneralJournalAccountEntry
    GROUP BY DataAreaId, Voucher
)
SELECT
    'A2'                                                    AS check_id,
    'Every voucher balances in CHF'                         AS check_name,
    COUNT(*)                                                AS vouchers_tested,
    SUM(CASE WHEN ABS(voucher_sum_chf) > 0.005 THEN 1 ELSE 0 END) AS vouchers_unbalanced,
    CASE WHEN SUM(CASE WHEN ABS(voucher_sum_chf) > 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END                        AS result
FROM voucher_totals;

--- A3 no missing dates, all dates within the extract period
---- Query 1 – No missing dates, all within the expected range
SELECT
	'A3a' AS check_id,
	'Date are valid and in range' AS check_name,
	COUNT(*) AS line_tested,
	SUM(CASE WHEN AccountingDate IS NULL THEN 1 ELSE 0 END) AS missing_date,
	SUM( CASE WHEN AccountingDate < '2023-03-01' OR
					AccountingDate > '2026-09-30' THEN 1 ELSE 0 END) AS out_of_range,
	MIN(AccountingDate) AS first_day,
	MAX(AccountingDate) AS last_day,
	CASE WHEN SUM( CASE WHEN AccountingDate IS NULL
							OR AccountingDate < '2023-01-01'
							OR AccountingDate > '2026-09-30' THEN 1 ELSE 0 END) = 0
							THEN 'PASS' ELSE 'FAIL' END AS Result
FROM GeneralJournalAccountEntry;

---- Query 2: every date is a valid ISO date (SQLite version)
----TRY_CONVERT(date, AccountingDate, 23) IS NULL (style 23 = yyyy-mm-dd)

SELECT
    'A3b' AS check_id,
    'Dates are valid ISO dates' AS check_name,
    COUNT(*) AS lines_tested,
    SUM(CASE WHEN TRY_CONVERT(date, AccountingDate, 23) IS NULL
              OR TRY_CONVERT(date, AccountingDate, 23) <> AccountingDate THEN 1 ELSE 0 END) AS invalid_dates,
    CASE WHEN SUM(CASE WHEN TRY_CONVERT(date, AccountingDate, 23) IS NULL
                        OR TRY_CONVERT(date, AccountingDate, 23) <> AccountingDate THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM GeneralJournalAccountEntry;

---- A3c: fiscal year/period columns match the accounting date
SELECT
    'A3c' AS check_id,
    'FiscalYear/Period match date' AS check_name,
    COUNT(*) AS lines_tested,
    SUM(CASE WHEN FiscalYear   <> YEAR (AccountingDate)
              OR FiscalPeriod <> MONTH (AccountingDate) THEN 1 ELSE 0 END) AS mismatches,
    CASE WHEN SUM(CASE WHEN FiscalYear   <> YEAR (AccountingDate)
                        OR FiscalPeriod <> MONTH (AccountingDate) THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM GeneralJournalAccountEntry;

--- A4 Accounts match the chart of accounts: Every GL MainAccount exists in COA, same data type
-- A4: Every GL MainAccount exists in the chart of accounts
WITH gl_mapped AS (
    SELECT
        gl.MainAccount,
        mc.MainAccountId                       -- NULL when no match in COA
    FROM GeneralJournalAccountEntry gl
    LEFT JOIN MainAccounts mc
           ON gl.MainAccount = mc.MainAccountId
)
SELECT
    'A4'                                   AS check_id,
    'Every GL MainAccount exists in COA'   AS check_name,
    COUNT(*)                               AS lines_tested,
    SUM(CASE WHEN MainAccountId IS NULL THEN 1 ELSE 0 END) AS lines_unmapped,
    CASE WHEN SUM(CASE WHEN MainAccountId IS NULL THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END       AS result
FROM gl_mapped;

-- A4b: Every account appears only once in the chart of accounts
SELECT
    'A4b' AS check_id,
    'COA account IDs are unique' AS check_name,
    COUNT(*) AS accounts_tested,
    COUNT(*) - COUNT(DISTINCT MainAccountId) AS duplicate_ids,
    CASE WHEN COUNT(*) = COUNT(DISTINCT MainAccountId) THEN 'PASS' ELSE 'FAIL' END AS result
FROM MainAccounts;

---A5 Entity codes are valid DataAreaId ? {CH01, DE01, US01}
WITH entity_gl AS (
    SELECT DataAreaId, COUNT(*) AS line_count
    FROM GeneralJournalAccountEntry
    GROUP BY DataAreaId
),
unknown AS (
    SELECT e.DataAreaId, e.line_count
    FROM entity_gl e
    LEFT JOIN LegalEntities le ON e.DataAreaId = le.DataAreaId
    WHERE le.DataAreaId IS NULL
)

SELECT
    'A5' AS check_id,
    'Entity codes are valid' AS check_name,
    (SELECT COUNT(*) FROM entity_gl)              AS codes_tested,
    COUNT(*)                                      AS codes_unknown,
    COALESCE(SUM(line_count), 0)                  AS lines_affected,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS result
FROM unknown;

--- A6 Opening balances are isolated Rows dated 1 Jan 2023 are PeriodCode = Opening only
WITH flags AS(
Select 
	gl.*,
	mc.Type,
	--No normal transaction on or before 1 Jan 2023
	CASE WHEN AccountingDate <= '2023-01-01' AND PeriodCode <> 'Opening' THEN 1 ELSE 0 END AS normal_in_open,

	-- All opening lines are dated 1 Jan 2023
	CASE WHEN PeriodCode = 'Opening' AND AccountingDate <> '2023-01-01' THEN 1 ELSE 0 END AS  opening_wrong_date,

	-- Opening lines touch only balance-sheet accounts.
	  CASE WHEN PeriodCode = 'Opening' AND mc.Type = 'Profit and loss' THEN 1 ELSE 0 END AS opening_on_pl
From GeneralJournalAccountEntry gl
LEFT JOIN MainAccounts mc
On gl.MainAccount = mc.MainAccountId
)

SELECT
    'A6' AS check_id,
    'Opening balances are isolated' AS check_name,
    SUM(CASE WHEN PeriodCode = 'Opening' THEN 1 ELSE 0 END) AS opening_lines,
    SUM(normal_in_open)     AS normal_lines_in_open,
    SUM(opening_wrong_date) AS opening_lines_wrong_date,
    SUM(opening_on_pl)      AS opening_lines_on_pl_accounts,
    CASE WHEN SUM(normal_in_open + opening_wrong_date + opening_on_pl) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM flags;
--- A7 Customer subledger ties to GL Invoices ? settlements = GL 130100 per entity
--- Open receivables from the subledger = GL balance of 130100, per company, at a given date
With invoice  AS(
 SELECT DataAreaId, 
		SUM(InvoiceAmount) AS invoiced
 FROM CustInvoiceJour
 WHERE InvoiceAccount NOT LIKE 'C-IC-%'
      AND InvoiceDate <= '2026-09-30'
    GROUP BY DataAreaId
	),
	settled AS (
    SELECT DataAreaId, SUM(Amount) AS settled
    FROM CustSettlement
    WHERE CustAccount NOT LIKE 'C-IC-%'
      AND PaymentDate <= '2026-09-30'
    GROUP BY DataAreaId
),
	gl AS (
    SELECT DataAreaId, SUM(AccountingCurrencyAmount) AS gl_balance
    FROM GeneralJournalAccountEntry
    WHERE MainAccount = '130100'
      AND AccountingDate <= '2026-09-30'
    GROUP BY DataAreaId
)
SELECT 
  'A7' AS check_id,
  le.DataAreaId,
   COALESCE(i.invoiced, 0) - COALESCE(s.settled, 0)  AS subledger_open,
   COALESCE(g.gl_balance, 0)                         AS gl_130100,
   COALESCE(i.invoiced, 0) - COALESCE(s.settled, 0) - COALESCE(g.gl_balance, 0) AS difference,
    CASE WHEN ABS(COALESCE(i.invoiced, 0) - COALESCE(s.settled, 0) - COALESCE(g.gl_balance, 0)) < 0.01
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM LegalEntities le
LEFT JOIN invoice i ON i.DataAreaId = le.DataAreaId
LEFT JOIN settled  s ON s.DataAreaId = le.DataAreaId
LEFT JOIN gl       g ON g.DataAreaId = le.DataAreaId
ORDER BY le.DataAreaId;

--- A8 Cash never negative 110100 running balance ? 0
-- Expected: 0 days with a negative balance, for every company
WITH daily AS (                                  
    SELECT DataAreaId, AccountingDate,
           SUM(AccountingCurrencyAmount) AS day_movement
    FROM GeneralJournalAccountEntry
    WHERE MainAccount = '110100'
    GROUP BY DataAreaId, AccountingDate
),
running AS (                                    
    SELECT DataAreaId, AccountingDate,day_movement,
           SUM(day_movement) OVER (
               PARTITION BY DataAreaId
               ORDER BY AccountingDate
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS end_of_day_balance
    FROM daily
)
SELECT                                            
    'A8' AS check_id,
    'Cash never negative' AS check_name,
    COUNT(DISTINCT DataAreaId) AS entities_tested,
    COUNT(*) AS days_tested,
    SUM(CASE WHEN end_of_day_balance < 0 THEN 1 ELSE 0 END) AS days_negative,
    CASE WHEN SUM(CASE WHEN end_of_day_balance < 0 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM running;

-- B. Trial balance (per company)
-- B1: trial balance sums to zero, per company, at every period end

WITH periods AS (
    SELECT 'Open' AS period, CAST('2023-01-01' AS DATE) AS end_date
    UNION ALL
    SELECT 'FY23', CAST('2023-12-31' AS DATE)
    UNION ALL
    SELECT 'FY24', CAST('2024-12-31' AS DATE)
    UNION ALL
    SELECT 'FY25', CAST('2025-12-31' AS DATE)
    UNION ALL
    SELECT 'YTD26', CAST('2026-09-30' AS DATE)
),
tb_totals AS (
    SELECT p.period, p.end_date, gl.DataAreaId,
           SUM(gl.AccountingCurrencyAmount) AS tb_total
    FROM periods p
    JOIN GeneralJournalAccountEntry gl
      ON gl.AccountingDate <= p.end_date        
    GROUP BY p.period, p.end_date, gl.DataAreaId
)
SELECT 'B1' AS check_id, 
		'Trial balance sums to zero' AS check_name,
       COUNT(*) AS balances_tested,                          
       SUM(CASE WHEN ABS(tb_total) >= 0.005 THEN 1 ELSE 0 END) AS balances_failing,
       CASE WHEN SUM(CASE WHEN ABS(tb_total) >= 0.005 THEN 1 ELSE 0 END) = 0
            THEN 'PASS' ELSE 'FAIL' END AS result
FROM tb_totals;   

--- B2 Activity excludes closing entries PeriodCode ? "Closing"
WITH periods AS (
    SELECT 'FY23' AS period, CAST('2023-01-01' AS DATE) AS start_date, CAST('2023-12-31' AS DATE) AS end_date
    UNION ALL SELECT 'FY24', CAST('2024-01-01' AS DATE), CAST('2024-12-31' AS DATE)
    UNION ALL SELECT 'FY25', CAST('2025-01-01' AS DATE), CAST('2025-12-31' AS DATE)
),

pl_activity AS (
    SELECT
        p.period,
        gl.DataAreaId,
        SUM(CASE WHEN gl.PeriodCode <> 'Closing' THEN gl.AccountingCurrencyAmount ELSE 0 END) AS activity_excl_closing,
        SUM(gl.AccountingCurrencyAmount)                                                     AS activity_incl_closing
    FROM periods p
    JOIN GeneralJournalAccountEntry gl
      ON gl.AccountingDate BETWEEN p.start_date AND p.end_date      
    JOIN MainAccounts mc
      ON gl.MainAccount = mc.MainAccountId
    WHERE mc.Type = 'Profit and loss'
    GROUP BY p.period, gl.DataAreaId
)

SELECT
    period,
    DataAreaId,
    -activity_excl_closing AS net_income_excl_closing, 
    -activity_incl_closing AS net_income_incl_closing,
    CASE WHEN ABS(activity_incl_closing) < 0.01
          AND ABS(activity_excl_closing) >= 0.01      
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM pl_activity
ORDER BY DataAreaId, period;

--- B3 Activity only for P&L accounts BS accounts = 0 in the Activity block
SELECT 
'B3' as check_id,
 'Activity only for P&L accounts' AS check_name,
  COUNT(*) AS values_tested, --288 values tested (24 balance-sheet accounts × 4 periods × 3 companies)
 SUM( CASE WHEN ABS(Activity) >= 0.05 THEN 1 ELSE 0 END) AS values_failing,
 CASE WHEN SUM(CASE WHEN ABS(Activity) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM dbo.vw_TB
WHERE Type = 'Balance sheet' AND Period <> 'Open';  -- Open has no activity column

--- B4 P&L accounts zero at year-end All P&L balances at 31 Dec = 0 
SELECT 'B4' AS check_id, COUNT(*) AS values_tested,
       SUM(CASE WHEN ABS(Balance) >= 0.005 THEN 1 ELSE 0 END) AS values_failing
FROM dbo.vw_TB
WHERE Type = 'Profit and loss' AND Period IN ('FY23', 'FY24', 'FY25');

--- B5 Year-end close = that year's profit
SELECT DataAreaId, Period, -SUM(Activity) AS net_income
FROM dbo.vw_TB
WHERE Type = 'Profit and loss' AND Period <> 'Open'
GROUP BY DataAreaId, Period, SortOrder
ORDER BY DataAreaId, SortOrder;

--C. Company financial statements (local currency)
--- C0 Every account mapped to a statement line
SELECT
    'C0' AS check_id,
    'Every account mapped to a statement line' AS check_name,
    COUNT(*) AS items_tested,                                        -- 53 accounts
    SUM(CASE WHEN LineOrder IS NULL THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN LineOrder IS NULL THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM dbo.vw_AccountMapping;

---C1 Balance sheet balances Expected: difference = 0

WITH d AS (
    SELECT DataAreaId, Period,
           SUM(CASE WHEN Category = 'Asset' THEN Amount ELSE -Amount END) AS difference
    FROM dbo.vw_BS
    WHERE RowType = 'Line'
    GROUP BY DataAreaId, Period, SortOrder
)
SELECT
    'C1' AS check_id,
    'Balance sheet balances' AS check_name,
    COUNT(*) AS items_tested,                                        -- 15 = 3 entities x 5 periods
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;


---C2 Current year earnings 0 at 31 Dec; YTD profit at 30 Sep 2026
WITH d AS (
    SELECT b.DataAreaId, b.Period, b.Amount AS cye_on_bs,
       CASE WHEN b.Period = 'YTD26' THEN i.Amount ELSE 0 END AS expected,
       b.Amount - CASE WHEN b.Period = 'YTD26' THEN i.Amount ELSE 0 END AS difference
FROM dbo.vw_BS b
LEFT JOIN dbo.vw_IS i ON i.DataAreaId = b.DataAreaId AND i.Period = b.Period AND i.LineName = 'Net income'
WHERE b.LineName = 'Current year earning' AND b.Period <> 'Open'
)
SELECT
    'C2' AS check_id,
    'Current year earnings correct' AS check_name,
    COUNT(*) AS items_tested,                                        -- 12
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;

-- C3 Cash flow ties to cash CFO + CFI + CFF = change in cash
WITH cf AS (
    SELECT DataAreaId, Period, SUM(Amount) AS net_cash_flow
    FROM dbo.vw_CF
    GROUP BY DataAreaId, Period
),
cash AS (
    SELECT DataAreaId, Period,
           Balance - LAG(Balance) OVER (PARTITION BY DataAreaId ORDER BY SortOrder) AS cash_change
    FROM dbo.vw_TB
    WHERE MainAccount = '110100'
),
d AS (
    SELECT c.DataAreaId, c.Period, cf.net_cash_flow - c.cash_change AS difference
    FROM cash c
    JOIN cf ON cf.DataAreaId = c.DataAreaId AND cf.Period = c.Period
)
SELECT
    'C3' AS check_id,
    'Cash flow ties to change in cash' AS check_name,
    COUNT(*) AS items_tested,                                        -- 12
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;
---C4 – Depreciation on the IS = depreciation add-back in the CF

WITH d AS (
    SELECT i.DataAreaId, i.Period, i.Amount + c.Amount AS difference   -- IS negative, CF add-back positive
    FROM dbo.vw_IS i
    JOIN dbo.vw_CF c
      ON c.DataAreaId = i.DataAreaId AND c.Period = i.Period AND c.CF_Line = 'Depreciation'
    WHERE i.LineName = 'Depreciation'
)
SELECT
    'C4' AS check_id,
    'Depreciation = change in accumulated depreciation' AS check_name,
    COUNT(*) AS items_tested,                                        -- 12
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;

---C5 – Capex = additions in the fixed-asset register
WITH reg AS (
    SELECT a.DataAreaId, p.Period, SUM(a.AcquisitionCost) AS additions
    FROM dbo.AssetTable a
    JOIN dbo.Periods p ON a.AcquisitionDate BETWEEN p.StartDate AND p.EndDate
    GROUP BY a.DataAreaId, p.Period
),
d AS (
    SELECT c.DataAreaId, c.Period, c.Amount + COALESCE(r.additions, 0) AS difference   -- capex negative
    FROM dbo.vw_CF c
    LEFT JOIN reg r ON r.DataAreaId = c.DataAreaId AND r.Period = c.Period
    WHERE c.CF_Line = 'Capex'
)
SELECT
    'C5' AS check_id,
    'Capex = fixed-asset register additions' AS check_name,
    COUNT(*) AS items_tested,                                        -- 12
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;

---C6 – Dividends in the CF = dividend postings on 281000
WITH div AS (
    SELECT gl.DataAreaId, p.Period, SUM(gl.AccountingCurrencyAmount) AS dividends
    FROM dbo.GeneralJournalAccountEntry gl
    JOIN dbo.Periods p ON gl.AccountingDate BETWEEN p.StartDate AND p.EndDate
    WHERE gl.MainAccount = '281000' AND gl.PeriodCode = 'Normal'
    GROUP BY gl.DataAreaId, p.Period
),
d AS (
    SELECT c.DataAreaId, c.Period, c.Amount + COALESCE(v.dividends, 0) AS difference   -- CF negative, ledger debit positive
    FROM dbo.vw_CF c
    LEFT JOIN div v ON v.DataAreaId = c.DataAreaId AND v.Period = c.Period
    WHERE c.CF_Line = 'Dividends paid'
)
SELECT
    'C6' AS check_id,
    'Dividends = 281000 dividend postings' AS check_name,
    COUNT(*) AS items_tested,                                        -- 12
    SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) AS items_failing,
    CASE WHEN SUM(CASE WHEN ABS(difference) >= 0.005 THEN 1 ELSE 0 END) = 0
         THEN 'PASS' ELSE 'FAIL' END AS result
FROM d;