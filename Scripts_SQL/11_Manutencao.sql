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
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY

        -- Manutencao dos indices

        ALTER INDEX IX_Veiculo_Stock
        ON dbo.Veiculo REBUILD;

        ALTER INDEX IX_Reserva_Veiculo_Data
        ON dbo.Reserva REBUILD;

        ALTER INDEX IX_Venda_Stand_Data
        ON dbo.Venda REBUILD;

        INSERT INTO dbo.LogManutencao
            (Tarefa, Detalhe, Sucesso)
        VALUES
            ('Indices', 'Reconstrucao dos tres indices concluida.', 1);

        -- Atualizacao das estatisticas

        EXEC sp_updatestats;

        INSERT INTO dbo.LogManutencao
            (Tarefa, Detalhe, Sucesso)
        VALUES
            ('Estatisticas', 'Estatisticas atualizadas.', 1);

    END TRY
    BEGIN CATCH

        INSERT INTO dbo.LogManutencao
            (Tarefa, Detalhe, Sucesso)
        VALUES
            ('Manutencao', LEFT(ERROR_MESSAGE(), 500), 0);

        THROW;

    END CATCH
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
        VALUES ('CHECKDB', 'Comando CHECKDB executado.', 1);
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

-- Os jobs sao criados inicialmente desativados.
-- Testar manualmente antes de os ativar.
-- O servico SQL Server Agent deve estar em execucao.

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
         @job_name = @Nome, @enabled = 0, @description = @Descricao;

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

EXEC #CriarJob N'GS_Manutencao_Indices',
     N'Reconstruir indices e atualizar estatisticas.',
     N'EXEC dbo.sp_ManutencaoIndices;',
     8, 1, 1, 0, 20000;

EXEC #CriarJob N'GS_Backup_Full',
     N'Backup completo semanal.',
     N'EXEC dbo.sp_FazerBackup @Tipo = ''FULL'';',
     8, 1, 1, 0, 30000;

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

-- Consultar o historico de manutencao
SELECT *
FROM dbo.LogManutencao
ORDER BY DataHora DESC;
GO