USE Alpenwerk_ERP_Extract;
GO
DECLARE @path NVARCHAR(400) = N'D:\PROJECTS CLAUDE\Finanical modelling workshop\Alpenwerk_ERP_Extract\';

--1. Drop existing tables (re-run)
DROP TABLE IF EXISTS dbo.GeneralJournalAccountEntry, dbo.BudgetRegisterEntry,
    dbo.CustSettlement, dbo.CustInvoiceTrans, dbo.CustInvoiceJour,
    dbo.VendSettlement, dbo.VendInvoiceTrans, dbo.VendInvoiceJour,
    dbo.AssetTable, dbo.Headcount, dbo.ExchangeRates,
    dbo.CustTable, dbo.VendTable, dbo.InventTable,
    dbo.Dim_CostCenter, dbo.Dim_ProductGroup, dbo.MainAccounts, dbo.LegalEntities;
-- 2. Master data 
CREATE TABLE dbo.LegalEntities (
    DataAreaId          VARCHAR(4)    NOT NULL PRIMARY KEY,
    Name                NVARCHAR(50)  NOT NULL,
    AccountingCurrency  CHAR(3)       NOT NULL,
    ReportingCurrency   CHAR(3)       NOT NULL,
    CountryRegionId     CHAR(2)       NOT NULL,
    City                NVARCHAR(50)  NOT NULL,
    Role                NVARCHAR(50)  NOT NULL,
    StatutoryTaxRate    DECIMAL(5,4)  NOT NULL,
    FiscalYearStart     VARCHAR(5)    NOT NULL
);
CREATE TABLE dbo.MainAccounts (
    MainAccountId          VARCHAR(10)   NOT NULL PRIMARY KEY,
    Name                   NVARCHAR(100) NOT NULL,
    Type                   VARCHAR(20)   NOT NULL,
    Category               VARCHAR(20)   NOT NULL,
    FinancialStatementLine NVARCHAR(60)  NOT NULL,
    NormalBalance          VARCHAR(6)    NOT NULL
);

CREATE TABLE dbo.Dim_CostCenter (
    DimensionValue  VARCHAR(10)  NOT NULL PRIMARY KEY,
    Description     NVARCHAR(50) NOT NULL
);

CREATE TABLE dbo.Dim_ProductGroup (
    DimensionValue  VARCHAR(10)  NOT NULL PRIMARY KEY,
    Description     NVARCHAR(50) NOT NULL
);

CREATE TABLE dbo.CustTable (
    CustAccount      VARCHAR(20)   NOT NULL,
    DataAreaId       VARCHAR(4)    NOT NULL,
    Name             NVARCHAR(100) NOT NULL,
    CustGroup        VARCHAR(10)   NOT NULL,
    Segment          NVARCHAR(30)  NOT NULL,
    City             NVARCHAR(50)  NOT NULL,
    CountryRegionId  CHAR(2)       NOT NULL,
    CurrencyCode     CHAR(3)       NOT NULL,
    PaymentTerms     VARCHAR(10)   NOT NULL,
    DiscountPct      DECIMAL(5,2)  NOT NULL,
    CreditLimit      DECIMAL(18,2) NOT NULL,
    CreatedDate      DATE          NOT NULL,
    CONSTRAINT PK_CustTable PRIMARY KEY (CustAccount, DataAreaId)
);

CREATE TABLE dbo.VendTable (
    VendAccount      VARCHAR(20)   NOT NULL,
    DataAreaId       VARCHAR(4)    NOT NULL,
    Name             NVARCHAR(100) NOT NULL,
    VendGroup        NVARCHAR(40)  NOT NULL,
    CountryRegionId  CHAR(2)       NOT NULL,
    CurrencyCode     CHAR(3)       NOT NULL,
    PaymentTerms     VARCHAR(10)   NOT NULL,
    CONSTRAINT PK_VendTable PRIMARY KEY (VendAccount, DataAreaId)
);

CREATE TABLE dbo.InventTable (
    ItemId             VARCHAR(20)   NOT NULL PRIMARY KEY,
    ItemName           NVARCHAR(100) NOT NULL,
    ProductGroup       VARCHAR(10)   NOT NULL,
    UnitId             VARCHAR(10)   NOT NULL,
    ListPriceCHF_2023  DECIMAL(18,2) NOT NULL,
    StdCostCHF_2023    DECIMAL(18,2) NOT NULL
);

/* ---------- 3. Reference / drivers ---------- */
CREATE TABLE dbo.ExchangeRates (
    [Date]        DATE          NOT NULL,
    FromCurrency  CHAR(3)       NOT NULL,
    ToCurrency    CHAR(3)       NOT NULL,
    Rate          DECIMAL(18,6) NOT NULL,
    CONSTRAINT PK_ExchangeRates PRIMARY KEY ([Date], FromCurrency, ToCurrency)
);

