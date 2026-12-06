USE master;
GO

CREATE DATABASE GestaoStands

ON PRIMARY
(
    NAME = GestaoStands_Primary,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Primary.mdf',
    SIZE = 32MB,
    FILEGROWTH = 10MB
),

FILEGROUP Dados
(
    NAME = GestaoStands_Dados,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Dados.ndf',
    SIZE = 32MB,
    FILEGROWTH = 15MB
),

FILEGROUP Indices
(
    NAME = GestaoStands_Indices,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Indices.ndf',
    SIZE = 16MB,
    FILEGROWTH = 10MB
)

LOG ON
(
    NAME = GestaoStands_Log,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Log.ldf',
    SIZE = 16MB,
    FILEGROWTH = 5MB
);
GO

ALTER DATABASE GestaoStands
MODIFY FILEGROUP Dados DEFAULT;
GO

USE GestaoStands;
GO