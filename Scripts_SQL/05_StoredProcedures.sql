USE GestaoStands;
GO

/* ---------------------
    CRIAR RESERVA 
---------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_CriarReserva
    @idCliente     INT,
    @idVeiculo     INT,
    @idColaborador INT,
    @DataInicio    DATETIME,
    @DataFim       DATETIME,
    @idReserva     INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Msg NVARCHAR(2048), @EstadoVeiculo VARCHAR(30), @idStand INT;

    BEGIN TRY
        IF @DataFim <= @DataInicio
            THROW 51101, 'Periodo invalido: DataFim tem de ser posterior a DataInicio.', 1;
        IF @DataFim <= GETDATE()
            THROW 51102, 'Periodo invalido: a reserva ja terminou.', 1;

        BEGIN TRANSACTION;

        -- Bloqueio do veiculo: serializa reservas/vendas/transferencias do mesmo veiculo
        SELECT @EstadoVeiculo = EstadoComercial, @idStand = idStand
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        IF @EstadoVeiculo IS NULL
            THROW 51103, 'Veiculo inexistente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE idCliente = @idCliente)
            THROW 51104, 'Cliente inexistente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Colaborador WHERE idColaborador = @idColaborador)
            THROW 51105, 'Colaborador inexistente.', 1;

        IF @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
        BEGIN
            SET @Msg = CONCAT('O veiculo nao pode ser reservado (estado atual: ', @EstadoVeiculo, ').');
            THROW 51106, @Msg, 1;
        END;

        IF EXISTS (SELECT 1
                   FROM dbo.Reserva
                   WHERE idVeiculo = @idVeiculo
                     AND EstadoReserva IN ('Pendente', 'Confirmada')
                     AND DataInicio < @DataFim
                     AND DataFim > @DataInicio)
            THROW 51107, 'Ja existe uma reserva ativa que se sobrepoe ao periodo pedido.', 1;

        INSERT INTO dbo.Reserva
            (DataInicio, DataFim, EstadoReserva, idCliente, idVeiculo, idColaborador, idStand)
        VALUES
            (@DataInicio, @DataFim, 'Pendente', @idCliente, @idVeiculo, @idColaborador, @idStand);

        SET @idReserva = SCOPE_IDENTITY();

        IF @EstadoVeiculo = 'Disponivel'
            UPDATE dbo.Veiculo SET EstadoComercial = 'Reservado' WHERE idVeiculo = @idVeiculo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -----------------------------
    ALTERAR ESTADO DA RESERVA 
-------------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_AlterarEstadoReserva
    @idReserva  INT,
    @NovoEstado VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Msg NVARCHAR(2048), @idVeiculo INT, @EstadoAtual VARCHAR(30), @EstadoVeiculo VARCHAR(30);

    BEGIN TRY
        IF @NovoEstado NOT IN ('Confirmada', 'Cancelada')
            THROW 51201, 'Por esta procedure so e possivel passar a Confirmada ou Cancelada.', 1;

        SELECT @idVeiculo = idVeiculo FROM dbo.Reserva WHERE idReserva = @idReserva;
        IF @idVeiculo IS NULL
            THROW 51202, 'Reserva inexistente.', 1;

        BEGIN TRANSACTION;

        -- ordem de bloqueios: Veiculo e depois Reserva
        SELECT @EstadoVeiculo = EstadoComercial
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        SELECT @EstadoAtual = EstadoReserva
        FROM dbo.Reserva WITH (UPDLOCK)
        WHERE idReserva = @idReserva;

        IF NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado
                       WHERE Entidade = 'Reserva' AND EstadoOrigem = @EstadoAtual AND EstadoDestino = @NovoEstado)
        BEGIN
            SET @Msg = CONCAT('Transicao nao permitida: ', @EstadoAtual, ' -> ', @NovoEstado, '.');
            THROW 51203, @Msg, 1;
        END;

        UPDATE dbo.Reserva SET EstadoReserva = @NovoEstado WHERE idReserva = @idReserva;

        IF @NovoEstado = 'Cancelada'
           AND @EstadoVeiculo = 'Reservado'
           AND NOT EXISTS (SELECT 1 FROM dbo.Reserva
                           WHERE idVeiculo = @idVeiculo AND EstadoReserva IN ('Pendente', 'Confirmada'))
            UPDATE dbo.Veiculo SET EstadoComercial = 'Disponivel' WHERE idVeiculo = @idVeiculo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* --------------------
    EXPIRAR RESERVAS 
----------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_ExpirarReservas
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Agora DATETIME = GETDATE();
    DECLARE @Bloqueados TABLE (idVeiculo INT PRIMARY KEY);
    DECLARE @Expiradas  TABLE (idVeiculo INT);

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO @Bloqueados (idVeiculo)
        SELECT v.idVeiculo
        FROM dbo.Veiculo v WITH (UPDLOCK, HOLDLOCK)
        WHERE v.idVeiculo IN (SELECT r.idVeiculo
                              FROM dbo.Reserva r
                              WHERE r.EstadoReserva IN ('Pendente', 'Confirmada')
                                AND r.DataFim < @Agora);

        UPDATE dbo.Reserva
        SET EstadoReserva = 'Expirada'
        OUTPUT inserted.idVeiculo INTO @Expiradas (idVeiculo)
        WHERE EstadoReserva IN ('Pendente', 'Confirmada')
          AND DataFim < @Agora
          AND idVeiculo IN (SELECT idVeiculo FROM @Bloqueados);

        UPDATE v
        SET v.EstadoComercial = 'Disponivel'
        FROM dbo.Veiculo v
        WHERE v.EstadoComercial = 'Reservado'
          AND v.idVeiculo IN (SELECT idVeiculo FROM @Expiradas)
          AND NOT EXISTS (SELECT 1 FROM dbo.Reserva r
                          WHERE r.idVeiculo = v.idVeiculo AND r.EstadoReserva IN ('Pendente', 'Confirmada'));

        SELECT COUNT(*) AS ReservasExpiradas FROM @Expiradas;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* ---------------------
    EXPIRAR PROPOSTAS 
------------------------ */

