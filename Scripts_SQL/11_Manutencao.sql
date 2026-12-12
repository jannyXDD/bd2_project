USE GestaoStands;
GO

/* -----------------------
    LOG DE MANUTENCAO
   ----------------------- */
IF OBJECT_ID('dbo.LogManutencao') IS NULL
    CREATE TABLE dbo.LogManutencao
    (
        idLog    INT IDENTITY(1,1) NOT NULL,
        DataHora DATETIME NOT NULL CONSTRAINT DF_LogManutencao_DataHora DEFAULT GETDATE(),
        Tarefa   VARCHAR(50)  NOT NULL,
        Detalhe  VARCHAR(500) NULL,
        Sucesso  BIT NOT NULL,
        CONSTRAINT PK_LogManutencao PRIMARY KEY (idLog)
    ) ON Dados;
GO


/* -------------------------
    sp_ManutencaoIndices
   ------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_ManutencaoIndices
    @MinPaginas        INT   = 8,
    @LimiarReorganizar FLOAT = 5,
    @LimiarReconstruir FLOAT = 30
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Obj NVARCHAR(400), @Idx NVARCHAR(200), @Frag FLOAT, @Acao VARCHAR(12), @Cmd NVARCHAR(MAX);
    DECLARE @Feitos INT = 0;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT QUOTENAME(OBJECT_SCHEMA_NAME(ps.object_id)) + N'.' + QUOTENAME(OBJECT_NAME(ps.object_id)),
               QUOTENAME(i.name),
               ps.avg_fragmentation_in_percent
        FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ps
        JOIN sys.indexes i ON i.object_id = ps.object_id AND i.index_id = ps.index_id
        WHERE ps.index_id > 0
          AND i.name IS NOT NULL
          AND i.is_disabled = 0
          AND ps.page_count >= @MinPaginas
          AND ps.avg_fragmentation_in_percent >= @LimiarReorganizar;

    OPEN cur;
    FETCH NEXT FROM cur INTO @Obj, @Idx, @Frag;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Acao = CASE WHEN @Frag >= @LimiarReconstruir THEN 'REBUILD' ELSE 'REORGANIZE' END;
        SET @Cmd  = CONCAT(N'ALTER INDEX ', @Idx, N' ON ', @Obj, N' ', @Acao);

        BEGIN TRY
            EXEC sys.sp_executesql @Cmd;
            SET @Feitos += 1;
            INSERT dbo.LogManutencao (Tarefa, Detalhe, Sucesso)
            VALUES ('Indices', CONCAT(@Acao, ' ', @Obj, '.', @Idx, ' (fragmentacao ', CAST(@Frag AS DECIMAL(5,1)), '%)'), 1);
        END TRY
        BEGIN CATCH
            INSERT dbo.LogManutencao (Tarefa, Detalhe, Sucesso)
            VALUES ('Indices', LEFT(CONCAT('ERRO em ', @Obj, '.', @Idx, ': ', ERROR_MESSAGE()), 500), 0);
        END CATCH;

        FETCH NEXT FROM cur INTO @Obj, @Idx, @Frag;
    END
    CLOSE cur;
    DEALLOCATE cur;

    EXEC sys.sp_updatestats;

    INSERT dbo.LogManutencao (Tarefa, Detalhe, Sucesso)
    VALUES ('Estatisticas', CONCAT('Indices tratados: ', @Feitos, '; estatisticas atualizadas.'), 1);
END
GO


/* ------------------------------
    sp_VerificarIntegridade
   ------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_VerificarIntegridade
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DBCC CHECKDB (GestaoStands) WITH NO_INFOMSGS;
        INSERT dbo.LogManutencao (Tarefa, Detalhe, Sucesso)
        VALUES ('CHECKDB', 'Verificacao concluida sem erros.', 1);
    END TRY
    BEGIN CATCH
        INSERT dbo.LogManutencao (Tarefa, Detalhe, Sucesso)
        VALUES ('CHECKDB', LEFT(CONCAT('ERRO: ', ERROR_MESSAGE()), 500), 0);
        THROW;
    END CATCH
END
GO


/* -----------------------------
    JOBS DO SQL SERVER AGENT
   ----------------------------- */