CREATE TABLE dbo.Headcount (
    DataAreaId       VARCHAR(4)    NOT NULL,
    Period           CHAR(7)       NOT NULL,   -- 'YYYY-MM'
    CostCenter       VARCHAR(10)   NOT NULL,
    CostCenterName   NVARCHAR(50)  NOT NULL,
    Headcount_FTE    DECIMAL(9,2)  NOT NULL,
    AvgMonthlyGross  DECIMAL(18,2) NOT NULL,
    CONSTRAINT PK_Headcount PRIMARY KEY (DataAreaId, Period, CostCenter)
);

CREATE TABLE dbo.AssetTable (
    AssetId             VARCHAR(20)   NOT NULL PRIMARY KEY,
    DataAreaId          VARCHAR(4)    NOT NULL,
    AssetGroup          VARCHAR(10)   NOT NULL,
    Name                NVARCHAR(100) NOT NULL,
    AcquisitionDate     DATE          NOT NULL,
    AcquisitionCost     DECIMAL(18,2) NOT NULL,
    UsefulLifeMonths    INT           NOT NULL,
    DepreciationMethod  VARCHAR(30)   NOT NULL,
    CostCenter          VARCHAR(10)   NOT NULL,
    VendorInvoiceId     VARCHAR(20)   NULL
);

/* ---------- 4. Sales subledger ---------- */
CREATE TABLE dbo.CustInvoiceJour (
    InvoiceId       VARCHAR(20)   NOT NULL PRIMARY KEY,
    DataAreaId      VARCHAR(4)    NOT NULL,
    InvoiceAccount  VARCHAR(20)   NOT NULL,
    InvoiceDate     DATE          NOT NULL,
    DueDate         DATE          NOT NULL,
    CurrencyCode    CHAR(3)       NOT NULL,
    InvoiceType     VARCHAR(20)   NOT NULL,
    RefInvoiceId    VARCHAR(20)   NULL,
    SalesId         VARCHAR(20)   NULL,
    NetAmount       DECIMAL(18,2) NOT NULL,
    TaxAmount       DECIMAL(18,2) NOT NULL,
    InvoiceAmount   DECIMAL(18,2) NOT NULL
);

CREATE TABLE dbo.CustInvoiceTrans (
    InvoiceId     VARCHAR(20)   NOT NULL,
    DataAreaId    VARCHAR(4)    NOT NULL,
    LineNum       INT           NOT NULL,
    ItemId        VARCHAR(20)   NOT NULL,
    ProductGroup  VARCHAR(10)   NOT NULL,
    Qty           DECIMAL(18,2) NOT NULL,
    SalesPrice    DECIMAL(18,2) NOT NULL,
    DiscPct       DECIMAL(5,2)  NOT NULL,
    LineAmount    DECIMAL(18,2) NOT NULL,
    TaxAmount     DECIMAL(18,2) NOT NULL,
    CostAmount    DECIMAL(18,2) NOT NULL,
    CostCenter    VARCHAR(10)   NOT NULL,
    CONSTRAINT PK_CustInvoiceTrans PRIMARY KEY (InvoiceId, LineNum)
);

CREATE TABLE dbo.CustSettlement (
    PaymentId     VARCHAR(20)   NOT NULL,
    DataAreaId    VARCHAR(4)    NOT NULL,
    CustAccount   VARCHAR(20)   NOT NULL,
    PaymentDate   DATE          NOT NULL,
    InvoiceId     VARCHAR(20)   NOT NULL,
    CurrencyCode  CHAR(3)       NOT NULL,
    Amount        DECIMAL(18,2) NOT NULL,
    PaymentType   VARCHAR(20)   NOT NULL
);

/* ---------- 5. Purchase subledger ---------- */
CREATE TABLE dbo.VendInvoiceJour (
    InvoiceId          VARCHAR(20)   NOT NULL PRIMARY KEY,
    DataAreaId         VARCHAR(4)    NOT NULL,
    VendAccount        VARCHAR(20)   NOT NULL,
    InvoiceDate        DATE          NOT NULL,
    DueDate            DATE          NOT NULL,
    CurrencyCode       CHAR(3)       NOT NULL,
    NetAmount          DECIMAL(18,2) NOT NULL,
    TaxAmount          DECIMAL(18,2) NOT NULL,
    InvoiceAmount      DECIMAL(18,2) NOT NULL,
    ExternalInvoiceId  VARCHAR(20)   NULL
);