CREATE OR ALTER PROCEDURE dbo.sp_ExpirarPropostas
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @n INT;

    UPDATE dbo.PropostaComercial
    SET EstadoProposta = 'Expirada'
    WHERE EstadoProposta = 'Pendente'
      AND DataValidade < CAST(GETDATE() AS DATE);

    SET @n = @@ROWCOUNT;
    SELECT @n AS PropostasExpiradas;
END
GO

/* --------------------
    REGISTAR RETOMA 
----------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_RegistarRetoma
    @idCliente             INT,
    @idColaborador         INT,
    @VIN                   VARCHAR(17),
    @Ano                   INT,
    @idVersao              INT,
    @DataPrimeiraMatricula DATE,
    @Quilometragem         INT,
    @EstadoGeral           VARCHAR(50),
    @ValorAvaliacao        DECIMAL(12,2),
    @Aceite                BIT,
    @Cor                   VARCHAR(50)  = NULL,
    @NumeroProprietarios   INT          = NULL,
    @EstadoBateria         DECIMAL(5,2) = NULL,
    @Observacoes           VARCHAR(500) = NULL,
    @idRetoma              INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoje DATE = CAST(GETDATE() AS DATE);

    BEGIN TRY
        IF LEN(@VIN) <> 17
            THROW 51301, 'O VIN tem de ter 17 caracteres.', 1;
        IF @Aceite = 1 AND @ValorAvaliacao <= 0
            THROW 51302, 'Uma retoma aceite tem de ter um valor atribuido positivo.', 1;

        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE idCliente = @idCliente)
            THROW 51303, 'Cliente inexistente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Colaborador WHERE idColaborador = @idColaborador)
            THROW 51304, 'Colaborador inexistente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Versao WHERE idVersao = @idVersao)
            THROW 51305, 'Versao inexistente.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Veiculo WHERE VIN = @VIN)
            THROW 51306, 'Ja existe um veiculo com este VIN na base de dados.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Retoma WHERE VIN = @VIN AND EstadoRetoma IN ('EmAvaliacao', 'Aceite'))
            THROW 51307, 'Ja existe uma retoma em curso para este VIN.', 1;

        INSERT INTO dbo.Retoma
            (VIN, Ano, Cor, DataPrimeiraMatricula, NumeroProprietarios, DataRetoma,
             EstadoRetoma, idCliente, idVersao, idVeiculoStock)
        VALUES
            (@VIN, @Ano, @Cor, @DataPrimeiraMatricula, @NumeroProprietarios, @Hoje,
             'EmAvaliacao', @idCliente, @idVersao, NULL);

        SET @idRetoma = SCOPE_IDENTITY();

        INSERT INTO dbo.AvaliacaoRetoma
            (DataAvaliacao, Quilometragem, EstadoGeral, EstadoBateria, ValorAvaliacao,
             Resultado, Observacoes, idRetoma, idColaborador)
        VALUES
            (@Hoje, @Quilometragem, @EstadoGeral, @EstadoBateria, @ValorAvaliacao,
             CASE WHEN @Aceite = 1 THEN 'Favoravel' ELSE 'Desfavoravel' END,
             @Observacoes, @idRetoma, @idColaborador);

        UPDATE dbo.Retoma
        SET EstadoRetoma = CASE WHEN @Aceite = 1 THEN 'Aceite' ELSE 'Recusada' END
        WHERE idRetoma = @idRetoma;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* ------------------------------
    INCORPORAR RETOMA EM STOCK
--------------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_IncorporarRetomaEmStock
    @idRetoma   INT,
    @idStand    INT,
    @PrecoVenda DECIMAL(12,2),
    @idVeiculo  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoje DATE = CAST(GETDATE() AS DATE);
    DECLARE @EstadoRetoma VARCHAR(30), @VIN VARCHAR(17), @Ano INT, @Cor VARCHAR(50),
            @DataPrimeiraMatricula DATE, @NumeroProprietarios INT, @idVersao INT, @idVeiculoStock INT;
    DECLARE @Km INT, @EstadoGeral VARCHAR(50), @EstadoBateria DECIMAL(5,2), @ValorAvaliacao DECIMAL(12,2);

    BEGIN TRY
        IF @PrecoVenda <= 0
            THROW 51401, 'O preco de venda tem de ser positivo.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoRetoma = EstadoRetoma, @VIN = VIN, @Ano = Ano, @Cor = Cor,
               @DataPrimeiraMatricula = DataPrimeiraMatricula, @NumeroProprietarios = NumeroProprietarios,
               @idVersao = idVersao, @idVeiculoStock = idVeiculoStock
        FROM dbo.Retoma WITH (UPDLOCK, HOLDLOCK)
        WHERE idRetoma = @idRetoma;

        IF @EstadoRetoma IS NULL
            THROW 51402, 'Retoma inexistente.', 1;
        IF @EstadoRetoma <> 'Aceite' OR @idVeiculoStock IS NOT NULL
            THROW 51403, 'So e possivel incorporar em stock uma retoma Aceite que ainda nao tenha sido incorporada.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Stand WHERE idStand = @idStand)
            THROW 51404, 'Stand inexistente.', 1;
        IF EXISTS (SELECT 1 FROM dbo.Veiculo WHERE VIN = @VIN)
            THROW 51405, 'Ja existe um veiculo com este VIN na base de dados.', 1;

        SELECT TOP (1)
               @Km = Quilometragem, @EstadoGeral = EstadoGeral,
               @EstadoBateria = EstadoBateria, @ValorAvaliacao = ValorAvaliacao
        FROM dbo.AvaliacaoRetoma
        WHERE idRetoma = @idRetoma AND Resultado = 'Favoravel'
        ORDER BY DataAvaliacao DESC, idAvaliacao DESC;

        IF @ValorAvaliacao IS NULL
        THROW 51406, 'Nao existe uma avaliacao favoravel para esta retoma.', 1;

        INSERT INTO dbo.Veiculo
            (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
        VALUES
            (@VIN, @Ano, ISNULL(@Cor, 'Desconhecida'), @PrecoVenda, 'Usado', 'Disponivel', @Hoje, @idVersao, @idStand);

        SET @idVeiculo = SCOPE_IDENTITY();

        INSERT INTO dbo.VeiculoUsado
            (idVeiculo, DataPrimeiraMatricula, Quilometragem, NumeroProprietarios, EstadoGeral,
             ValorAquisicao, ValorAvaliacao, EstadoBateria, Origem)
        VALUES
            (@idVeiculo, @DataPrimeiraMatricula, @Km, @NumeroProprietarios, @EstadoGeral,
             @ValorAvaliacao, @ValorAvaliacao, @EstadoBateria, 'Retoma');

        UPDATE dbo.Retoma
        SET EstadoRetoma = 'Integrada', idVeiculoStock = @idVeiculo
        WHERE idRetoma = @idRetoma;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -----------------------
    CRIAR TRANSFERENCIA
-------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_CriarTransferencia
    @idVeiculo       INT,
    @idStandDestino  INT,
    @idColaborador   INT,
    @Observacoes     VARCHAR(500) = NULL,
    @idTransferencia INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Msg NVARCHAR(2048), @Agora DATETIME = GETDATE(), @EstadoVeiculo VARCHAR(30), @idStandOrigem INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial, @idStandOrigem = idStand
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        IF @EstadoVeiculo IS NULL
            THROW 51501, 'Veiculo inexistente.', 1;
        IF @EstadoVeiculo <> 'Disponivel'
        BEGIN
            SET @Msg = CONCAT('So se transfere um veiculo Disponivel (estado atual: ', @EstadoVeiculo, ').');
            THROW 51502, @Msg, 1;
        END;
        IF NOT EXISTS (SELECT 1 FROM dbo.Stand WHERE idStand = @idStandDestino)
            THROW 51503, 'Stand de destino inexistente.', 1;
        IF @idStandDestino = @idStandOrigem
            THROW 51504, 'O stand de destino e igual ao stand onde o veiculo ja se encontra.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Colaborador WHERE idColaborador = @idColaborador)
            THROW 51505, 'Colaborador inexistente.', 1;

        -- Verificar se existem test-drives ativos

        IF EXISTS (
            SELECT 1
            FROM dbo.TestDrive
            WHERE idVeiculo = @idVeiculo
              AND EstadoTestDrive IN ('Pendente', 'Confirmado')
        )
            THROW 51506, 'O veiculo possui test-drives ativos.', 1;

        INSERT INTO dbo.Transferencia
            (DataPedido, DataSaida, DataChegada, EstadoTransferencia, Observacoes,
             idVeiculo, idStandOrigem, idStandDestino, idColaborador)
        VALUES
            (@Agora, @Agora, NULL, 'EmTransito', @Observacoes,
             @idVeiculo, @idStandOrigem, @idStandDestino, @idColaborador);

        SET @idTransferencia = SCOPE_IDENTITY();

        UPDATE dbo.Veiculo SET EstadoComercial = 'EmTransferencia' WHERE idVeiculo = @idVeiculo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* --------------------------
    CONCLUIR TRANSFERENCIA
----------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_ConcluirTransferencia
    @idTransferencia INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @idVeiculo INT, @EstadoTransf VARCHAR(30), @idOrigem INT, @idDestino INT,
            @EstadoVeiculo VARCHAR(30), @idStandAtual INT;

    BEGIN TRY
        SELECT @idVeiculo = idVeiculo FROM dbo.Transferencia WHERE idTransferencia = @idTransferencia;
        IF @idVeiculo IS NULL
            THROW 51601, 'Transferencia inexistente.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial, @idStandAtual = idStand
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        SELECT @EstadoTransf = EstadoTransferencia, @idOrigem = idStandOrigem, @idDestino = idStandDestino
        FROM dbo.Transferencia WITH (UPDLOCK)
        WHERE idTransferencia = @idTransferencia;

        IF @EstadoTransf <> 'EmTransito'
            THROW 51602, 'So e possivel concluir uma transferencia que esteja EmTransito.', 1;
        IF @EstadoVeiculo <> 'EmTransferencia' OR @idStandAtual <> @idOrigem
            THROW 51603, 'Inconsistencia: o estado/localizacao do veiculo nao corresponde a transferencia.', 1;

        UPDATE dbo.Transferencia
        SET EstadoTransferencia = 'Concluida', DataChegada = GETDATE()
        WHERE idTransferencia = @idTransferencia;

        UPDATE dbo.Veiculo
        SET idStand = @idDestino, EstadoComercial = 'Disponivel'
        WHERE idVeiculo = @idVeiculo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* --------------------------
    CANCELAR TRANSFERENCIA
----------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_CancelarTransferencia
    @idTransferencia INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @idVeiculo INT, @EstadoTransf VARCHAR(30), @EstadoVeiculo VARCHAR(30);

    BEGIN TRY
        SELECT @idVeiculo = idVeiculo FROM dbo.Transferencia WHERE idTransferencia = @idTransferencia;
        IF @idVeiculo IS NULL
            THROW 51701, 'Transferencia inexistente.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        SELECT @EstadoTransf = EstadoTransferencia
        FROM dbo.Transferencia WITH (UPDLOCK)
        WHERE idTransferencia = @idTransferencia;

        IF @EstadoTransf <> 'EmTransito'
            THROW 51702, 'So e possivel cancelar uma transferencia que esteja EmTransito.', 1;

        UPDATE dbo.Transferencia SET EstadoTransferencia = 'Cancelada' WHERE idTransferencia = @idTransferencia;

        IF @EstadoVeiculo = 'EmTransferencia'
            UPDATE dbo.Veiculo SET EstadoComercial = 'Disponivel' WHERE idVeiculo = @idVeiculo;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* ------------------
    REALIZAR VENDA
--------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_RealizarVenda
    @idVeiculo          INT,
    @idCliente          INT,
    @idColaborador      INT,
    @idProposta         INT           = NULL,
    @idRetoma           INT           = NULL,
    @idReserva          INT           = NULL,
    @Desconto           DECIMAL(12,2) = 0,
    @MetodoPagamento    VARCHAR(50)   = NULL,
    @ValorPagamento     DECIMAL(12,2) = 0,
    @EntidadeFinanceira VARCHAR(100)  = NULL,
    @ValorFinanciado    DECIMAL(12,2) = 0,
    @NumeroPrestacoes   INT           = NULL,
    @TaxaJuro           DECIMAL(5,2)  = NULL,
    @idVenda            INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Msg NVARCHAR(2048);
    DECLARE @Agora DATETIME = GETDATE(), @Hoje DATE = CAST(GETDATE() AS DATE);
    DECLARE @EstadoVeiculo VARCHAR(30), @idStand INT, @PrecoVeiculo DECIMAL(12,2);
    DECLARE @PrecoBase DECIMAL(12,2), @ValorRetoma DECIMAL(12,2) = 0, @PrecoFinal DECIMAL(12,2);
    DECLARE @PropCliente INT, @PropVeiculo INT, @PropEstado VARCHAR(30), @PropValidade DATE, @PropRetoma INT,
            @PropPrecoBase DECIMAL(12,2), @PropDesconto DECIMAL(12,2), @PropValorRetoma DECIMAL(12,2);
    DECLARE @RetCliente INT, @RetEstado VARCHAR(30);

    BEGIN TRY
        IF @Desconto < 0 OR @ValorPagamento < 0 OR @ValorFinanciado < 0
            THROW 51801, 'Desconto, pagamento e financiamento nao podem ser negativos.', 1;

        BEGIN TRANSACTION;

        -- 1. Bloqueio e validacao do veiculo
        SELECT @EstadoVeiculo = EstadoComercial, @idStand = idStand, @PrecoVeiculo = Preco
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        IF @EstadoVeiculo IS NULL
            THROW 51802, 'Veiculo inexistente.', 1;
        IF @EstadoVeiculo = 'Vendido'
            THROW 51803, 'O veiculo ja foi vendido.', 1;
        IF @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
        BEGIN
            SET @Msg = CONCAT('O veiculo nao esta disponivel para venda (estado atual: ', @EstadoVeiculo, ').');
            THROW 51804, @Msg, 1;
        END;

        -- 2. Cliente, colaborador e reservas
        IF NOT EXISTS (SELECT 1 FROM dbo.Cliente WHERE idCliente = @idCliente)
            THROW 51805, 'Cliente inexistente.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.Colaborador WHERE idColaborador = @idColaborador)
            THROW 51806, 'Colaborador inexistente.', 1;

        IF EXISTS (SELECT 1 FROM dbo.Reserva r
                   WHERE r.idVeiculo = @idVeiculo
                     AND r.idCliente <> @idCliente
                     AND r.EstadoReserva IN ('Pendente', 'Confirmada')
                     AND r.DataFim >= @Agora)
            THROW 51807, 'O veiculo esta reservado por outro cliente.', 1;

        IF @idReserva IS NOT NULL
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM dbo.Reserva
                           WHERE idReserva = @idReserva AND idVeiculo = @idVeiculo AND idCliente = @idCliente
                             AND EstadoReserva IN ('Pendente', 'Confirmada'))
                THROW 51808, 'A reserva indicada nao existe, esta inativa ou nao pertence a este cliente e veiculo.', 1;
        END
        ELSE
        BEGIN
            SELECT TOP (1) @idReserva = idReserva
            FROM dbo.Reserva
            WHERE idVeiculo = @idVeiculo AND idCliente = @idCliente
              AND EstadoReserva IN ('Pendente', 'Confirmada') AND DataFim >= @Agora
            ORDER BY DataInicio;
        END;

        -- 3. Proposta comercial (quando aplicavel)
        IF @idProposta IS NOT NULL
        BEGIN
            SELECT @PropCliente = idCliente, @PropVeiculo = idVeiculo, @PropEstado = EstadoProposta,
                   @PropValidade = DataValidade, @PropRetoma = idRetoma, @PropPrecoBase = PrecoBase,
                   @PropDesconto = Desconto, @PropValorRetoma = ValorRetoma
            FROM dbo.PropostaComercial WITH (UPDLOCK)
            WHERE idProposta = @idProposta;

            IF @PropCliente IS NULL
                THROW 51809, 'Proposta inexistente.', 1;
            IF @PropCliente <> @idCliente OR @PropVeiculo <> @idVeiculo
                THROW 51810, 'A proposta nao corresponde a este cliente e veiculo.', 1;
            IF @PropEstado <> 'Aceite'
            BEGIN
                SET @Msg = CONCAT('A proposta nao esta ativa (estado atual: ', @PropEstado, ').');
                THROW 51811, @Msg, 1;
            END;
            IF @PropValidade < @Hoje
            BEGIN
                SET @Msg = CONCAT('A proposta esta fora do prazo de validade (expirou em ',
                                  CONVERT(VARCHAR(10), @PropValidade, 23), ').');
                THROW 51812, @Msg, 1;
            END;

            SET @PrecoBase   = @PropPrecoBase;
            SET @Desconto    = @PropDesconto;
            SET @ValorRetoma = @PropValorRetoma;

            IF @idRetoma IS NULL
                SET @idRetoma = @PropRetoma;
            ELSE IF @PropRetoma IS NULL OR @PropRetoma <> @idRetoma
                THROW 51813, 'A retoma indicada nao corresponde a retoma da proposta.', 1;
        END
        ELSE
            SET @PrecoBase = @PrecoVeiculo;

        -- 4. Retoma (quando aplicavel)
        IF @idRetoma IS NOT NULL
        BEGIN
            SELECT @RetCliente = idCliente, @RetEstado = EstadoRetoma
            FROM dbo.Retoma WITH (UPDLOCK)
            WHERE idRetoma = @idRetoma;

            IF @RetCliente IS NULL
                THROW 51814, 'Retoma inexistente.', 1;
            IF @RetCliente <> @idCliente
                THROW 51815, 'A retoma pertence a outro cliente.', 1;
            IF @RetEstado NOT IN ('Aceite', 'Integrada')
                THROW 51816, 'A retoma ainda nao foi aceite.', 1;
            IF EXISTS (SELECT 1 FROM dbo.Venda WHERE idRetoma = @idRetoma)
                THROW 51817, 'A retoma ja esta associada a outra venda.', 1;

            IF @idProposta IS NULL
                SELECT TOP (1) @ValorRetoma = ValorAvaliacao
                FROM dbo.AvaliacaoRetoma
                WHERE idRetoma = @idRetoma AND Resultado = 'Favoravel'
                ORDER BY DataAvaliacao DESC, idAvaliacao DESC;
        END;

        -- 5. Preco final e validacao do pagamento
        SET @PrecoFinal = @PrecoBase - @Desconto - @ValorRetoma;

        IF @PrecoFinal < 0
            THROW 51818, 'O desconto e o valor da retoma excedem o preco base.', 1;
        IF @ValorFinanciado > 0 AND (@EntidadeFinanceira IS NULL OR ISNULL(@NumeroPrestacoes, 0) <= 0)
            THROW 51819, 'Para financiar e obrigatorio indicar a entidade financeira e o numero de prestacoes.', 1;
        IF @ValorPagamento > 0 AND @MetodoPagamento IS NULL
            THROW 51820, 'Indique o metodo de pagamento.', 1;
        IF @ValorPagamento + @ValorFinanciado <> @PrecoFinal
        BEGIN
            SET @Msg = CONCAT('Pagamento (', @ValorPagamento, ') + financiamento (', @ValorFinanciado,
                              ') tem de ser igual ao preco final (', @PrecoFinal, ').');
            THROW 51821, @Msg, 1;
        END;

        -- 6. Registo da venda
        INSERT INTO dbo.Venda
            (DataVenda, PrecoBase, Desconto, ValorRetoma, PrecoFinal,
             idCliente, idVeiculo, idColaborador, idStand, idProposta, idRetoma, idReserva)
        VALUES
            (@Agora, @PrecoBase, @Desconto, @ValorRetoma, @PrecoFinal,
             @idCliente, @idVeiculo, @idColaborador, @idStand, @idProposta, @idRetoma, @idReserva);

        SET @idVenda = SCOPE_IDENTITY();

        -- 7. Atualizacao do veiculo / stock
        UPDATE dbo.Veiculo SET EstadoComercial = 'Vendido' WHERE idVeiculo = @idVeiculo;

        -- 8. Reservas
        IF @idReserva IS NOT NULL
            UPDATE dbo.Reserva SET EstadoReserva = 'Concluida' WHERE idReserva = @idReserva;

        UPDATE dbo.Reserva
        SET EstadoReserva = 'Cancelada'
        WHERE idVeiculo = @idVeiculo
          AND EstadoReserva IN ('Pendente', 'Confirmada')
          AND idReserva <> ISNULL(@idReserva, 0);

        -- Cancelar os test-drives ativos do veiculo vendido

        UPDATE dbo.TestDrive
        SET EstadoTestDrive = 'Cancelado'
        WHERE idVeiculo = @idVeiculo
          AND EstadoTestDrive IN ('Pendente', 'Confirmado');

        -- 9. Propostas
        IF @idProposta IS NOT NULL
            UPDATE dbo.PropostaComercial
            SET EstadoProposta = 'Convertida'
            WHERE idProposta = @idProposta
              AND EstadoProposta = 'Aceite';

        UPDATE dbo.PropostaComercial
        SET EstadoProposta = 'Recusada'
        WHERE idVeiculo = @idVeiculo
          AND EstadoProposta = 'Pendente'
          AND idProposta <> ISNULL(@idProposta, 0);

        -- 10. Pagamento e financiamento
        IF @ValorPagamento > 0
            INSERT INTO dbo.Pagamento
                (DataPagamento, Valor, MetodoPagamento, EstadoPagamento, Referencia, idVenda)
            VALUES
                (@Agora, @ValorPagamento, @MetodoPagamento, 'Confirmado', NULL, @idVenda);

        IF @ValorFinanciado > 0
            INSERT INTO dbo.Financiamento
                (EntidadeFinanceira, ValorFinanciado, NumeroPrestacoes, TaxaJuro,
                 DataFinanciamento, EstadoFinanciamento, idVenda)
            VALUES
                (@EntidadeFinanceira, @ValorFinanciado, @NumeroPrestacoes, @TaxaJuro,
                 @Hoje, 'Aprovado', @idVenda);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO
/* ------------------------
    AGENDAR TEST-DRIVE
--------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_AgendarTestDrive
    @idCliente INT,
    @idVeiculo INT,
    @idColaborador INT,
    @DataInicio DATETIME,
    @DataFim DATETIME,
    @Observacoes VARCHAR(500) = NULL,
    @idTestDrive INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @EstadoVeiculo VARCHAR(30), @idStand INT;

    BEGIN TRY

        IF @DataInicio IS NULL OR @DataFim IS NULL
           OR @DataFim <= @DataInicio
            THROW 52101, 'Periodo de test-drive invalido.', 1;

        IF @DataInicio < GETDATE()
            THROW 52102, 'Nao se pode agendar um test-drive no passado.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial,
               @idStand = idStand
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        IF @EstadoVeiculo IS NULL
            THROW 52103, 'Veiculo inexistente.', 1;

        IF @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
            THROW 52104, 'Veiculo indisponivel para test-drive.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.Cliente
            WHERE idCliente = @idCliente
        )
            THROW 52105, 'Cliente inexistente.', 1;

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.Colaborador WITH (UPDLOCK, HOLDLOCK)
            WHERE idColaborador = @idColaborador
              AND idStand = @idStand
        )
            THROW 52106, 'Colaborador inexistente ou de outro stand.', 1;

        INSERT INTO dbo.TestDrive
            (DataInicio, DataFim, EstadoTestDrive,
             Observacoes, idCliente, idVeiculo,
             idColaborador, idStand)
        VALUES
            (@DataInicio, @DataFim, 'Pendente',
             @Observacoes, @idCliente, @idVeiculo,
             @idColaborador, @idStand);

        SET @idTestDrive = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END
GO

/* --------------------------
    CRIAR PROPOSTA COMERCIAL
----------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_CriarProposta
    @idCliente INT,
    @idVeiculo INT,
    @idColaborador INT,
    @DataValidade DATE,
    @Desconto DECIMAL(12,2) = 0,
    @idRetoma INT = NULL,
    @CondicoesPagamento VARCHAR(500) = NULL,
    @idProposta INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoje DATE = CAST(GETDATE() AS DATE);

    DECLARE @EstadoVeiculo VARCHAR(30),
            @idStand INT,
            @PrecoBase DECIMAL(12,2),
            @ValorRetoma DECIMAL(12,2) = 0,
            @PrecoFinal DECIMAL(12,2);

    BEGIN TRY

        IF @DataValidade IS NULL OR @DataValidade < @Hoje
            THROW 52201, 'Data de validade invalida.', 1;

        IF @Desconto IS NULL OR @Desconto < 0
            THROW 52202, 'O desconto nao pode ser negativo ou NULL.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial,
               @idStand = idStand,
               @PrecoBase = Preco
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        IF @EstadoVeiculo IS NULL
            THROW 52203, 'Veiculo inexistente.', 1;

        IF @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
            THROW 52204, 'Veiculo indisponivel para proposta.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.Cliente
            WHERE idCliente = @idCliente
        )
            THROW 52205, 'Cliente inexistente.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.Colaborador
            WHERE idColaborador = @idColaborador
              AND idStand = @idStand
        )
            THROW 52206, 'Colaborador inexistente ou de outro stand.', 1;

        IF @idRetoma IS NOT NULL
        BEGIN

            IF NOT EXISTS (
                SELECT 1
                FROM dbo.Retoma WITH (UPDLOCK, HOLDLOCK)
                WHERE idRetoma = @idRetoma
                  AND idCliente = @idCliente
                  AND EstadoRetoma IN ('Aceite', 'Integrada')
            )
                THROW 52207, 'A retoma nao e valida para este cliente.', 1;

            IF EXISTS (
                SELECT 1 FROM dbo.Venda
                WHERE idRetoma = @idRetoma
            )
                THROW 52208, 'A retoma ja esta associada a uma venda.', 1;

            SET @ValorRetoma = NULL;

            SELECT TOP (1) @ValorRetoma = ValorAvaliacao
            FROM dbo.AvaliacaoRetoma
            WHERE idRetoma = @idRetoma
              AND Resultado = 'Favoravel'
            ORDER BY DataAvaliacao DESC, idAvaliacao DESC;

            IF @ValorRetoma IS NULL OR @ValorRetoma <= 0
                THROW 52209, 'Nao existe uma avaliacao favoravel valida.', 1;

        END

        SET @PrecoFinal = @PrecoBase - @Desconto - @ValorRetoma;

        IF @PrecoFinal < 0
            THROW 52210, 'O desconto e a retoma excedem o preco base.', 1;

        INSERT INTO dbo.PropostaComercial
            (DataProposta, DataValidade, PrecoBase,
             Desconto, ValorRetoma, PrecoFinal,
             CondicoesPagamento, EstadoProposta,
             idCliente, idVeiculo, idColaborador,
             idStand, idRetoma)
        VALUES
            (@Hoje, @DataValidade, @PrecoBase,
             @Desconto, @ValorRetoma, @PrecoFinal,
             @CondicoesPagamento, 'Pendente',
             @idCliente, @idVeiculo, @idColaborador,
             @idStand, @idRetoma);

        SET @idProposta = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END
GO

/* --------------------------------
    ALTERAR ESTADO DA PROPOSTA
----------------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_AlterarEstadoProposta
    @idProposta INT,
    @NovoEstado VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @EstadoAtual VARCHAR(30),
            @DataValidade DATE,
            @idVeiculo INT,
            @EstadoVeiculo VARCHAR(30);

    BEGIN TRY

        IF @NovoEstado IS NULL
           OR @NovoEstado NOT IN ('Aceite', 'Recusada')
            THROW 52301, 'So e possivel aceitar ou recusar uma proposta.', 1;

        SELECT @idVeiculo = idVeiculo
        FROM dbo.PropostaComercial
        WHERE idProposta = @idProposta;

        IF @idVeiculo IS NULL
            THROW 52302, 'Proposta inexistente.', 1;

        BEGIN TRANSACTION;

        SELECT @EstadoVeiculo = EstadoComercial
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        SELECT @EstadoAtual = EstadoProposta,
               @DataValidade = DataValidade
        FROM dbo.PropostaComercial WITH (UPDLOCK)
        WHERE idProposta = @idProposta;

        IF @EstadoAtual IS NULL
            THROW 52302, 'Proposta inexistente.', 1;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.TransicaoEstado
            WHERE Entidade = 'PropostaComercial'
              AND EstadoOrigem = @EstadoAtual
              AND EstadoDestino = @NovoEstado
        )
            THROW 52303, 'Transicao de estado nao permitida.', 1;

        IF @NovoEstado = 'Aceite'
        BEGIN

            IF @DataValidade < CAST(GETDATE() AS DATE)
                THROW 52304, 'A proposta ultrapassou a data de validade.', 1;

            IF @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
                THROW 52305, 'O veiculo ja nao esta disponivel.', 1;

        END

        UPDATE dbo.PropostaComercial
        SET EstadoProposta = @NovoEstado
        WHERE idProposta = @idProposta;

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END
GO

/* -------------------------------
    ALTERAR ESTADO DO TEST-DRIVE
---------------------------------- */

