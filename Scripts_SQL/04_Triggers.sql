USE GestaoStands;
GO

/* ---------------------------------------
    HISTORICO DE ALTERACOES DO VEICULO 
---------------------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Veiculo_Historico
ON dbo.Veiculo
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT (UPDATE(Preco) OR UPDATE(EstadoComercial) OR UPDATE(idStand))
        RETURN;

    INSERT INTO dbo.HistoricoVeiculo
        (DataAlteracao, PrecoAnterior, PrecoNovo, EstadoAnterior, EstadoNovo,
         idStandAnterior, idStandNovo, Utilizador, idVeiculo)

    SELECT GETDATE(), d.Preco, i.Preco, d.EstadoComercial, i.EstadoComercial,
           d.idStand, i.idStand, SUSER_SNAME(), i.idVeiculo

    FROM inserted i
    JOIN deleted d ON d.idVeiculo = i.idVeiculo
    WHERE i.Preco <> d.Preco
       OR i.EstadoComercial <> d.EstadoComercial
       OR i.idStand <> d.idStand;
END
GO

/* -------------------------------------------------
    VALIDACAO DAS TRANSICOES DE ESTADO DO VEICULO
---------------------------------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Veiculo_ValidarTransicao
ON dbo.Veiculo
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(EstadoComercial)
        RETURN;

    DECLARE @Msg NVARCHAR(2048);

    SELECT TOP (1) @Msg = CONCAT('Transicao de estado invalida no veiculo ', i.idVeiculo, ': ',
                                 d.EstadoComercial, ' -> ', i.EstadoComercial, '.')
    FROM inserted i
    JOIN deleted d ON d.idVeiculo = i.idVeiculo
    WHERE i.EstadoComercial <> d.EstadoComercial
      AND NOT EXISTS (SELECT 1
                      FROM dbo.TransicaoEstado t
                      WHERE t.Entidade = 'Veiculo'
                        AND t.EstadoOrigem = d.EstadoComercial
                        AND t.EstadoDestino = i.EstadoComercial);

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50101, @Msg, 1;
    END
END
GO

-- Definir a ordem de execucao dos triggers de Veiculo

EXEC sp_settriggerorder
    @triggername = 'dbo.trg_Veiculo_ValidarTransicao',
    @order = 'First',
    @stmttype = 'UPDATE';
GO

EXEC sp_settriggerorder
    @triggername = 'dbo.trg_Veiculo_Historico',
    @order = 'Last',
    @stmttype = 'UPDATE';
GO

/* ------------------------
    REGRAS DE RESERVA 
------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Reserva_Regras
ON dbo.Reserva
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(2048);

    -- R1 Validar as transicoes de estado da reserva
    -- de acordo com a tabela TransicaoEstado.
    IF UPDATE(EstadoReserva)
    BEGIN
        SELECT TOP (1) @Msg = CONCAT('Transicao invalida na reserva ', i.idReserva, ': ',
                                     d.EstadoReserva, ' -> ', i.EstadoReserva, '.')
        FROM inserted i
        JOIN deleted d ON d.idReserva = i.idReserva
        WHERE i.EstadoReserva <> d.EstadoReserva
          AND NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado t
                          WHERE t.Entidade = 'Reserva'
                            AND t.EstadoOrigem = d.EstadoReserva
                            AND t.EstadoDestino = i.EstadoReserva);

        IF @Msg IS NOT NULL
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 50201, @Msg, 1;
        END
    END

    -- R2 so se reserva um veiculo Disponivel ou Reservado (nunca Vendido, EmTransferencia ou Indisponivel)
    SELECT TOP (1) @Msg = CONCAT('Nao e possivel reservar o veiculo ', i.idVeiculo,
                                 ' (estado atual: ', v.EstadoComercial, ').')
    FROM inserted i
    JOIN dbo.Veiculo v ON v.idVeiculo = i.idVeiculo
    WHERE i.EstadoReserva IN ('Pendente', 'Confirmada')
      AND v.EstadoComercial NOT IN ('Disponivel', 'Reservado');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50202, @Msg, 1;
    END

    -- R3 duas reservas ativas (Pendente/Confirmada) do mesmo veiculo nao podem ter periodos sobrepostos.
    SELECT TOP (1) @Msg = CONCAT('Reserva ', i.idReserva, ' incompativel: o periodo sobrepoe-se a reserva ',
                                 r.idReserva, ' do mesmo veiculo.')
    FROM inserted i
    JOIN dbo.Reserva r
         ON r.idVeiculo = i.idVeiculo
        AND r.idReserva <> i.idReserva
    WHERE i.EstadoReserva IN ('Pendente', 'Confirmada')
      AND r.EstadoReserva IN ('Pendente', 'Confirmada')
      AND r.DataInicio < i.DataFim
      AND r.DataFim > i.DataInicio;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50203, @Msg, 1;
    END

    -- R4 nao se reserva um veiculo durante um
    -- test-drive agendado por outro cliente

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.TestDrive t ON t.idVeiculo = i.idVeiculo
        WHERE i.EstadoReserva IN ('Pendente', 'Confirmada')
          AND t.EstadoTestDrive IN ('Pendente', 'Confirmado')
          AND t.idCliente <> i.idCliente
          AND t.DataInicio < i.DataFim
          AND t.DataFim > i.DataInicio
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50204, 'Existe um test-drive agendado por outro cliente nesse periodo.', 1;
    END
END
GO

/* ---------------------------
    REGRAS DE TEST-DRIVE 
---------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_TestDrive_Regras
ON dbo.TestDrive
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(2048);

    -- T1 transicoes validas
    IF UPDATE(EstadoTestDrive)
    BEGIN
        SELECT TOP (1) @Msg = CONCAT('Transicao invalida no test-drive ', i.idTestDrive, ': ',
                                     d.EstadoTestDrive, ' -> ', i.EstadoTestDrive, '.')
        FROM inserted i
        JOIN deleted d ON d.idTestDrive = i.idTestDrive
        WHERE i.EstadoTestDrive <> d.EstadoTestDrive
          AND NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado t
                          WHERE t.Entidade = 'TestDrive'
                            AND t.EstadoOrigem = d.EstadoTestDrive
                            AND t.EstadoDestino = i.EstadoTestDrive);

        IF @Msg IS NOT NULL
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 50301, @Msg, 1;
        END
    END

    -- T2 um test-drive ativo exige um veiculo Disponivel ou Reservado
    SELECT TOP (1) @Msg = CONCAT('Nao e possivel agendar test-drive: o veiculo ', i.idVeiculo,
                                 ' esta em estado ', v.EstadoComercial, '.')
    FROM inserted i
    JOIN dbo.Veiculo v ON v.idVeiculo = i.idVeiculo
    WHERE i.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND v.EstadoComercial IN ('Vendido', 'EmTransferencia', 'Indisponivel');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50302, @Msg, 1;
    END

    -- T3 o mesmo veiculo nao pode ter dois test-drives agendados sobrepostos
    SELECT TOP (1) @Msg = CONCAT('Test-drive ', i.idTestDrive, ' incompativel: o veiculo ', i.idVeiculo,
                                 ' ja tem o test-drive ', t.idTestDrive, ' agendado nesse periodo.')
    FROM inserted i
    JOIN dbo.TestDrive t
         ON t.idVeiculo = i.idVeiculo
        AND t.idTestDrive <> i.idTestDrive
    WHERE i.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND t.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND t.DataInicio < i.DataFim
      AND t.DataFim > i.DataInicio;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50303, @Msg, 1;
    END

    -- T4 o mesmo colaborador nao pode acompanhar dois test-drives sobrepostos
    SELECT TOP (1) @Msg = CONCAT('Test-drive ', i.idTestDrive, ' incompativel: o colaborador ', i.idColaborador,
                                 ' ja tem o test-drive ', t.idTestDrive, ' nesse periodo.')
    FROM inserted i
    JOIN dbo.TestDrive t
         ON t.idColaborador = i.idColaborador
        AND t.idTestDrive <> i.idTestDrive
    WHERE i.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND t.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND t.DataInicio < i.DataFim
      AND t.DataFim > i.DataInicio;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50304, @Msg, 1;
    END

    -- T5 nao se agenda test-drive num periodo em que o veiculo esta reservado por OUTRO cliente
    SELECT TOP (1) @Msg = CONCAT('Test-drive ', i.idTestDrive, ' incompativel: o veiculo ', i.idVeiculo,
                                 ' esta reservado por outro cliente (reserva ', r.idReserva, ') nesse periodo.')
    FROM inserted i
    JOIN dbo.Reserva r
         ON r.idVeiculo = i.idVeiculo
        AND r.idCliente <> i.idCliente
    WHERE i.EstadoTestDrive IN ('Pendente', 'Confirmado')
      AND r.EstadoReserva IN ('Pendente', 'Confirmada')
      AND r.DataInicio < i.DataFim
      AND r.DataFim > i.DataInicio;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50305, @Msg, 1;
    END
END
GO

/* ---------------------------
    REGRAS DE TRANSFERENCIA 
---------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Transferencia_Regras
ON dbo.Transferencia
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(2048);

    -- F1 transicoes validas (EmTransito -> Concluida/Cancelada)
    IF UPDATE(EstadoTransferencia)
    BEGIN
        SELECT TOP (1) @Msg = CONCAT('Transicao invalida na transferencia ', i.idTransferencia, ': ',
                                     d.EstadoTransferencia, ' -> ', i.EstadoTransferencia, '.')
        FROM inserted i
        JOIN deleted d ON d.idTransferencia = i.idTransferencia
        WHERE i.EstadoTransferencia <> d.EstadoTransferencia
          AND NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado t
                          WHERE t.Entidade = 'Transferencia'
                            AND t.EstadoOrigem = d.EstadoTransferencia
                            AND t.EstadoDestino = i.EstadoTransferencia);

        IF @Msg IS NOT NULL
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 50401, @Msg, 1;
        END
    END

    -- F2 coerencia localizacao/stand: uma nova transferencia tem de partir do stand onde o veiculo se encontra, e o veiculo tem de estar Disponivel
    SELECT TOP (1) @Msg = CONCAT('Transferencia incoerente: o veiculo ', i.idVeiculo,
                                 ' esta no stand ', v.idStand, ' (origem indicada: ', i.idStandOrigem,
                                 ') com estado ', v.EstadoComercial, '.')
    FROM inserted i
    JOIN dbo.Veiculo v ON v.idVeiculo = i.idVeiculo
    WHERE i.EstadoTransferencia = 'EmTransito'
      AND NOT EXISTS (SELECT 1 FROM deleted d WHERE d.idTransferencia = i.idTransferencia)
      AND (v.idStand <> i.idStandOrigem OR v.EstadoComercial <> 'Disponivel');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50402, @Msg, 1;
    END

    -- F3 um veiculo so pode ter uma transferencia em transito
    SELECT TOP (1) @Msg = CONCAT('O veiculo ', i.idVeiculo, ' ja tem a transferencia ', t.idTransferencia, ' em transito.')
    FROM inserted i
    JOIN dbo.Transferencia t
         ON t.idVeiculo = i.idVeiculo
        AND t.idTransferencia <> i.idTransferencia
    WHERE i.EstadoTransferencia = 'EmTransito'
      AND t.EstadoTransferencia = 'EmTransito';

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50403, @Msg, 1;
    END
END
GO

/* ----------------------
    REGRAS DE VENDA 
----------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Venda_Regras
ON dbo.Venda
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(2048);

    -- V1 o veiculo tem de estar Disponivel ou Reservado
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: o veiculo ', i.idVeiculo, ' esta em estado ', v.EstadoComercial, '.')
    FROM inserted i
    JOIN dbo.Veiculo v ON v.idVeiculo = i.idVeiculo
    WHERE v.EstadoComercial NOT IN ('Disponivel', 'Reservado');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50501, @Msg, 1;
    END

    -- V2 coerencia de localizacao: Venda.idStand = stand atual do veiculo
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: o veiculo ', i.idVeiculo, ' esta no stand ', v.idStand,
                                 ' mas a venda indica o stand ', i.idStand, '.')
    FROM inserted i
    JOIN dbo.Veiculo v ON v.idVeiculo = i.idVeiculo
    WHERE v.idStand <> i.idStand;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50502, @Msg, 1;
    END

    -- V3 nao se vende um veiculo com reserva atual ou futura
    -- ainda valida de OUTRO cliente
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: o veiculo ', i.idVeiculo,
                                 ' esta reservado por outro cliente (reserva ', r.idReserva, ').')
    FROM inserted i
    JOIN dbo.Reserva r
         ON r.idVeiculo = i.idVeiculo
        AND r.idCliente <> i.idCliente
    WHERE r.EstadoReserva IN ('Pendente', 'Confirmada')
      AND r.DataFim >= i.DataVenda;

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50503, @Msg, 1;
    END

    -- V4 a proposta tem de ser do mesmo cliente e veiculo,
    -- estar Aceite e dentro do prazo de validade
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: a proposta ', i.idProposta,
                                 ' nao e valida (outro cliente/veiculo, estado inativo ou fora do prazo de validade).')
    FROM inserted i
    WHERE i.idProposta IS NOT NULL
      AND NOT EXISTS (SELECT 1
                      FROM dbo.PropostaComercial p
                      WHERE p.idProposta = i.idProposta
                        AND p.idCliente = i.idCliente
                        AND p.idVeiculo = i.idVeiculo
                        AND p.EstadoProposta = 'Aceite'
                        AND CAST(i.DataVenda AS DATE) <= p.DataValidade);

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50504, @Msg, 1;
    END

    -- V5 a retoma tem de ser do mesmo cliente
    -- e estar Aceite ou Integrada
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: a retoma ', i.idRetoma,
                                 ' nao pertence ao cliente ou nao foi aceite.')
    FROM inserted i
    WHERE i.idRetoma IS NOT NULL
      AND NOT EXISTS (SELECT 1
                      FROM dbo.Retoma rt
                      WHERE rt.idRetoma = i.idRetoma
                        AND rt.idCliente = i.idCliente
                        AND rt.EstadoRetoma IN ('Aceite', 'Integrada'));

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50505, @Msg, 1;
    END

    -- V6 a mesma retoma nao pode estar associada a duas vendas
    SELECT TOP (1) @Msg = CONCAT('Venda recusada: a retoma ', i.idRetoma, ' ja esta associada a outra venda.')
    FROM inserted i
    WHERE i.idRetoma IS NOT NULL
      AND EXISTS (SELECT 1 FROM dbo.Venda v WHERE v.idRetoma = i.idRetoma AND v.idVenda <> i.idVenda);

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50506, @Msg, 1;
    END
END
GO

/* ----------------------
    AUDITORIA DE VENDAS 
----------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Venda_Auditoria
ON dbo.Venda
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditoriaVenda
        (idVenda, Operacao, DataOperacao, PrecoAnterior, PrecoNovo, Utilizador)
    SELECT COALESCE(i.idVenda, d.idVenda),
           CASE WHEN d.idVenda IS NULL THEN 'INSERT'
                WHEN i.idVenda IS NULL THEN 'DELETE'
                ELSE 'UPDATE' END,
           GETDATE(),
           d.PrecoFinal,
           i.PrecoFinal,
           SUSER_SNAME()
    FROM inserted i
    FULL OUTER JOIN deleted d ON d.idVenda = i.idVenda;
END
GO

/* ---------------------------------------
    CONSISTENCIA DO PROCESSO DE RETOMA
---------------------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_Retoma_Regras
ON dbo.Retoma
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(2048);

    -- R1 transicoes validas
    -- EmAvaliacao -> Aceite/Recusada
    -- Aceite -> Integrada
    IF UPDATE(EstadoRetoma)
    BEGIN
        SELECT TOP (1) @Msg = CONCAT('Transicao invalida na retoma ', i.idRetoma, ': ',
                                     d.EstadoRetoma, ' -> ', i.EstadoRetoma, '.')
        FROM inserted i
        JOIN deleted d ON d.idRetoma = i.idRetoma
        WHERE i.EstadoRetoma <> d.EstadoRetoma
          AND NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado t
                          WHERE t.Entidade = 'Retoma'
                            AND t.EstadoOrigem = d.EstadoRetoma
                            AND t.EstadoDestino = i.EstadoRetoma);

        IF @Msg IS NOT NULL
        BEGIN
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
            THROW 50601, @Msg, 1;
        END
    END

    -- R2 so pode estar Aceite ou Integrada se existir
    -- uma avaliacao com Resultado = 'Favoravel'
    SELECT TOP (1) @Msg = CONCAT('A retoma ', i.idRetoma, ' nao pode estar ', i.EstadoRetoma,
                                 ' sem uma avaliacao com resultado Favoravel.')
    FROM inserted i
    WHERE i.EstadoRetoma IN ('Aceite', 'Integrada')
      AND NOT EXISTS (SELECT 1 FROM dbo.AvaliacaoRetoma a
                      WHERE a.idRetoma = i.idRetoma AND a.Resultado = 'Favoravel');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50602, @Msg, 1;
    END

    -- R3 estado Integrada exige idVeiculoStock preenchido
    -- Nos restantes estados deve estar NULL
    SELECT TOP (1) @Msg = CONCAT('Retoma ', i.idRetoma, ' incoerente: o estado ', i.EstadoRetoma,
                                 ' nao corresponde ao preenchimento de idVeiculoStock.')
    FROM inserted i
    WHERE (i.EstadoRetoma = 'Integrada' AND i.idVeiculoStock IS NULL)
       OR (i.EstadoRetoma <> 'Integrada' AND i.idVeiculoStock IS NOT NULL);

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50603, @Msg, 1;
    END

    -- R4 o veiculo incorporado tem de ser Usado e ter o mesmo VIN da retoma
    SELECT TOP (1) @Msg = CONCAT('Retoma ', i.idRetoma, ': o veiculo de stock tem de ser Usado e ter o mesmo VIN.')
    FROM inserted i
    WHERE i.idVeiculoStock IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM dbo.Veiculo v
                      WHERE v.idVeiculo = i.idVeiculoStock
                        AND v.VIN = i.VIN
                        AND v.Condicao = 'Usado');

    IF @Msg IS NOT NULL
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50604, @Msg, 1;
    END
END
GO

/* ---------------------------------------
    VALIDACAO DAS TRANSICOES DA PROPOSTA
---------------------------------------- */

CREATE OR ALTER TRIGGER dbo.trg_PropostaComercial_ValidarTransicao
ON dbo.PropostaComercial
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- P1 uma nova proposta deve comecar em Pendente

    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.EstadoProposta <> 'Pendente'
          AND NOT EXISTS (
              SELECT 1
              FROM deleted d
              WHERE d.idProposta = i.idProposta
          )
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50701, 'Uma nova proposta deve comecar no estado Pendente.', 1;
    END

    -- P2 validar as transicoes de estado

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.idProposta = i.idProposta
        WHERE i.EstadoProposta <> d.EstadoProposta
          AND NOT EXISTS (
              SELECT 1
              FROM dbo.TransicaoEstado t
              WHERE t.Entidade = 'PropostaComercial'
                AND t.EstadoOrigem = d.EstadoProposta
                AND t.EstadoDestino = i.EstadoProposta
          )
    )
    BEGIN
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW 50702, 'Transicao de estado invalida na proposta comercial.', 1;
    END
END
GO