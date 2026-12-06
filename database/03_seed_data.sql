-- Demo data only. Run on a fresh local database.
-- Demo credentials: admin@example.com / Admin@123
-- user@example.com / User@123
USE ReadingAppDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM dbo.Users) OR EXISTS (SELECT 1 FROM dbo.Categories)
       OR EXISTS (SELECT 1 FROM dbo.Books) OR EXISTS (SELECT 1 FROM dbo.ReadingHistory)
        THROW 50001, 'Seed requires an empty database.', 1;

    INSERT dbo.Users (FullName, Email, PasswordHash, Role, IsActive) VALUES
    (N'Demo Admin', N'admin@example.com', N'$2b$10$/lW0CNqsoYRseiN4fGWFOeTPNH5uBicG86B8HFIT544DYKRWXJ3Uq', N'admin', 1),
    (N'Demo User', N'user@example.com', N'$2b$10$kdsCVXxmXv6Rh7FGvu13IeWEsq09jg0QYhbDsHINdicIrYdFNuVDK', N'user', 1);

    INSERT dbo.Categories (CategoryName, Description) VALUES
    (N'Tiểu thuyết', N'Danh mục mẫu'),
    (N'Khoa học', N'Danh mục mẫu'),
    (N'Kỹ năng sống', N'Danh mục mẫu');

    INSERT dbo.Books (Title, Author, Description, CategoryID, Language) VALUES
    (N'Chuyến hành trình đầu tiên', N'Demo Author', N'Tiểu thuyết mẫu.', (SELECT CategoryID FROM dbo.Categories WHERE CategoryName=N'Tiểu thuyết'), N'Tiếng Việt'),
    (N'Khám phá thế giới khoa học', N'Demo Author', N'Sách khoa học mẫu.', (SELECT CategoryID FROM dbo.Categories WHERE CategoryName=N'Khoa học'), N'Tiếng Việt'),
    (N'Thói quen đọc sách', N'Demo Author', N'Sách kỹ năng mẫu.', (SELECT CategoryID FROM dbo.Categories WHERE CategoryName=N'Kỹ năng sống'), N'Tiếng Việt');

    -- EPUB metadata remains NULL until sample files are installed/uploaded.
    DECLARE @UserID INT = (SELECT UserID FROM dbo.Users WHERE Email=N'user@example.com');
    INSERT dbo.ReadingHistory (UserID, BookID, LastReadPosition, ProgressPercent) VALUES
    (@UserID, (SELECT BookID FROM dbo.Books WHERE Title=N'Chuyến hành trình đầu tiên'), 0, 0),
    (@UserID, (SELECT BookID FROM dbo.Books WHERE Title=N'Khám phá thế giới khoa học'), 0, 0);
-- Link sample EPUB files to demo books
UPDATE dbo.Books
SET
    EpubStoragePath = N'uploads/sample-novel.epub',
    EpubOriginalName = N'sample-novel.epub',
    EpubSizeBytes = 2572
WHERE Title = N'Chuyến hành trình đầu tiên';

UPDATE dbo.Books
SET
    EpubStoragePath = N'uploads/sample-science.epub',
    EpubOriginalName = N'sample-science.epub',
    EpubSizeBytes = 2582
WHERE Title = N'Khám phá thế giới khoa học';

UPDATE dbo.Books
SET
    EpubStoragePath = N'uploads/sample-reading.epub',
    EpubOriginalName = N'sample-reading.epub',
    EpubSizeBytes = 2544
WHERE Title = N'Thói quen đọc sách';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
SELECT N'Users' AS TableName, COUNT(*) AS Total FROM dbo.Users
UNION ALL SELECT N'Categories', COUNT(*) FROM dbo.Categories
UNION ALL SELECT N'Books', COUNT(*) FROM dbo.Books
UNION ALL SELECT N'ReadingHistory', COUNT(*) FROM dbo.ReadingHistory;
GO
