-- Run after 01_create_database.sql, on a fresh database only.
USE [ReadingAppDB];
GO
SET XACT_ABORT ON;
SET NOCOUNT ON;
IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
    THROW 50001, 'Expected an empty database. No tables were changed.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE database_id = DB_ID()
    AND collation_name = N'SQL_Latin1_General_CP1_CI_AS' AND compatibility_level = 160)
    THROW 50002, 'Unexpected database collation or compatibility level.', 1;
BEGIN TRY
    BEGIN TRANSACTION;
    CREATE TABLE dbo.Categories (
        CategoryID INT IDENTITY(1,1) NOT NULL,
        CategoryName NVARCHAR(100) NOT NULL,
        Description NVARCHAR(500) NULL,
        CreatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_Categories_CreatedAt DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_Categories PRIMARY KEY CLUSTERED (CategoryID),
        CONSTRAINT UQ_Categories_CategoryName UNIQUE NONCLUSTERED (CategoryName)
    );
    CREATE TABLE dbo.Users (
        UserID INT IDENTITY(1,1) NOT NULL,
        FullName NVARCHAR(150) NOT NULL,
        Email NVARCHAR(255) NOT NULL,
        PasswordHash NVARCHAR(255) NOT NULL,
        Role NVARCHAR(20) NOT NULL CONSTRAINT DF_Users_Role DEFAULT (N'user'),
        IsActive BIT NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1),
        CreatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT (SYSDATETIME()),
        UpdatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_Users_UpdatedAt DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_Users PRIMARY KEY CLUSTERED (UserID),
        CONSTRAINT UQ_Users_Email UNIQUE NONCLUSTERED (Email),
        CONSTRAINT CK_Users_Role CHECK (Role = N'user' OR Role = N'admin')
    );
    CREATE TABLE dbo.Books (
        BookID INT IDENTITY(1,1) NOT NULL,
        Title NVARCHAR(250) NOT NULL,
        Author NVARCHAR(200) NULL,
        Description NVARCHAR(MAX) NULL,
        CategoryID INT NULL,
        Language NVARCHAR(10) NULL,
        EpubStoragePath NVARCHAR(500) NULL,
        EpubOriginalName NVARCHAR(255) NULL,
        EpubSizeBytes BIGINT NULL,
        CoverImagePath NVARCHAR(500) NULL,
        CreatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_Books_CreatedAt DEFAULT (SYSDATETIME()),
        UpdatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_Books_UpdatedAt DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_Books PRIMARY KEY CLUSTERED (BookID),
        CONSTRAINT FK_Books_Categories FOREIGN KEY (CategoryID) REFERENCES dbo.Categories(CategoryID) ON DELETE SET NULL ON UPDATE NO ACTION,
        CONSTRAINT CK_Books_EpubSize CHECK (EpubSizeBytes IS NULL OR EpubSizeBytes >= 0)
    );
    CREATE TABLE dbo.ReadingHistory (
        HistoryID INT IDENTITY(1,1) NOT NULL,
        UserID INT NOT NULL,
        BookID INT NOT NULL,
        LastReadPosition BIGINT NOT NULL CONSTRAINT DF_ReadingHistory_Position DEFAULT (0),
        ProgressPercent DECIMAL(5,2) NOT NULL CONSTRAINT DF_ReadingHistory_Progress DEFAULT (0),
        LastReadAt DATETIME2(7) NOT NULL CONSTRAINT DF_ReadingHistory_LastReadAt DEFAULT (SYSDATETIME()),
        CreatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_ReadingHistory_CreatedAt DEFAULT (SYSDATETIME()),
        UpdatedAt DATETIME2(7) NOT NULL CONSTRAINT DF_ReadingHistory_UpdatedAt DEFAULT (SYSDATETIME()),
        CONSTRAINT PK_ReadingHistory PRIMARY KEY CLUSTERED (HistoryID),
        CONSTRAINT UQ_ReadingHistory_User_Book UNIQUE NONCLUSTERED (UserID, BookID),
        CONSTRAINT FK_ReadingHistory_Books FOREIGN KEY (BookID) REFERENCES dbo.Books(BookID) ON DELETE CASCADE ON UPDATE NO ACTION,
        CONSTRAINT FK_ReadingHistory_Users FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID) ON DELETE CASCADE ON UPDATE NO ACTION,
        CONSTRAINT CK_ReadingHistory_Position CHECK (LastReadPosition >= 0),
        CONSTRAINT CK_ReadingHistory_Progress CHECK (ProgressPercent >= 0 AND ProgressPercent <= 100)
    );
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
