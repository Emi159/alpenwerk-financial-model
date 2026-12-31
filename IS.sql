CREATE OR ALTER VIEW dbo.vw_IS AS
WITH lines AS (
SELECT t.DataAreaId, t.Period, t.SortOrder, m.LineName, m.LineOrder, -SUM(Activity) AS Amount
FROM vw_TB t
JOIN vw_AccountMapping m ON t.MainAccount = m.MainAccount
WHERE m.Statement = 'IS' AND t.Period <> 'Open'
GROUP BY t.DataAreaId, t.Period, t.SortOrder, m.LineOrder, m.LineName
),

running AS ( --to produce the subtotals (gross profit, EBITDA, EBIT, profit before tax, net income
SELECT *,
SUM(Amount) OVER (PARTITION BY DataAreaId, Period ORDER BY LineOrder  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS RunningTotal
FROM lines
)

SELECT DataAreaId, Period, SortOrder, LineOrder, LineName, Amount, 'Line' AS RowType
FROM lines
UNION ALL
SELECT DataAreaId, Period, SortOrder, LineOrder + 0.5,
       CASE LineOrder WHEN 2 THEN 'Gross profit' WHEN 10 THEN 'EBITDA' WHEN 11 THEN 'EBIT'
                      WHEN 12 THEN 'Profit before tax' WHEN 13 THEN 'Net income' END,
       RunningTotal, 'Subtotal'
FROM running
WHERE LineOrder IN (2, 10, 11, 12, 13)
