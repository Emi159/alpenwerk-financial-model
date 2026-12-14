# alpenwerk-financial-model
Alpenwerk Group – Multi-Entity Financial Model &amp; Consolidation
Objective: reproduce the month-end and year-end reporting work of a corporate FP&A / group controlling team, starting from raw transactional data rather than prepared financial statements. I mapped ~363,000 general-ledger lines from a Microsoft Dynamics 365 Finance & Operations-style extract to a trial balance, built the income statement, balance sheet and indirect cash flow statement for each of three legal entities, and consolidated the group in CHF under IFRS (IAS 21 foreign-currency translation, intercompany eliminations, unrealised profit in inventory, currency translation adjustment). Every output is reconciled by automated integrity checks in Excel and an independent validation layer in SQL Server.
This repo consists of these files:
- Excel modelling file
- SQL data validaion 
