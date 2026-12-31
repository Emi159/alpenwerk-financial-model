# Alpenwerk Financial Model

**Alpenwerk Group – Multi-Entity Financial Statements, Consolidation & SQL Data Validation**

Building the income statement, balance sheet and cash flow statement **from scratch in SQL Server**, starting from ~363,000 raw general-ledger lines of an ERP extract, and proving every number with an automated validation framework.

---

## Table of contents
1. [Objective](#1-objective)
2. [Business context](#2-business-context)
3. [Data](#3-data)
4. [Architecture](#4-architecture)
5. [Repository contents](#5-repository-contents)
6. [How to run](#6-how-to-run)
7. [How the financial statements are built](#7-how-the-financial-statements-are-built)
8. [Data validation framework](#8-data-validation-framework)
9. [Results](#9-results)
10. [Issues found and fixed](#10-issues-found-and-fixed)
11. [Excel model and group consolidation](#11-excel-model-and-group-consolidation)
12. [Skills demonstrated](#12-skills-demonstrated)
13. [Roadmap](#13-roadmap)

---

## 1. Objective

Reproduce the month-end and year-end reporting work of a corporate **FP&A / group controlling** team, starting from **raw transactional data** rather than prepared financial statements:

- map ~363,000 general-ledger lines from a Dynamics 365 F&O-style extract to a **trial balance**;
- build the **income statement (IS)**, **balance sheet (BS)** and **indirect cash flow statement (CF)** for each of three legal entities, in local currency, entirely in SQL;
- validate the source data and every statement with **automated, independent checks**, each returning PASS / FAIL;
- consolidate the group in CHF under IFRS in a companion Excel model (IAS 21 translation, intercompany eliminations, unrealised profit in inventory, currency translation adjustment).

The guiding principle: **no number is trusted until a check proves it.**

---

## 2. Business context

Alpenwerk Group designs and manufactures outdoor equipment – climbing gear, hiking footwear, apparel, camping equipment and accessories – and sells to specialty stores, retail chains, online platforms and wholesalers.

| Entity | Company | Currency | Role |
|---|---|---|---|
| CH01 | Alpenwerk SA, Lausanne (parent) | CHF | Manufacturer and HQ; sells in Switzerland and to the subsidiaries at standard cost + 10% |
| DE01 | Alpenwerk GmbH, Munich | EUR | Distributor for Germany |
| US01 | Alpenwerk Inc., Denver | USD | Distributor for the US |

**Periods:** opening balance 1 Jan 2023, actuals FY2023, FY2024, FY2025 and YTD September 2026 (fiscal year = calendar year).

---

## 3. Data

ERP extract, using D365 F&O table and column names.

| Table | Content | Volume |
|---|---|---|
| `GeneralJournalAccountEntry` | General ledger: voucher, account, dimensions, transaction / accounting / reporting currency amounts, period code (Opening / Normal / Closing) | ≈ 363,000 lines |
| `MainAccounts` | Chart of accounts with type, category and financial statement line | 53 accounts |
| `LegalEntities` | Company master data | 3 entities |
| `CustInvoiceJour`, `CustSettlement` | Customer invoices, credit notes, payments, refunds, write-offs | ≈ 28,000 invoices |
| `VendInvoiceJour`, `VendSettlement` | Vendor invoices and payments, incl. intercompany | ≈ 2,400 invoices |
| `AssetTable` | Fixed-asset register | ≈ 160 assets |
| `ExchangeRates` | Daily EUR/CHF and USD/CHF rates | business days Dec 2022 – Sep 2026 |

---

## 4. Architecture

```mermaid
flowchart LR
    A[ERP CSV extract] --> B[(SQL Server tables)]
    B --> P[dbo.Periods]
    B --> M[vw_AccountMapping]
    B --> T[vw_TB<br/>trial balance]
    P --> T
    T --> IS[vw_IS<br/>income statement]
    T --> BS[vw_BS<br/>balance sheet]
    T --> CF[vw_CF<br/>cash flow]
    M --> IS
    M --> BS
    M --> CF
    B --> V1[Checks A<br/>source data]
    T --> V2[Checks B<br/>trial balance]
    IS --> V3[Checks C<br/>statements]
    BS --> V3
    CF --> V3
    V1 --> R[Validation report<br/>PASS / FAIL]
    V2 --> R
    V3 --> R
```

Design choices:
- **One source of truth.** Every statement is a view on the same trial balance view; nothing is copied or typed by hand.
- **Views, not tables.** Reload the ledger and every statement and check updates automatically.
- **Raw base, presentation on top.** `vw_TB` keeps complete, unfiltered balances for all accounts; filters, sign flips and subtotals happen in the statement views.

---

## 5. Repository contents

| File | Purpose |
|---|---|
| `Load tables to database.sql` | Creates the tables and loads the ERP CSV files (account codes stored as text, amounts as `decimal`, dates as `date`) |
| `Period Table.sql` | Creates `dbo.Periods`: one row per reporting period with start date, end date and sort order (Open, FY23, FY24, FY25, YTD26) |
| `Trial balance view.sql` | Creates `dbo.vw_TB`: every entity × account × period with **period activity** and **end balance** |
| `AccountMapping.sql` | Creates `dbo.vw_AccountMapping`: maps each account to its IS / BS line, presentation sign, cash flow line and section |
| `IS.sql` | Creates `dbo.vw_IS`: income statement lines and subtotals (gross profit, EBITDA, EBIT, profit before tax, net income) |
| `BS.sql` | Creates `dbo.vw_BS`: balance sheet by section, including current year earnings and section totals |
| `CF.sql` | Creates `dbo.vw_CF`: indirect cash flow statement (operating, investing, financing) |
| `ERP data validation.sql` | The validation framework: checks A1–A8 (source data), B1–B3 (trial balance) and C0–C6 (statements), plus the combined report |

---

## 6. How to run

Requirements: SQL Server (Express is enough) and SQL Server Management Studio.

1. Create a database, e.g. `Alpenwerk_ERP_Extract`.
2. Run the scripts **in this order** (each view depends on the ones before it):

   | Step | Script | Creates |
   |---|---|---|
   | 1 | `Load tables to database.sql` | ERP tables |
   | 2 | `Period Table.sql` | `dbo.Periods` |
   | 3 | `Trial balance view.sql` | `dbo.vw_TB` |
   | 4 | `AccountMapping.sql` | `dbo.vw_AccountMapping` |
   | 5 | `IS.sql`, `BS.sql`, `CF.sql` | `dbo.vw_IS`, `dbo.vw_BS`, `dbo.vw_CF` |
   | 6 | `ERP data validation.sql` | check views and the validation report |

3. Run the validation report:
   ```sql
   SELECT * FROM dbo.chk_C_all ORDER BY check_id;
   ```
4. Display a statement, e.g. the income statement of DE01:
   ```sql
   SELECT LineName,
          SUM(CASE WHEN Period = 'FY23'  THEN Amount END) AS FY23,
          SUM(CASE WHEN Period = 'FY24'  THEN Amount END) AS FY24,
          SUM(CASE WHEN Period = 'FY25'  THEN Amount END) AS FY25,
          SUM(CASE WHEN Period = 'YTD26' THEN Amount END) AS YTD26
   FROM dbo.vw_IS
   WHERE DataAreaId = 'DE01'
   GROUP BY LineOrder, LineName
   ORDER BY LineOrder;
   ```

Recommended index for performance:
```sql
CREATE INDEX ix_gl_tb ON dbo.GeneralJournalAccountEntry (DataAreaId, MainAccount, AccountingDate)
    INCLUDE (AccountingCurrencyAmount, PeriodCode);
```

---

## 7. How the financial statements are built

### 7.1 Trial balance – `vw_TB`

The trial balance answers two different questions, so it has two columns:

| Column | Question | Logic |
|---|---|---|
| `Activity` | What happened **during** the period? (feeds the IS) | P&L accounts only, postings from start to end date, **closing entries excluded** |
| `Balance` | What is the balance **at the end** of the period? (feeds the BS) | All accounts, everything posted up to the end date |

```sql
WITH grid AS (                                  -- every entity x account x period: 3 x 53 x 5 = 795 rows
    SELECT le.DataAreaId, mc.MainAccountId AS MainAccount, mc.Name, mc.Type,
           p.Period, p.StartDate, p.EndDate, p.SortOrder
    FROM dbo.LegalEntities le
    CROSS JOIN dbo.MainAccounts mc
    CROSS JOIN dbo.Periods p
)
SELECT g.*,
       COALESCE(SUM(CASE WHEN g.Type = 'Profit and loss' AND g.StartDate IS NOT NULL
                          AND gl.AccountingDate >= g.StartDate AND gl.PeriodCode <> 'Closing'
                         THEN gl.AccountingCurrencyAmount END), 0) AS Activity,
       COALESCE(SUM(gl.AccountingCurrencyAmount), 0)              AS Balance
FROM grid g
LEFT JOIN dbo.GeneralJournalAccountEntry gl
       ON gl.DataAreaId = g.DataAreaId AND gl.MainAccount = g.MainAccount
      AND gl.AccountingDate <= g.EndDate        -- range join: cumulative balance
GROUP BY ...
```

Key points:
- **`CROSS JOIN` grid:** every account appears in every period, even without postings, like the fixed rows of a spreadsheet trial balance.
- **Closing entries:** on 31 December the ERP reverses every P&L account into retained earnings. Including them would make every full-year income statement show zero profit, so `Activity` excludes them; `Balance` keeps them.
- **P&L balances are kept on purpose:** before the year-end close (YTD Sep-26) the profit still sits in the P&L accounts. The balance sheet's *current year earnings* line and the cash flow's dividend calculation depend on it.

### 7.2 Account mapping – `vw_AccountMapping`

Derived from the chart of accounts (no manual table to maintain):
- statement line and presentation order (PP&E split into **cost** and **accumulated depreciation** for the cash flow);
- presentation sign: assets as stored, liabilities / equity / P&L multiplied by −1;
- cash flow line and section (operating, investing, financing).

### 7.3 Income statement – `vw_IS`

- Line amount = −Σ `Activity` (revenue positive, costs negative).
- **Subtotals are running totals** of the lines above them, built with a window function:

```sql
SUM(Amount) OVER (PARTITION BY DataAreaId, Period ORDER BY LineOrder
                  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS RunningTotal
```

| Subtotal | = running total after |
|---|---|
| Gross profit | Revenue + cost of goods sold |
| EBITDA | all operating lines |
| EBIT | depreciation |
| Profit before tax | financial result |
| Net income | income tax |

### 7.4 Balance sheet – `vw_BS`

- Line amount = presentation sign × Σ `Balance`.
- **Current year earnings** = −Σ P&L balances: 0 at every 31 December (after the close), the YTD profit at 30 September 2026.
- Section totals for assets, liabilities and equity.

### 7.5 Cash flow statement (indirect method) – `vw_CF`

Every line is derived from balance-sheet movements:

| Line | Source |
|---|---|
| Net income | −Σ P&L `Activity` |
| Depreciation (add-back) | −change in accumulated depreciation |
| Working-capital changes | −change in each receivable, inventory, payable, accrual, tax account |
| Capex (investing) | −change in PP&E at cost |
| Change in borrowings / share capital (financing) | −change in the account |
| Dividends paid (financing) | −change in (retained earnings + current year earnings) − net income |

One sign rule covers every balance-sheet account: **cash effect = −(change in ledger balance)**. An asset increase uses cash, a liability increase provides it.

The change is computed **per account** with `LAG`, then summed per cash flow line:

```sql
t.Balance - LAG(t.Balance) OVER (PARTITION BY t.DataAreaId, t.MainAccount
                                 ORDER BY t.SortOrder) AS Change
```

---

## 8. Data validation framework

Every check returns **one row in the same format**, so all checks stack into one report:

| check_id | check_name | items_tested | items_failing | result |
|---|---|---|---|---|

Design rules:
- **Count failures, never hard-code expected row counts.**
- **Tolerance instead of `= 0`** (`ABS(difference) < 0.005`) to absorb decimal rounding.
- **"0 items tested" is a failure**, not a pass – a misspelled filter returns no rows and no error.
- **Every check was proven by breaking a copy of the data on purpose** and confirming it fails.

### A. Source data (raw ledger)

| Check | Rule | Why it matters |
|---|---|---|
| A1 | Every voucher balances (accounting currency) | Double entry; an unbalanced voucher means an incomplete or corrupted extract |
| A2 | Every voucher balances in CHF; CH01 reporting = accounting amount | The ERP's currency conversion lost nothing |
| A3 | Dates valid, in range, consistent with fiscal year / period | Text dates silently break every period filter |
| A4 | Every GL account exists in the chart of accounts; account IDs unique | Unmapped accounts drop out of the statements; duplicates double-count |
| A5 | Entity codes valid, clean, and every entity has data | A typo or trailing space makes a company's amounts disappear |
| A6 | Opening balances isolated on 1 Jan 2023, balance-sheet accounts only | A normal posting on that date would distort the starting position and the FY23 cash flow |
| A7 | Customer subledger (invoices − settlements) = GL receivables 130100 | The control account must be backed by real open invoices |
| A8 | End-of-day cash balance never negative, per company | No overdraft facility exists; a negative balance signals missing receipts |

### B. Trial balance

| Check | Rule | Why it matters |
|---|---|---|
| B1 | Trial balance sums to zero for every entity and period (15 balances); voucher lines share one date | Debits = credits at every cut-off |
| B2 | P&L activity excluding closing ≠ 0 and including closing = 0, per full year | Proves closing entries exist and are correctly excluded |
| B3 | Balance-sheet accounts have zero activity | Only income and expenses may reach the income statement |

### C. Financial statements

| Check | Rule | Why it matters |
|---|---|---|
| C0 | Every account mapped to a statement line | An unmapped account silently drops out of every statement |
| C1 | Balance sheet balances (15 entity-periods) | Assets = liabilities + equity |
| C2 | Current year earnings = 0 at year-ends, = YTD net income at Sep-26 | Links the balance sheet to the income statement before the close |
| C3 | Net cash flow = change in cash (12 entity-periods) | The cash flow statement is complete and correctly signed |
| C4 | Depreciation on the IS = add-back in the CF | Ties the P&L to the fixed-asset accounts |
| C5 | Capex = additions in the fixed-asset register | Independent source: asset register vs ledger |
| C6 | Dividends in the CF = dividend postings on retained earnings | Independent source: raw ledger postings vs derived figure |

---

## 9. Results

### Validation report

| check_id | check_name | items_tested | items_failing | result |
|---|---|---|---|---|
| C0 | Every account mapped to a statement line | 53 | 0 | PASS |
| C1 | Balance sheet balances | 15 | 0 | PASS |
| C2 | Current year earnings correct | 12 | 0 | PASS |
| C3 | Cash flow ties to change in cash | 12 | 0 | PASS |
| C4 | Depreciation = change in accumulated depreciation | 12 | 0 | PASS |
| C5 | Capex = fixed-asset register additions | 12 | 0 | PASS |
| C6 | Dividends = 281000 dividend postings | 12 | 0 | PASS |

All source-data (A1–A8) and trial-balance (B1–B3) checks pass as well.

### Net income by entity (local currency)

| Entity | FY2023 | FY2024 | FY2025 | YTD Sep-26 |
|---|---:|---:|---:|---:|
| CH01 (CHF) | 1,403,885 | 1,845,859 | 1,340,965 | 5,492,233 |
| DE01 (EUR) | 813,518 | 1,012,360 | 783,119 | 1,680,727 |
| US01 (USD) | 666,036 | 314,967 | 622,293 | 796,822 |

### Example: CH01 cash flow statement, FY2025 (CHF)

| Line | Amount |
|---|---:|
| Net income | 1,340,965 |
| Depreciation | 1,909,991 |
| Change in working capital | 964,291 |
| **Operating cash flow** | **4,215,247** |
| Capex | (1,224,595) |
| **Investing cash flow** | **(1,224,595)** |
| Repayment of borrowings | (1,000,000) |
| Dividends paid | (738,344) |
| **Financing cash flow** | **(1,738,344)** |
| **Net change in cash** | **1,252,308** |

The net change equals the movement of the bank account in the ledger (check C3).

---

## 10. Issues found and fixed

The checks caught real errors during development – which is exactly what they are for:

| Symptom | Root cause | Fix | Caught by |
|---|---|---|---|
| Wrong depreciation, inventories and other payables in the cash flow; single-account lines correct | `LAG` partitioned by statement line instead of account, so it compared balances of *different* accounts | `PARTITION BY DataAreaId, MainAccount`, then sum per line | Comparison with independent figures, C3 |
| Cash flow off by exactly the YTD net income in Sep-26 only; full years correct | P&L balances excluded from the trial balance, so the unclosed profit was missing from the dividend calculation | Keep `Balance` for **all** accounts in `vw_TB` | C3 (open period only) |
| A check returned 0 items tested and NULL failures | Typo in a statement line name used as a filter | Consistent line names; checks now report `FAIL - no data tested` | C2 |
| Full-year net income showed as zero | Closing entries included in P&L activity | Filter `PeriodCode <> 'Closing'` | B2 |

Lesson: a check that passes for closed years can still fail in the open period – **always test every period, including the one not yet closed**.

---

## 11. Excel model and group consolidation

A companion Excel model takes the same ledger to **consolidated group statements in CHF**:
- subsidiaries translated under IAS 21 (balance sheet at closing rate, P&L and cash flows at average rate, equity at historical rate);
- eliminations: revaluation of the intercompany receivable, intercompany balances, intercompany sales, unrealised profit in inventory (10/110 of the subsidiaries' stock);
- group retained-earnings roll-forward and currency translation adjustment (CTA), proven per subsidiary;
- consolidated cash flow with a separate *effect of exchange rates on cash* line.

**Group key figures (CHF thousands):**

| | FY2023 | FY2024 | FY2025 | YTD Sep-26 |
|---|---:|---:|---:|---:|
| Revenue (third parties) | 74,347 | 78,483 | 80,852 | 73,049 |
| EBITDA | 6,208 | 6,545 | 5,891 | 11,339 |
| Net income | 2,795 | 3,122 | 2,608 | 7,673 |
| Operating cash flow | 3,652 | 5,365 | 5,958 | 6,989 |
| CTA | (398) | (357) | (925) | (1,101) |

---

## 12. Skills demonstrated

| Area | Detail |
|---|---|
| Accounting | Double entry, ERP data model (ledger, subledger, vouchers, opening and closing entries), three-statement integration, indirect cash flow |
| SQL (SQL Server) | CTEs, views, `CROSS JOIN` grids, range joins, anti-joins, `FULL OUTER JOIN` reconciliation, window functions (`SUM() OVER`, `LAG`, `ROW_NUMBER`), conditional aggregation |
| Data quality | Reconciliation design, control totals, subledger-to-GL tie-outs, regression testing by deliberate data corruption |
| Consolidation (Excel) | IAS 21 translation and CTA, intercompany revaluation and eliminations, unrealised profit in inventory, equity roll-forward, IAS 7 FX effect on cash |

---

## 13. Roadmap

- [x] Trial balance, IS, BS and CF per entity in SQL
- [x] Source-data, trial-balance and statement validation (A1–C6)
- [x] Group consolidation in Excel (IAS 21, eliminations, CTA)
- [ ] Consolidation in SQL (translation and eliminations as views)
- [ ] Driver-based three-statement forecast Q4 2026 – FY2028
- [ ] Budget vs actual with price / volume / mix analysis
- [ ] Scenario and Monte Carlo analysis of FX and volume risk

---

**Author:** [Your name] · [LinkedIn](https://www.linkedin.com/) · [Portfolio](https://example.com)
