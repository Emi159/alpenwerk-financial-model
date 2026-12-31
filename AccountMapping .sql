CREATE OR ALTER VIEW dbo.vw_AccountMapping AS

WITH base AS (
    SELECT mc.MainAccountId AS MainAccount, mc.Name, mc.Type, mc.Category,
           CASE WHEN mc.Type = 'Profit and loss' THEN 'IS' ELSE 'BS' END AS Statement,
           CASE WHEN mc.MainAccountId LIKE '170%' THEN 'PP&E - cost'                       -- split PP&E
                WHEN mc.MainAccountId LIKE '179%' THEN 'PP&E - accumulated depreciation'
                ELSE mc.FinancialStatementLine END AS LineName
    FROM dbo.MainAccounts mc
)

SELECT MainAccount, Name, Type, Category, Statement, LineName,
       CASE LineName                                                  -- presentation order
            WHEN 'Revenue' THEN 1 WHEN 'Cost of goods sold' THEN 2 WHEN 'Production costs' THEN 3
            WHEN 'Personnel expenses' THEN 4 WHEN 'Occupancy' THEN 5 WHEN 'Sales & marketing' THEN 6
            WHEN 'Logistics' THEN 7 WHEN 'IT' THEN 8 WHEN 'Professional fees' THEN 9
            WHEN 'Other operating expenses' THEN 10 WHEN 'Depreciation' THEN 11
            WHEN 'Financial result' THEN 12 WHEN 'Income tax' THEN 13
            WHEN 'Cash and cash equivalents' THEN 101 WHEN 'Trade receivables' THEN 102
            WHEN 'Intercompany receivables' THEN 103 WHEN 'Inventories' THEN 104
            WHEN 'Prepayments' THEN 105 WHEN 'Other receivables' THEN 106
            WHEN 'PP&E - cost' THEN 107 WHEN 'PP&E - accumulated depreciation' THEN 108
            WHEN 'Trade payables' THEN 201 WHEN 'Intercompany payables' THEN 202
            WHEN 'Other payables' THEN 203 WHEN 'Accruals' THEN 204
            WHEN 'Current tax liabilities' THEN 205 WHEN 'Borrowings' THEN 206
            WHEN 'Share capital' THEN 301 WHEN 'Retained earnings' THEN 302
       END AS LineOrder,
       CASE WHEN Category = 'Asset' THEN 1 ELSE -1 END AS PresentationSign,   -- assets as is; liabilities, equity, P&L flipped
       CASE WHEN Statement = 'IS' THEN NULL
            WHEN LineName = 'Cash and cash equivalents' THEN 'Cash'
            WHEN LineName = 'PP&E - cost' THEN 'Capex'
            WHEN LineName = 'PP&E - accumulated depreciation' THEN 'Depreciation'
            WHEN LineName = 'Retained earnings' THEN 'Retained earnings'
            ELSE 'Change in ' + LOWER(LineName) END AS CF_Line,
       CASE WHEN Statement = 'IS' OR LineName = 'Cash and cash equivalents' THEN NULL
            WHEN LineName = 'PP&E - cost' THEN 'Investing'
            WHEN LineName IN ('Borrowings', 'Share capital', 'Retained earnings') THEN 'Financing'
            ELSE 'Operating' END AS CF_Section,
       CASE WHEN LineName = 'PP&E - cost' THEN 2
            WHEN LineName IN ('Borrowings', 'Share capital', 'Retained earnings') THEN 3
            ELSE 1 END AS SectionOrder
FROM base;