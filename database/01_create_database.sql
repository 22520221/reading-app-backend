-- Requires SQL Server 2022 or later. Run in SSMS or sqlcmd.
USE [master];
GO
IF DB_ID(N'ReadingAppDB') IS NULL
BEGIN
    CREATE DATABASE [ReadingAppDB] COLLATE SQL_Latin1_General_CP1_CI_AS;
    ALTER DATABASE [ReadingAppDB] SET COMPATIBILITY_LEVEL = 160;
END;
GO
SELECT name, collation_name, compatibility_level
FROM sys.databases WHERE name = N'ReadingAppDB';
GO
