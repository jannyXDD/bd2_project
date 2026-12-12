/* --------------------
    PREPARACAO
   -------------------- */
USE master;
GO

EXEC master.sys.xp_create_subdir N'C:\Backups\GestaoStands';
GO

ALTER DATABASE GestaoStands SET RECOVERY FULL;
GO

-- confirmar
SELECT name, recovery_model_desc FROM sys.databases WHERE name = 'GestaoStands';
GO

USE GestaoStands;
GO


/* -------------------------------
    PROCEDURE sp_FazerBackup
   ------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_FazerBackup
    @Tipo  VARCHAR(4),
    @Pasta NVARCHAR(260) = N'C:\Backups\GestaoStands\'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Carimbo VARCHAR(15) = FORMAT(GETDATE(), 'yyyyMMdd_HHmmss');
    DECLARE @Ficheiro NVARCHAR(400), @Nome NVARCHAR(128);

    IF @Tipo NOT IN ('FULL', 'DIFF', 'LOG')
        THROW 52001, 'Tipo de backup invalido: use FULL, DIFF ou LOG.', 1;

    SET @Ficheiro = CONCAT(@Pasta, N'GestaoStands_', @Tipo, N'_', @Carimbo,
                           CASE WHEN @Tipo = 'LOG' THEN N'.trn' ELSE N'.bak' END);
    SET @Nome = CONCAT(N'GestaoStands-', @Tipo, N'-', @Carimbo);

    IF @Tipo = 'FULL'
        BACKUP DATABASE GestaoStands TO DISK = @Ficheiro
        WITH CHECKSUM, INIT, NAME = @Nome, STATS = 25;

    IF @Tipo = 'DIFF'
        BACKUP DATABASE GestaoStands TO DISK = @Ficheiro
        WITH DIFFERENTIAL, CHECKSUM, INIT, NAME = @Nome, STATS = 25;

    IF @Tipo = 'LOG'
        BACKUP LOG GestaoStands TO DISK = @Ficheiro
        WITH CHECKSUM, INIT, NAME = @Nome, STATS = 25;

    RESTORE VERIFYONLY FROM DISK = @Ficheiro WITH CHECKSUM;

    SELECT @Tipo AS Tipo, @Ficheiro AS Ficheiro, GETDATE() AS DataHora;
END
GO

/* =========================================================
    CENARIO DE FALHA E RECUPERACAO
   ========================================================= */

-- PASSO 0 - tabela de marcas
IF OBJECT_ID('dbo.DemoRecuperacao') IS NULL
    CREATE TABLE dbo.DemoRecuperacao
    (
        idMarca  INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        Fase     VARCHAR(60) NOT NULL,
        DataHora DATETIME NOT NULL DEFAULT GETDATE()
    ) ON Dados;
GO

-- PASSO 1 - backup completo + marca A
EXEC dbo.sp_FazerBackup @Tipo = 'FULL';
INSERT dbo.DemoRecuperacao (Fase) VALUES ('A - depois do FULL');
GO

-- PASSO 2 - backup diferencial (inclui a marca A) + marca B
EXEC dbo.sp_FazerBackup @Tipo = 'DIFF';
INSERT dbo.DemoRecuperacao (Fase) VALUES ('B - depois do DIFF');
GO

-- PASSO 3 - backup do log (inclui a marca B) + marca C
EXEC dbo.sp_FazerBackup @Tipo = 'LOG';
INSERT dbo.DemoRecuperacao (Fase) VALUES ('C - depois do LOG 1');
GO

-- PASSO 4 - ultima marca antes do desastre. Anotar quantos test-drives existem.
INSERT dbo.DemoRecuperacao (Fase) VALUES ('D - antes do desastre');
SELECT COUNT(*) AS TestDrivesAntesDoDesastre FROM dbo.TestDrive;
WAITFOR DELAY '00:00:03';     -- separa o desastre da marca D (o STOPAT fica entre as duas)
GO

-- PASSO 5 - O DESASTRE
DELETE FROM dbo.TestDrive;                                    -- sem WHERE, por engano
INSERT dbo.DemoRecuperacao (Fase) VALUES ('E - depois do desastre');
SELECT COUNT(*) AS TestDrivesDepoisDoDesastre FROM dbo.TestDrive;   -- 0
GO

-- PASSO 6 - backup do log final ("tail-log"): guarda tudo ate ao desastre inclusive
EXEC dbo.sp_FazerBackup @Tipo = 'LOG';
GO

/* PASSO 7 - RECUPERACAO para uma base nova, ate ao ponto anterior ao desastre.
   Correr a partir da master. Le o historico de backups da msdb para escolher
   automaticamente o ultimo FULL, o ultimo DIFF e os logs seguintes.
   O ponto de recuperacao (STOPAT) e 1 segundo depois da marca D, ou seja,
   antes do DELETE (que ocorreu pelo menos 3 s depois).                        */
USE master;
GO

-- Se a base de uma tentativa anterior ainda existir, apaga-a. O SINGLE_USER ... ROLLBACK IMMEDIATE
-- desliga quem a esteja a usar (outros separadores do SSMS, Pesquisador de Objetos); sem isto o
-- DROP falha com o erro 3702 "currently in use".
IF DB_ID('GestaoStands_Rec') IS NOT NULL
BEGIN
    BEGIN TRY
        ALTER DATABASE GestaoStands_Rec SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    END TRY
    BEGIN CATCH
        PRINT 'Nao foi possivel passar a SINGLE_USER (base em restauro?): a tentar apagar diretamente.';
    END CATCH;
    DROP DATABASE GestaoStands_Rec;
