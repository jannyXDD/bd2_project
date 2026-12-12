/* --------------------
    PREPARACAO
-------------------- */
-- Antes de executar este ficheiro:
-- Criar manualmente a pasta C:\Backups\GestaoStands\
-- Garantir permissoes de escrita ao servico SQL Server.
-- Confirmar os caminhos fisicos utilizados no RESTORE.
-- Garantir que os jobs de backup estao desativados.

USE master;
GO

ALTER DATABASE GestaoStands
SET RECOVERY FULL;
GO

-- Confirmar o modelo de recuperacao

SELECT name, recovery_model_desc
FROM sys.databases
WHERE name = 'GestaoStands';
GO

USE GestaoStands;
GO

/* -------------------------------
    PROCEDURE sp_FazerBackup
-------------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_FazerBackup
    @Tipo VARCHAR(4),
    @Pasta NVARCHAR(260) = N'C:\Backups\GestaoStands\',
    @Ficheiro NVARCHAR(400) = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Carimbo VARCHAR(19);

    SET @Carimbo = FORMAT(GETDATE(), 'yyyyMMdd_HHmmss_fff');

    IF @Tipo IS NULL OR @Tipo NOT IN ('FULL', 'DIFF', 'LOG')
        THROW 52001, 'Tipo de backup invalido.', 1;

    SET @Ficheiro = CONCAT(
        @Pasta,
        'GestaoStands_',
        @Tipo,
        '_',
        @Carimbo,
        CASE
            WHEN @Tipo = 'LOG' THEN '.trn'
            ELSE '.bak'
        END
    );

    -- Backup completo

    IF @Tipo = 'FULL'
    BEGIN
        BACKUP DATABASE GestaoStands
        TO DISK = @Ficheiro
        WITH INIT, CHECKSUM, STATS = 10;
    END

    -- Backup diferencial

    IF @Tipo = 'DIFF'
    BEGIN
        BACKUP DATABASE GestaoStands
        TO DISK = @Ficheiro
        WITH DIFFERENTIAL, INIT, CHECKSUM, STATS = 10;
    END

    -- Backup do log de transacoes

    IF @Tipo = 'LOG'
    BEGIN
        BACKUP LOG GestaoStands
        TO DISK = @Ficheiro
        WITH INIT, CHECKSUM, STATS = 10;
    END

    -- Verificar o backup criado

    RESTORE VERIFYONLY
    FROM DISK = @Ficheiro
    WITH CHECKSUM;

    SELECT @Tipo AS Tipo,
           @Ficheiro AS Ficheiro,
           GETDATE() AS DataHora;
END
GO

/* ------------------------------------
    SIMULACAO DE FALHA E RECUPERACAO
-------------------------------------- */

USE GestaoStands;
GO

-- Verificar se ja existe uma base recuperada

IF DB_ID('GestaoStands_Rec') IS NOT NULL
    THROW 52002, 'A base GestaoStands_Rec ja existe.', 1;

-- Criar tabela para demonstracao

IF OBJECT_ID('dbo.DemoRecuperacao') IS NULL
BEGIN
    CREATE TABLE dbo.DemoRecuperacao
    (
        idMarca INT IDENTITY(1,1) PRIMARY KEY,
        Fase VARCHAR(60) NOT NULL,
        DataHora DATETIME NOT NULL DEFAULT GETDATE()
    ) ON Dados;
END

IF EXISTS (SELECT 1 FROM dbo.DemoRecuperacao)
    THROW 52003, 'A tabela de demonstracao ja possui dados.', 1;

DECLARE @Full NVARCHAR(400);
DECLARE @Diff NVARCHAR(400);
DECLARE @Log1 NVARCHAR(400);
DECLARE @Log2 NVARCHAR(400);
DECLARE @StopAt DATETIME;

