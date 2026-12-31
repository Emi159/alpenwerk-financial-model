--DROP VIEW vw_BS
CREATE OR ALTER VIEW dbo.vw_BS AS

WITH lines AS (
select t.DataAreaId, t.Period, t.SortOrder, SUM(Balance*PresentationSign) AS Amount, m.LineOrder, m.LineName, Category
from vw_TB t
join vw_AccountMapping m on m.MainAccount = t.MainAccount
where m.Statement= 'BS'
GROUP BY t.DataAreaId, t.Period, t.SortOrder, m.LineOrder, m.LineName, Category

UNION ALL
SELECT DataAreaId, Period, SortOrder, SUM(Balance), 303,'Current year earning', 'Equity' -- P&L balances not yet closed
FROM vw_TB
where Type = 'Balance sheet'
GROUP BY DataAreaId, Period, SortOrder
)

SELECT DataAreaId, Period, SortOrder, Category, LineOrder , LineName, Amount, 'Line' AS RowType
FROM lines
UNION ALL
SELECT DataAreaId, Period, SortOrder, Category, MAX(LineOrder) + 0.5, 'Total ' + LOWER(Category), SUM(Amount), 'Total'
FROM lines
GROUP BY DataAreaId, Period, SortOrder, Category
