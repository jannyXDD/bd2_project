USE GestaoStands;
GO
-- Executar apenas numa base de dados de testes.
-- Adaptar a instrucao USE e os identificadores.
-- Os cenarios devem ser executados por blocos
-- em duas sessoes distintas do SSMS.

-- Um veiculo Disponivel, dois clientes e um colaborador
SELECT TOP (1) idVeiculo, VIN, EstadoComercial FROM dbo.Veiculo WHERE EstadoComercial = 'Disponivel' ORDER BY idVeiculo;
SELECT TOP (2) idCliente FROM dbo.Cliente ORDER BY idCliente;
SELECT TOP (1) idColaborador FROM dbo.Colaborador ORDER BY idColaborador;
GO

/* ----------------------------------------------------------------------
	CENARIO 1 - O PROBLEMA: dupla reserva sem controlo de concorrencia
---------------------------------------------------------------------- */

-- 1.1 (qualquer janela) Procedure DE DEMONSTRACAO, intencionalmente ingenua. WAITFOR simula a latencia entre a verificacao e a escrita.
CREATE OR ALTER PROCEDURE dbo.sp_DEMO_CriarReserva_SemControlo
    @idCliente INT, @idVeiculo INT, @idColaborador INT,
    @DataInicio DATETIME, @DataFim DATETIME
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @idStand INT = (SELECT idStand FROM dbo.Veiculo WHERE idVeiculo = @idVeiculo);

    IF EXISTS (SELECT 1 FROM dbo.Reserva
               WHERE idVeiculo = @idVeiculo AND EstadoReserva IN ('Pendente', 'Confirmada')
                 AND DataInicio < @DataFim AND DataFim > @DataInicio)
    BEGIN
        PRINT 'Rejeitada: ja existe reserva nesse periodo.';
        RETURN;
    END

    WAITFOR DELAY '00:00:10';   -- janela de risco

    INSERT INTO dbo.Reserva (DataInicio, DataFim, EstadoReserva, idCliente, idVeiculo, idColaborador, idStand)
    VALUES (@DataInicio, @DataFim, 'Pendente', @idCliente, @idVeiculo, @idColaborador, @idStand);

    PRINT 'Reserva criada.';
END
GO

-- 1.2 (qualquer janela) Desativar TEMPORARIAMENTE o trigger, para ver o problema "puro"
DISABLE TRIGGER dbo.trg_Reserva_Regras ON dbo.Reserva;
GO

-- 1.3 SESSAO A  (editar os ids; executar e passar logo a Sessao B)
DECLARE @idVeiculo INT = 1, @idCliente INT = 1, @idColaborador INT = 1;
EXEC dbo.sp_DEMO_CriarReserva_SemControlo
     @idCliente = @idCliente, @idVeiculo = @idVeiculo, @idColaborador = @idColaborador,
     @DataInicio = '2030-01-10 09:00', @DataFim = '2030-01-12 18:00';
GO

-- 1.4 SESSAO B  (executar nos 10 segundos seguintes; outro cliente, periodo sobreposto)
DECLARE @idVeiculo INT = 1, @idCliente INT = 2, @idColaborador INT = 1;
EXEC dbo.sp_DEMO_CriarReserva_SemControlo
     @idCliente = @idCliente, @idVeiculo = @idVeiculo, @idColaborador = @idColaborador,
     @DataInicio = '2030-01-11 09:00', @DataFim = '2030-01-13 18:00';
GO

-- 1.5 (qualquer janela) RESULTADO: duas reservas ativas sobrepostas para o mesmo veiculo
SELECT idReserva, idCliente, idVeiculo, DataInicio, DataFim, EstadoReserva
FROM dbo.Reserva
WHERE idVeiculo = 1 AND DataInicio >= '2030-01-01';   -- editar idVeiculo
GO

-- 1.6 Limpeza do cenario 1 e reativacao do trigger
DELETE FROM dbo.Reserva WHERE idVeiculo = 1 AND DataInicio IN ('2030-01-10T09:00:00','2030-01-11T09:00:00');  -- editar idVeiculo
ENABLE TRIGGER dbo.trg_Reserva_Regras ON dbo.Reserva;
GO

/* --------------------------------------------------------------------------------------------
	CENARIO 2 - A SOLUÇÃO: Duas sessoes a reservar o mesmo veiculo para periodos sobrepostos.
----------------------------------------------------------------------------------------------- */