BEGIN TRY

    -- 1. Backup completo

    EXEC dbo.sp_FazerBackup
        @Tipo = 'FULL',
        @Ficheiro = @Full OUTPUT;

    INSERT INTO dbo.DemoRecuperacao (Fase)
    VALUES ('A - Depois do FULL');


    -- 2. Backup diferencial

    EXEC dbo.sp_FazerBackup
        @Tipo = 'DIFF',
        @Ficheiro = @Diff OUTPUT;

    INSERT INTO dbo.DemoRecuperacao (Fase)
    VALUES ('B - Depois do DIFF');


    -- 3. Primeiro backup do log

    EXEC dbo.sp_FazerBackup
        @Tipo = 'LOG',
        @Ficheiro = @Log1 OUTPUT;

    INSERT INTO dbo.DemoRecuperacao (Fase)
    VALUES ('C - Depois do LOG 1');


    -- 4. Registar o momento anterior a falha

    INSERT INTO dbo.DemoRecuperacao (Fase)
    VALUES ('D - Antes da falha');

    SET @StopAt = DATEADD(SECOND, 1, GETDATE());

    SELECT *
    FROM dbo.DemoRecuperacao;

    WAITFOR DELAY '00:00:03';


    -- 5. Simular eliminacao acidental de dados
    -- Apenas na tabela de demonstracao

    DELETE FROM dbo.DemoRecuperacao;

    INSERT INTO dbo.DemoRecuperacao (Fase)
    VALUES ('E - Depois da falha');

    SELECT *
    FROM dbo.DemoRecuperacao;


    -- 6. Segundo backup do log

    EXEC dbo.sp_FazerBackup
        @Tipo = 'LOG',
        @Ficheiro = @Log2 OUTPUT;


    -- 7. Mostrar os backups utilizados

    SELECT @Full AS BackupFull,
           @Diff AS BackupDiferencial,
           @Log1 AS BackupLog1,
           @Log2 AS BackupLog2,
           @StopAt AS MomentoRecuperacao;


    -- 8. Restaurar o backup completo

    RESTORE DATABASE GestaoStands_Rec
    FROM DISK = @Full
    WITH NORECOVERY,

    MOVE 'GestaoStands_Primary'
    TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Primary.mdf',

    MOVE 'GestaoStands_Dados'
    TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Dados.ndf',

    MOVE 'GestaoStands_Indices'
    TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Indices.ndf',

    MOVE 'GestaoStands_Log'
    TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Log.ldf',

    STATS = 10;


    -- 9. Restaurar o backup diferencial

    RESTORE DATABASE GestaoStands_Rec
    FROM DISK = @Diff
    WITH NORECOVERY, STATS = 10;


    -- 10. Restaurar o primeiro backup do log

    RESTORE LOG GestaoStands_Rec
    FROM DISK = @Log1
    WITH NORECOVERY, STATS = 10;


    -- 11. Restaurar ate ao momento anterior a falha

    RESTORE LOG GestaoStands_Rec
    FROM DISK = @Log2
    WITH STOPAT = @StopAt,
         RECOVERY,
         STATS = 10;

END TRY
BEGIN CATCH
    THROW;
END CATCH;
GO

/* -------------------------------
    VERIFICACAO DA RECUPERACAO
--------------------------------- */

-- Dados da base original

SELECT *
FROM GestaoStands.dbo.DemoRecuperacao;


-- Dados da base recuperada

SELECT *
FROM GestaoStands_Rec.dbo.DemoRecuperacao;


-- Comparacao do numero de registos

SELECT
    (SELECT COUNT(*)
     FROM GestaoStands.dbo.DemoRecuperacao)
     AS RegistosOriginal,

    (SELECT COUNT(*)
     FROM GestaoStands_Rec.dbo.DemoRecuperacao)
     AS RegistosRecuperados;
GO


/* -------------------------------
    HISTORICO DOS BACKUPS
--------------------------------- */

SELECT database_name,
       CASE type
           WHEN 'D' THEN 'FULL'
           WHEN 'I' THEN 'DIFERENCIAL'
           WHEN 'L' THEN 'LOG'
       END AS TipoBackup,
       backup_start_date,
       backup_finish_date
FROM msdb..backupset
WHERE database_name = 'GestaoStands'
ORDER BY backup_finish_date DESC;
GO

/* ==========================================
   LIMPEZA PARA REPETIR A DEMONSTRACAO

   Executar manualmente apenas quando
   for necessario repetir a recuperacao.
========================================== */

-- USE master;
-- GO

-- IF DB_ID('GestaoStands_Rec') IS NOT NULL
-- BEGIN
--     ALTER DATABASE GestaoStands_Rec
--     SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
--
--     DROP DATABASE GestaoStands_Rec;
-- END
-- GO

-- USE GestaoStands;
-- GO

-- DELETE FROM dbo.DemoRecuperacao;
-- GO