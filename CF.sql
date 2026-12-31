--DROP VIEW dbo.vw_CF

CREATE OR ALTER VIEW dbo.vw_CF AS

WITH change AS (

SELECT t.DataAreaId, t.Period, t.SortOrder, m.CF_Section, m.SectionOrder, m.CF_Line, m.LineOrder, Balance,
Lag(Balance, 1) OVER ( PARTITION BY DataAreaId, LineOrder ORDER BY Period) As pre_balance,
(Balance -Lag(Balance, 1) OVER ( PARTITION BY DataAreaId, LineOrder, t.MainAccount ORDER BY SortOrder)) AS change_amount
FROM vw_TB t 
JOIN vw_AccountMapping m ON m.MainAccount = t.MainAccount
WHERE m.Statement = 'BS' 
),

bs_lines AS (

 SELECT DataAreaId, Period, SortOrder, CF_Section, SectionOrder, CF_Line,
  CASE WHEN CF_Line = 'Depreciation' THEN 2 ELSE MIN(LineOrder) END AS CF_Order,
           -SUM(change_amount) AS Amount
 FROM change
 WHERE Period <> 'Open' AND CF_Line NOT IN ('Cash', 'Retained earnings')
 GROUP BY DataAreaId, Period, SortOrder, CF_Section, SectionOrder, CF_Line
),

ni AS (
    SELECT DataAreaId, Period, SortOrder, -SUM(Activity) AS NetIncome
    FROM dbo.vw_TB
    WHERE Type = 'Profit and loss' AND Period <> 'Open'
    GROUP BY DataAreaId, Period, SortOrder
),
equity AS (                                       -- retained earnings + unclosed P&L, ledger signs
    SELECT DataAreaId, Period, SortOrder,
           SUM(Balance) - LAG(SUM(Balance)) OVER (PARTITION BY DataAreaId ORDER BY SortOrder) AS Change
    FROM dbo.vw_TB
    WHERE MainAccount = '281000' OR  Type = 'Profit and loss'
    GROUP BY DataAreaId, Period, SortOrder
)

SELECT DataAreaId, Period, SortOrder, 'Operating' AS CF_Section, 1 AS SectionOrder,
       'Net income' AS CF_Line, 1 AS CF_Order, NetIncome AS Amount
FROM ni
UNION ALL
SELECT DataAreaId, Period, SortOrder, CF_Section, SectionOrder, CF_Line, CF_Order, Amount
FROM bs_lines
UNION ALL
SELECT e.DataAreaId, e.Period, e.SortOrder, 'Financing', 3, 'Dividends paid', 303,
       -e.Change - n.NetIncome                    -- ?(RE + CYE) ? net income = ?dividends
FROM equity e
JOIN ni n ON n.DataAreaId = e.DataAreaId AND n.Period = e.Period