CREATE OR ALTER PROCEDURE dbo.sp_AlterarEstadoTestDrive
    @idTestDrive INT,
    @NovoEstado VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @idVeiculo INT,
            @EstadoAtual VARCHAR(30),
            @EstadoVeiculo VARCHAR(30);

    BEGIN TRY

        IF @NovoEstado IS NULL
           OR @NovoEstado NOT IN
              ('Confirmado', 'Cancelado', 'Realizado')
            THROW 52401, 'Estado de test-drive invalido.', 1;

        SELECT @idVeiculo = idVeiculo
        FROM dbo.TestDrive
        WHERE idTestDrive = @idTestDrive;

        IF @idVeiculo IS NULL
            THROW 52402, 'Test-drive inexistente.', 1;

        BEGIN TRANSACTION;

        -- Bloquear primeiro o veiculo

        SELECT @EstadoVeiculo = EstadoComercial
        FROM dbo.Veiculo WITH (UPDLOCK, HOLDLOCK)
        WHERE idVeiculo = @idVeiculo;

        -- Consultar o estado atual do test-drive

        SELECT @EstadoAtual = EstadoTestDrive
        FROM dbo.TestDrive WITH (UPDLOCK)
        WHERE idTestDrive = @idTestDrive;

        IF @EstadoAtual IS NULL
            THROW 52402, 'Test-drive inexistente.', 1;

        -- Validar a transicao de estado

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.TransicaoEstado
            WHERE Entidade = 'TestDrive'
              AND EstadoOrigem = @EstadoAtual
              AND EstadoDestino = @NovoEstado
        )
            THROW 52403, 'Transicao de estado nao permitida.', 1;

        -- Confirmar a disponibilidade do veiculo

        IF @NovoEstado IN ('Confirmado', 'Realizado')
           AND @EstadoVeiculo NOT IN ('Disponivel', 'Reservado')
            THROW 52404, 'O veiculo nao esta disponivel.', 1;

        -- Atualizar o estado

        UPDATE dbo.TestDrive
        SET EstadoTestDrive = @NovoEstado
        WHERE idTestDrive = @idTestDrive;

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END
GO