CREATE TABLE dbo.VendInvoiceTrans (
    InvoiceId            VARCHAR(20)   NOT NULL,
    DataAreaId           VARCHAR(4)    NOT NULL,
    LineNum              INT           NOT NULL,
    ProcurementCategory  NVARCHAR(40)  NOT NULL,
    Description          NVARCHAR(100) NOT NULL,
    MainAccount          VARCHAR(10)   NOT NULL,
    CostCenter           VARCHAR(10)   NULL,
    LineAmount           DECIMAL(18,2) NOT NULL,
    TaxAmount            DECIMAL(18,2) NOT NULL,
    CONSTRAINT PK_VendInvoiceTrans PRIMARY KEY (InvoiceId, LineNum)
);

CREATE TABLE dbo.VendSettlement (
    PaymentId     VARCHAR(20)   NOT NULL,
    DataAreaId    VARCHAR(4)    NOT NULL,
    VendAccount   VARCHAR(20)   NOT NULL,
    PaymentDate   DATE          NOT NULL,
    InvoiceId     VARCHAR(20)   NOT NULL,
    CurrencyCode  CHAR(3)       NOT NULL,
    Amount        DECIMAL(18,2) NOT NULL,
    PaymentType   VARCHAR(20)   NOT NULL
);

/* ---------- 6. Budget and General Ledger ---------- */
CREATE TABLE dbo.BudgetRegisterEntry (
    BudgetModel               VARCHAR(20)   NOT NULL,
    DataAreaId                VARCHAR(4)    NOT NULL,
    FiscalYear                SMALLINT      NOT NULL,
    FiscalPeriod              TINYINT       NOT NULL,
    [Date]                    DATE          NOT NULL,
    MainAccount               VARCHAR(10)   NOT NULL,
    CostCenter                VARCHAR(10)   NOT NULL,
    ProductGroup              VARCHAR(10)   NULL,
    CurrencyCode              CHAR(3)       NOT NULL,
    AccountingCurrencyAmount  DECIMAL(18,2) NOT NULL
);

CREATE TABLE dbo.GeneralJournalAccountEntry (
    RecId                      BIGINT        NOT NULL PRIMARY KEY,
    DataAreaId                 VARCHAR(4)    NOT NULL,
    Voucher                    VARCHAR(30)   NOT NULL,
    AccountingDate             DATE          NOT NULL,
    FiscalYear                 SMALLINT      NOT NULL,
    FiscalPeriod               TINYINT       NOT NULL,
    PeriodCode                 VARCHAR(10)   NOT NULL,   -- Opening / Normal / Closing
    JournalCategory            VARCHAR(40)   NOT NULL,
    MainAccount                VARCHAR(10)   NOT NULL,
    CostCenter                 VARCHAR(10)   NULL,
    ProductGroup               VARCHAR(10)   NULL,
    LedgerDimension            VARCHAR(40)   NOT NULL,
    TransactionCurrencyCode    CHAR(3)       NOT NULL,
    TransactionCurrencyAmount  DECIMAL(19,2) NOT NULL,
    AccountingCurrencyAmount   DECIMAL(19,2) NOT NULL,   -- debit + / credit -
    ReportingCurrencyAmount    DECIMAL(19,2) NOT NULL,   -- CHF
    SourceDocument             VARCHAR(30)   NULL,
    CustVendAccount            VARCHAR(20)   NULL,
    [Text]                     NVARCHAR(200) NOT NULL,
    DebitCreditIndicator       VARCHAR(6)    NOT NULL
);

/* ---------- 7. Load every CSV with BULK INSERT ---------- */
DECLARE @tables TABLE (n INT IDENTITY, TableName SYSNAME);
INSERT @tables (TableName) VALUES
 ('LegalEntities'),('MainAccounts'),('Dim_CostCenter'),('Dim_ProductGroup'),
 ('CustTable'),('VendTable'),('InventTable'),('ExchangeRates'),('Headcount'),
 ('AssetTable'),('CustInvoiceJour'),('CustInvoiceTrans'),('CustSettlement'),
 ('VendInvoiceJour'),('VendInvoiceTrans'),('VendSettlement'),
 ('BudgetRegisterEntry'),('GeneralJournalAccountEntry');

DECLARE @i INT = 1, @t SYSNAME, @sql NVARCHAR(MAX);
WHILE @i <= (SELECT MAX(n) FROM @tables)
BEGIN
    SELECT @t = TableName FROM @tables WHERE n = @i;
    SET @sql = N'BULK INSERT dbo.' + QUOTENAME(@t) +
               N' FROM ''' + @path + @t + N'.csv''' +
               N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','',' +
               N' ROWTERMINATOR = ''0x0a'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);';
    EXEC sys.sp_executesql @sql;
    PRINT 'Loaded ' + @t;
    SET @i += 1;
END;
GO

/* ---------- 8. Check: row counts per table ---------- */
SELECT t.name AS TableName, SUM(p.rows) AS RowCnt
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
GROUP BY t.name
ORDER BY t.name;
