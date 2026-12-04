---
paths:
  - "**/*.sql"
---

# SQL Server Style

Conventions for T-SQL stored procedures, tables, and deployment scripts.

## Rerunnable Scripts

Deployment scripts must be idempotent. Re-running a script must not fail or duplicate data.

- Procedures: `CREATE OR ALTER PROCEDURE`, not legacy existence-check wrappers
- Tables: `IF OBJECT_ID('dbo.Customer', 'U') IS NULL`
- Columns: `IF COL_LENGTH('dbo.Customer', 'Email') IS NULL`
- Indexes: `IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = '...' AND object_id = OBJECT_ID('...'))`
- Constraints: check `INFORMATION_SCHEMA.TABLE_CONSTRAINTS` or `sys.default_constraints`
- Seed data: `INSERT ... SELECT ... WHERE NOT EXISTS (...)`

If a table may already exist in production, put indexes and columns added later in their own guards outside the `CREATE TABLE` block. Otherwise a redeploy never applies them.

## Batches and GO

End each deployment batch with `GO`, but don't start a file with `GO`. Each `CREATE`/`ALTER` of a procedure, view, function, or trigger must be the first statement in its batch. Without a `GO` between them, the next `CREATE` is parsed as part of the previous object's body.

## Schema-Qualify Everything

Every object reference uses its schema (`dbo.Customer`, not `Customer`), including inside dynamic SQL.

## No SELECT *

Always use explicit column lists in `SELECT` and `INSERT`. With `SELECT *`, a schema change silently changes the result shape, and covering indexes can't be used.

## Stored Procedure Structure

```sql
CREATE OR ALTER PROCEDURE dbo.GetCustomer
    @CustomerID INT,
    @Status VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SELECT CustomerID, Name, Status
    FROM dbo.Customer
    WHERE CustomerID = @CustomerID;
END
GO
```

- Wrap the body in `BEGIN...END`
- `SET NOCOUNT ON` near the top
- Only give defaults to parameters that are truly optional
- Never use the `sp_` prefix; it's reserved for system procedures and triggers a lookup in `master`
- Keep procedures focused on one thing; avoid monolithic do-everything procedures

## Error Handling

Use `TRY/CATCH` or `SET XACT_ABORT ON`. Never swallow errors; re-raise with `THROW`.

```sql
BEGIN TRY
    -- logic
END TRY
BEGIN CATCH
    THROW;
END CATCH
```

Validate inputs before operating on them:

```sql
IF NOT EXISTS (SELECT 1 FROM dbo.Customer WHERE CustomerID = @CustomerID)
BEGIN
    DECLARE @ErrMsg NVARCHAR(512) = FORMATMESSAGE('CustomerID [%d] does not exist', @CustomerID);
    THROW 50001, @ErrMsg, 1;
END
```

## Temp Tables, Not Table Variables

Don't use table variables (`DECLARE @t TABLE`); their cardinality estimates are poor. Use temp tables with `DROP TABLE IF EXISTS`, and don't use `SELECT ... INTO`.

```sql
-- ❌
IF OBJECT_ID('tempdb..#Results') IS NOT NULL DROP TABLE #Results;
SELECT CustomerID, Name INTO #Results FROM dbo.Customer;

-- ✅
DROP TABLE IF EXISTS #Results;
CREATE TABLE #Results
(
    CustomerID INT NOT NULL,
    Name VARCHAR(100) NOT NULL
);

INSERT INTO #Results (CustomerID, Name)
SELECT CustomerID, Name
FROM dbo.Customer
WHERE Status = 'Active';

DROP TABLE IF EXISTS #Results;
```

When a complex query benefits from staging, break it into focused temp tables on purpose.

## Set-Based, No Cursors or RBAR

Cursors and row-by-row `WHILE` loops aren't allowed. Use set-based operations.

```sql
-- ❌
WHILE EXISTS (SELECT 1 FROM #ToProcess)
BEGIN
    SELECT TOP 1 @ID = ID FROM #ToProcess;
    DELETE FROM #ToProcess WHERE ID = @ID;
END

-- ✅
UPDATE t
SET Status = 'Processed'
FROM dbo.TargetTable t
INNER JOIN #ToProcess p ON t.ID = p.ID;
```

## SARGable Predicates

Don't wrap indexed columns in functions; it prevents index seeks.

```sql
-- ❌
WHERE ISNULL(Status, 'x') = 'Active'
WHERE YEAR(CreateDate) = 2024

-- ✅
WHERE Status = 'Active'
WHERE CreateDate >= '2024-01-01' AND CreateDate < '2025-01-01'
```