-- 2.1 SESSAO A  (editar ids; executar)
DECLARE @idReserva INT;
BEGIN TRANSACTION;
    EXEC dbo.sp_CriarReserva
         @idCliente = 1, @idVeiculo = 1, @idColaborador = 1,
         @DataInicio = '2030-02-10 09:00', @DataFim = '2030-02-12 18:00',
         @idReserva = @idReserva OUTPUT;
    PRINT CONCAT('Sessao A criou a reserva ', @idReserva, ' e vai demorar 20 segundos a fazer COMMIT...');
    WAITFOR DELAY '00:00:20';
COMMIT TRANSACTION;
PRINT 'Sessao A: COMMIT feito.';
GO

-- 2.2 SESSAO B  Fica BLOQUEADA ate a A fazer COMMIT; depois falha com o erro 51107.
DECLARE @idReserva INT;
EXEC dbo.sp_CriarReserva
     @idCliente = 2, @idVeiculo = 1, @idColaborador = 1,
     @DataInicio = '2030-02-11 09:00', @DataFim = '2030-02-13 18:00',
     @idReserva = @idReserva OUTPUT;
GO

-- 2.3 MONITOR (enquanto a Sessao B esta bloqueada): quem bloqueia quem
SELECT r.session_id            AS SessaoBloqueada,
       r.blocking_session_id   AS SessaoQueBloqueia,
       r.wait_type, r.wait_time AS espera_ms,
       t.text                  AS instrucao
FROM sys.dm_exec_requests r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE r.blocking_session_id <> 0;

-- locks mantidos sobre o veiculo
SELECT request_session_id, resource_type, request_mode, request_status
FROM sys.dm_tran_locks
WHERE resource_database_id = DB_ID() AND request_mode IN ('U', 'X', 'RangeS-U', 'RangeX-X');
GO

-- 2.4 Limpeza do cenario 2
DELETE FROM dbo.Reserva WHERE idVeiculo = 1 AND DataInicio IN ('2030-02-10T09:00:00','2030-02-11T09:00:00');  -- editar idVeiculo
UPDATE dbo.Veiculo SET EstadoComercial = 'Disponivel' WHERE idVeiculo = 1 AND EstadoComercial = 'Reservado';
GO

/* -------------------------------------------------------------------------------------------------------------
	CENARIO 3 - Venda vs. reserva em simultaneo (o veiculo e vendido enquanto outro vendedor tenta reserva-lo)
---------------------------------------------------------------------------------------------------------------- */

-- 3.1 SESSAO A: venda (transacao externa para segurar os locks 20 s)
DECLARE @idVenda INT, @Preco DECIMAL(12,2) = (SELECT Preco FROM dbo.Veiculo WHERE idVeiculo = 1);  -- editar idVeiculo
BEGIN TRANSACTION;
    EXEC dbo.sp_RealizarVenda
         @idVeiculo = 1, @idCliente = 1, @idColaborador = 1,
         @MetodoPagamento = 'Transferencia', @ValorPagamento = @Preco,   -- sem proposta nem retoma: pagamento = preco do veiculo
         @idVenda = @idVenda OUTPUT;
    PRINT CONCAT('Sessao A registou a venda ', @idVenda, ' e vai demorar 20 segundos a fazer COMMIT...');
    WAITFOR DELAY '00:00:20';
COMMIT TRANSACTION;
GO

-- 3.2 SESSAO B: tentativa de reserva do mesmo veiculo
DECLARE @idReserva INT, @Ini DATETIME = DATEADD(HOUR, 1, GETDATE()), @Fim DATETIME = DATEADD(DAY, 2, GETDATE());
EXEC dbo.sp_CriarReserva
     @idCliente = 2, @idVeiculo = 1, @idColaborador = 1,
     @DataInicio = @Ini, @DataFim = @Fim,
     @idReserva = @idReserva OUTPUT;
GO

-- 3.3 Limpeza do cenario 3 (so em BD de testes). "Vendido" e estado final, por isso a reposicao exige desativar temporariamente o trigger de transicoes.
--     O trigger de auditoria regista o DELETE da venda de teste.

DECLARE @idVenda INT = (SELECT idVenda FROM dbo.Venda WHERE idVeiculo = 1);   -- editar idVeiculo
DELETE FROM dbo.Pagamento WHERE idVenda = @idVenda;
DELETE FROM dbo.Financiamento WHERE idVenda = @idVenda;
DELETE FROM dbo.Venda WHERE idVenda = @idVenda;

DISABLE TRIGGER dbo.trg_Veiculo_ValidarTransicao ON dbo.Veiculo;
UPDATE dbo.Veiculo SET EstadoComercial = 'Disponivel' WHERE idVeiculo = 1;    -- editar idVeiculo
ENABLE TRIGGER dbo.trg_Veiculo_ValidarTransicao ON dbo.Veiculo;
GO