END
GO

DECLARE @StopAt   DATETIME,
        @Full     NVARCHAR(400), @FullCkpt NUMERIC(25,0), @FullLast NUMERIC(25,0),
        @Diff     NVARCHAR(400), @DiffLast NUMERIC(25,0),
        @Log      NVARCHAR(400), @LogFim DATETIME;

SELECT TOP (1) @StopAt = DATEADD(SECOND, 1, DataHora)
FROM GestaoStands.dbo.DemoRecuperacao
WHERE Fase LIKE 'D - %'
ORDER BY DataHora DESC;

-- Ultimo FULL anterior ao ponto de recuperacao
SELECT TOP (1) @Full = mf.physical_device_name, @FullCkpt = bs.checkpoint_lsn, @FullLast = bs.last_lsn
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily mf ON mf.media_set_id = bs.media_set_id
WHERE bs.database_name = 'GestaoStands' AND bs.type = 'D' AND bs.backup_finish_date <= @StopAt
ORDER BY bs.backup_finish_date DESC;

-- Ultimo DIFF cuja base e esse FULL (ligacao por LSN, nao por datas)
SELECT TOP (1) @Diff = mf.physical_device_name, @DiffLast = bs.last_lsn
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily mf ON mf.media_set_id = bs.media_set_id
WHERE bs.database_name = 'GestaoStands' AND bs.type = 'I'
  AND bs.differential_base_lsn = @FullCkpt AND bs.backup_finish_date <= @StopAt
ORDER BY bs.backup_finish_date DESC;

PRINT CONCAT('Ponto de recuperacao (STOPAT): ', CONVERT(VARCHAR(23), @StopAt, 121));
PRINT CONCAT('FULL: ', @Full);
PRINT CONCAT('DIFF: ', @Diff);

-- 7.1 FULL (NORECOVERY: a base fica "em restauro" a espera de mais backups)
RESTORE DATABASE GestaoStands_Rec FROM DISK = @Full
WITH NORECOVERY,
     MOVE 'GestaoStands_Primary' TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Primary.mdf',
     MOVE 'GestaoStands_Dados'   TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Dados.ndf',
     MOVE 'GestaoStands_Indices' TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Indices.ndf',
     MOVE 'GestaoStands_Log'     TO 'C:\Program Files\Microsoft SQL Server\MSSQL17.MSSQLSERVER\MSSQL\DATA\GestaoStands_Rec_Log.ldf',
     STATS = 25;

-- 7.2 DIFERENCIAL (se existir)
IF @Diff IS NOT NULL
    RESTORE DATABASE GestaoStands_Rec FROM DISK = @Diff WITH NORECOVERY, STATS = 25;

-- 7.3 LOGS por ordem de LSN, a partir do ponto ja restaurado (DIFF ou, sem DIFF, FULL).
--     Todos os logs cujo ultimo LSN e posterior ao que ja esta restaurado; para quando
--     se restaura o log que contem o ponto de recuperacao.
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT mf.physical_device_name, bs.backup_finish_date
    FROM msdb.dbo.backupset bs
    JOIN msdb.dbo.backupmediafamily mf ON mf.media_set_id = bs.media_set_id
    WHERE bs.database_name = 'GestaoStands' AND bs.type = 'L'
      AND bs.last_lsn > ISNULL(@DiffLast, @FullLast)
    ORDER BY bs.first_lsn;

OPEN cur;
FETCH NEXT FROM cur INTO @Log, @LogFim;
WHILE @@FETCH_STATUS = 0
BEGIN
    PRINT CONCAT('LOG:  ', @Log);
    RESTORE LOG GestaoStands_Rec FROM DISK = @Log WITH NORECOVERY, STOPAT = @StopAt;
    IF @LogFim >= @StopAt BREAK;      -- este log ja inclui o ponto de recuperacao
    FETCH NEXT FROM cur INTO @Log, @LogFim;
END
CLOSE cur;
DEALLOCATE cur;

-- 7.4 Abrir a base de dados
RESTORE DATABASE GestaoStands_Rec WITH RECOVERY;
GO

-- PASSO 8 - VERIFICACAO
-- Esperado: base recuperada tem as marcas A, B, C e D e NAO tem a E; e tem os test-drives de volta
SELECT 'Original'   AS Base, Fase, DataHora FROM GestaoStands.dbo.DemoRecuperacao
UNION ALL
SELECT 'Recuperada' AS Base, Fase, DataHora FROM GestaoStands_Rec.dbo.DemoRecuperacao
ORDER BY Base, DataHora;

SELECT (SELECT COUNT(*) FROM GestaoStands.dbo.TestDrive)     AS TestDrives_Original,
       (SELECT COUNT(*) FROM GestaoStands_Rec.dbo.TestDrive) AS TestDrives_Recuperada;
GO

-- Historico dos backups usados (util para o relatorio: backups disponiveis)
SELECT bs.backup_finish_date AS Fim,
       CASE bs.type WHEN 'D' THEN 'FULL' WHEN 'I' THEN 'DIFERENCIAL' WHEN 'L' THEN 'LOG' END AS Tipo,
       mf.physical_device_name AS Ficheiro
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily mf ON mf.media_set_id = bs.media_set_id
WHERE bs.database_name = 'GestaoStands'
ORDER BY bs.backup_finish_date;
GO