-- Procedure temporaria (existe so nesta sessao) que cria um job com um passo e um calendario
CREATE PROCEDURE #CriarJob
    @Nome            SYSNAME,
    @Descricao       NVARCHAR(512),
    @Comando         NVARCHAR(MAX),
    @FreqType        INT,            -- 4 = diario, 8 = semanal
    @FreqInterval    INT,            -- diario: 1; semanal: dias (domingo=1, seg=2, ..., sab=64; seg-sab=126)
    @SubdayType      INT,            -- 1 = a hora indicada; 4 = de X em X minutos; 8 = de X em X horas
    @SubdayInterval  INT,
    @HoraInicio      INT             -- HHMMSS, ex.: 20000 = 02:00:00
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = @Nome)
        EXEC msdb.dbo.sp_delete_job @job_name = @Nome;

    EXEC msdb.dbo.sp_add_job
         @job_name = @Nome, @enabled = 1, @description = @Descricao;

    EXEC msdb.dbo.sp_add_jobstep
         @job_name = @Nome, @step_name = N'Executar', @subsystem = N'TSQL',
         @command = @Comando, @database_name = N'GestaoStands';

    EXEC msdb.dbo.sp_add_jobschedule
         @job_name = @Nome, @name = N'Calendario',
         @enabled = 1,
         @freq_type = @FreqType, @freq_interval = @FreqInterval,
         @freq_subday_type = @SubdayType, @freq_subday_interval = @SubdayInterval,
         @freq_recurrence_factor = 1,
         @active_start_time = @HoraInicio;

    EXEC msdb.dbo.sp_add_jobserver @job_name = @Nome;
END
GO

EXEC #CriarJob N'GS_Verificar_Integridade',
     N'DBCC CHECKDB semanal, antes do backup completo.',
     N'EXEC dbo.sp_VerificarIntegridade;', 8, 1, 1, 0, 10000;

EXEC #CriarJob N'GS_Backup_Full',
     N'Backup completo semanal.',
     N'EXEC dbo.sp_FazerBackup @Tipo = ''FULL'';', 8, 1, 1, 0, 20000;

EXEC #CriarJob N'GS_Manutencao_Indices',
     N'Reorganizar/reconstruir indices e atualizar estatisticas.',
     N'EXEC dbo.sp_ManutencaoIndices;', 8, 1, 1, 0, 30000;

EXEC #CriarJob N'GS_Backup_Diferencial',
     N'Backup diferencial diario (segunda a sabado).',
     N'EXEC dbo.sp_FazerBackup @Tipo = ''DIFF'';', 8, 126, 1, 0, 20000;

EXEC #CriarJob N'GS_Backup_Log',
     N'Backup do log de transacoes de 15 em 15 minutos.',
     N'EXEC dbo.sp_FazerBackup @Tipo = ''LOG'';', 4, 1, 4, 15, 0;

EXEC #CriarJob N'GS_Expirar_Reservas',
     N'Expira reservas cujo periodo terminou e liberta as viaturas.',
     N'EXEC dbo.sp_ExpirarReservas;', 4, 1, 8, 1, 0;

EXEC #CriarJob N'GS_Expirar_Propostas',
     N'Marca como expiradas as propostas fora do prazo de validade.',
     N'EXEC dbo.sp_ExpirarPropostas;', 4, 1, 1, 0, 3000;
GO

DROP PROCEDURE #CriarJob;
GO


/* ----------------
    VERIFICACAO
   ---------------- */

-- 5.1 Jobs criados e respetivo calendario
SELECT j.name AS Job, j.enabled AS Ativo, s.name AS Calendario,
       CASE s.freq_type WHEN 4 THEN 'Diario' WHEN 8 THEN 'Semanal' ELSE CAST(s.freq_type AS VARCHAR(5)) END AS Frequencia,
       s.freq_interval AS Intervalo, s.freq_subday_type AS TipoSubdia, s.freq_subday_interval AS IntervaloSubdia,
       s.active_start_time AS HoraInicio
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobschedules js ON js.job_id = j.job_id
JOIN msdb.dbo.sysschedules s ON s.schedule_id = js.schedule_id
WHERE j.name LIKE 'GS[_]%'
ORDER BY j.name;
GO

GO