## Matching Datatypes

Parameter, variable, and join column types must match the column types exactly, including length and collation. A mismatch, such as an `NVARCHAR` parameter against a `VARCHAR` column, causes implicit conversions and scans.

## EXISTS Over IN

```sql
-- ❌
WHERE CustomerID IN (SELECT CustomerID FROM dbo.Orders)

-- ✅
WHERE EXISTS (SELECT 1 FROM dbo.Orders o WHERE o.CustomerID = c.CustomerID)
```

## Avoid These

- **`WITH (NOLOCK)`**: returns dirty, missing, or duplicate rows. Don't use it unless it's explicitly justified.
- **Unbounded queries**: use selective `WHERE` or `TOP` against large tables.
- **Dynamic SQL**: avoid it. When it's needed, use `sys.sp_executesql` with parameters and never concatenate input.
- **`MERGE` without `HOLDLOCK`/`SERIALIZABLE`**: under concurrency it can miss or duplicate rows. Don't put an `OUTPUT` clause on a `MERGE`; it has known engine bugs.
- **Mixed `GETDATE()` / `GETUTCDATE()`**: stay consistent with the surrounding code.

```sql
DECLARE @sql NVARCHAR(MAX) = N'SELECT Name FROM dbo.Customer WHERE CustomerID = @ID;';
EXEC sys.sp_executesql @sql, N'@ID INT', @ID = @ID;
```

## Table Design

- Every table has a clustered index (no heaps)
- Choose the clustered index from real `JOIN`/`WHERE`/`ORDER BY` patterns. Don't automatically cluster on an identity column nobody queries by.
- Mark every column `NULL` or `NOT NULL` explicitly. Prefer `NOT NULL`, with a default constraint where it makes sense.
- Size string columns properly; avoid `VARCHAR(MAX)` and oversized lengths
- Use `NVARCHAR` when values are consumed by `OPENJSON`
- Include audit columns (`CreatedDate`, `CreatedBy`, `ModifiedDate`, `ModifiedBy`)
- Consider surrogate keys plus a unique constraint over business-key primary keys if row versions may be needed
- For multi-column indexes, lead with the column that is most selective and most often filtered
- Keep indexes aligned to real workload; avoid redundant or overlapping indexes
- History and append-only tables need a retention or purge path

### Lookup Tables Over Free-Text Enums

Store categorical columns (`status`, `type`, `kind`) as a key to a small seeded lookup table with an enforced foreign key. Don't use free-text `VARCHAR` values or a `CHECK` constraint.

## Name Every Constraint and Index

Never rely on auto-generated names; they differ between databases and create schema-diff noise.

| Type | Pattern | Example |
|------|---------|---------|
| Primary key (clustered) | `pkc_<Table>` | `pkc_Customer` |
| Primary key (nonclustered) | `pk_<Table>` | `pk_Customer` |
| Unique index (clustered) | `ixuc_<Table>_<Fields>` | `ixuc_TokenType_ShortName` |
| Unique index (nonclustered) | `ixu_<Table>_<Fields>` | `ixu_Customer_Email` |
| Index (clustered) | `ixc_<Table>_<Fields>` | `ixc_Order_Date` |
| Index (nonclustered) | `ix_<Table>_<Fields>` | `ix_Order_CustomerID` |
| Foreign key | `fk_<Table>_<RefTable>` | `fk_Order_Customer` |
| Check constraint | `ck_<Table>_<Description>` | `ck_Order_PositiveAmount` |
| Default constraint | `df_<Table>_<Column>` | `df_Customer_Enabled` |

```sql
IF OBJECT_ID('dbo.Customer', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Customer
    (
        CustomerID INT NOT NULL IDENTITY(1, 1)
            CONSTRAINT pkc_Customer PRIMARY KEY CLUSTERED (CustomerID),
        Name VARCHAR(100) NOT NULL,
        Enabled BIT NOT NULL
            CONSTRAINT df_Customer_Enabled DEFAULT (1),
        CreatedDate DATETIME2 NOT NULL
            CONSTRAINT df_Customer_CreatedDate DEFAULT (SYSDATETIME())
    );
END
GO
```

## Execution Plans

After writing a procedure or adding indexes, ask the user for the actual execution plan of representative queries. Look for table scans, key lookups, implicit conversion warnings, missing index hints, and large gaps between estimated and actual rows.
