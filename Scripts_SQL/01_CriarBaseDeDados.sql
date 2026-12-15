USE master;
GO
-- Criacao da base de dados GestaoStands
CREATE DATABASE GestaoStands

-- Ficheiro principal da base de dados
ON PRIMARY
(
    NAME = GestaoStands_Primary,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Primary.mdf',
    SIZE = 32MB,
    FILEGROWTH = 10MB
),

-- Filegroup destinado aos dados
FILEGROUP Dados
(
    NAME = GestaoStands_Dados,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Dados.ndf',
    SIZE = 32MB,
    FILEGROWTH = 15MB
),

-- Filegroup destinado aos indices
FILEGROUP Indices
(
    NAME = GestaoStands_Indices,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Indices.ndf',
    SIZE = 16MB,
    FILEGROWTH = 10MB
)

-- Ficheiro de log de transacoes
LOG ON
(
    NAME = GestaoStands_Log,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Log.ldf',
    SIZE = 16MB,
    FILEGROWTH = 5MB
);
GO

-- Definir Dados como filegroup predefinido
ALTER DATABASE GestaoStands
MODIFY FILEGROUP Dados DEFAULT;
GO

USE GestaoStands;
GO