CREATE TABLE dbo.Periods (
    Period     varchar(5) NOT NULL PRIMARY KEY,
    StartDate  date       NULL,        
    EndDate    date       NOT NULL,
    SortOrder  int        NOT NULL
);

INSERT INTO dbo.Periods VALUES
    ('Open',  NULL,         '2023-01-01', 0),
    ('FY23',  '2023-01-01', '2023-12-31', 1),
    ('FY24',  '2024-01-01', '2024-12-31', 2),
    ('FY25',  '2025-01-01', '2025-12-31', 3),
    ('YTD26', '2026-01-01', '2026-09-30', 4);