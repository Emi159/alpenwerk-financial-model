--DROP VIEW dbo.vw_TB

CREATE VIEW dbo.vw_TB AS
WITH grid AS (
    SELECT le.DataAreaId,
           mc.MainAccountId AS MainAccount, mc.Name, mc.Type, mc.FinancialStatementLine,
           p.Period, p.StartDate, p.EndDate, p.SortOrder
    FROM dbo.LegalEntities le
    CROSS JOIN dbo.MainAccounts mc
    CROSS JOIN dbo.Periods p
)

SELECT 
g.DataAreaId, g.MainAccount, g.Name, g.Type, g.FinancialStatementLine,
g.Period, g.StartDate, g.EndDate, g.SortOrder,
-- Activity block: P&L accounts only, within the period, closing entries excluded
  COALESCE(SUM(CASE WHEN g.Type = 'Profit and loss'
                       AND g.StartDate IS NOT NULL
                       AND gl.AccountingDate >= g.StartDate AND gl.AccountingDate <= g.EndDate
                       AND gl.PeriodCode <> 'Closing'
                      THEN gl.AccountingCurrencyAmount END), 0) AS Activity,

-- Balance block: all accounts, everything up to the end date
COALESCE(SUM(gl.AccountingCurrencyAmount), 0) AS Balance
--COALESCE(SUM(CASE WHEN g.Type = 'Balance sheet' THEN gl.AccountingCurrencyAmount END), 0) AS Balance 
FROM grid g
LEFT JOIN dbo.GeneralJournalAccountEntry gl
ON gl.DataAreaId = g.DataAreaId
AND gl.MainAccount = g.MainAccount
AND gl.AccountingDate <= g.EndDate
GROUP BY g.DataAreaId, g.MainAccount, g.Name, g.Type, g.FinancialStatementLine,
         g.Period, g.StartDate, g.EndDate, g.SortOrder;