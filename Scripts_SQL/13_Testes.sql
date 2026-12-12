USE GestaoStands;
GO

/* ==========================================
   1. TESTES DE SEGURANCA

   Objetivo: verificar as permissoes atribuidas
   aos diferentes perfis de utilizacao.

   EXECUTE AS USER - Simula outro utilizador.
   REVERT - Regressa ao utilizador original.

   Executar os testes individualmente.
========================================== */


/* -----------------------------------------
   1.1 PERFIL VENDEDOR - JOAO FERREIRA
----------------------------------------- */

-- Objetivo: verificar se o vendedor pode consultar veiculos.
-- Resultado esperado: apresentacao de 10 veiculos.

EXECUTE AS USER = 'joao.ferreira';

SELECT TOP 10 * FROM dbo.Veiculo;

REVERT;
GO


-- Objetivo: verificar se o vendedor esta impedido
-- de consultar informacao financeira.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'joao.ferreira';

SELECT * FROM dbo.Pagamento;

REVERT;
GO


-- Objetivo: impedir a alteracao direta do preco dos veiculos.
-- Resultado esperado: erro 229 - UPDATE recusado.
-- A condicao 1 = 0 impede a alteracao efetiva dos dados.

EXECUTE AS USER = 'joao.ferreira';

UPDATE dbo.Veiculo
SET Preco = 1
WHERE idVeiculo = 1 AND 1 = 0;

REVERT;
GO


/* -----------------------------------------
   1.2 EXECUCAO DE STORED PROCEDURES
       PELO VENDEDOR
----------------------------------------- */

-- Objetivo: demonstrar que o vendedor pode criar
-- uma reserva atraves de uma stored procedure,
-- mesmo sem permissao de INSERT direto na tabela.
-- Resultado esperado: reserva criada com estado Pendente.
-- O ROLLBACK desfaz as alteracoes realizadas.

EXECUTE AS USER = 'joao.ferreira';

DECLARE @idReserva INT;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarReserva
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = '2030-03-10 09:00',
        @DataFim = '2030-03-12 18:00',
        @idReserva = @idReserva OUTPUT;

    SELECT * FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO


-- Objetivo: verificar se o vendedor esta impedido
-- de realizar transferencias entre stands.
-- Resultado esperado: erro 229 - EXECUTE recusado.

EXECUTE AS USER = 'joao.ferreira';

DECLARE @idTransferencia INT;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarTransferencia
        @idVeiculo = 1,
        @idStandDestino = 2,
        @idColaborador = 1,
        @idTransferencia = @idTransferencia OUTPUT;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO


/* -----------------------------------------
   1.3 PERFIL TECNICO - ANDRE MARTINS
----------------------------------------- */

-- Objetivo: verificar se o tecnico pode consultar
-- a informacao dos pontos de carregamento.
-- Resultado esperado: apresentacao dos pontos existentes.

EXECUTE AS USER = 'andre.martins';

SELECT * FROM dbo.PontoCarregamento;

REVERT;
GO


-- Objetivo: proteger os dados pessoais dos clientes
-- contra acessos nao autorizados pelo tecnico.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'andre.martins';

SELECT * FROM dbo.Cliente;

REVERT;
GO


-- Objetivo: impedir o acesso do tecnico
-- a informacao sobre financiamentos.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'andre.martins';

SELECT * FROM dbo.Financiamento;

REVERT;
GO


/* -----------------------------------------
   1.4 PERFIL ADMINISTRATIVO - SOFIA GOMES
----------------------------------------- */

-- Objetivo: verificar se o administrativo pode
-- consultar os pagamentos efetuados.
-- Resultado esperado: apresentacao de 10 pagamentos.

EXECUTE AS USER = 'sofia.gomes';

SELECT TOP 10 * FROM dbo.Pagamento;

REVERT;
GO


-- Objetivo: verificar se o administrativo pode
-- consultar os financiamentos das vendas.
-- Resultado esperado: apresentacao de 10 financiamentos,
-- caso existam pelo menos 10 registos.

EXECUTE AS USER = 'sofia.gomes';

SELECT TOP 10 * FROM dbo.Financiamento;

REVERT;
GO


-- Objetivo: impedir o acesso do administrativo
-- aos registos de auditoria das vendas.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'sofia.gomes';

SELECT * FROM dbo.AuditoriaVenda;

REVERT;
GO


-- Objetivo: impedir a alteracao direta
-- dos valores dos pagamentos.
-- Resultado esperado: erro 229 - UPDATE recusado.
-- A condicao 1 = 0 impede a alteracao efetiva dos dados.

EXECUTE AS USER = 'sofia.gomes';

UPDATE dbo.Pagamento
SET Valor = 1
WHERE 1 = 0;

REVERT;
GO


/* -----------------------------------------
   1.5 PERFIL GESTOR DE STAND - MARTA LOPES
----------------------------------------- */

-- Objetivo: verificar se o gestor pode consultar
-- a informacao comercial das vendas.
-- Resultado esperado: apresentacao de 10 vendas.

EXECUTE AS USER = 'marta.lopes';

SELECT TOP 10 * FROM dbo.Venda;

REVERT;
GO


-- Objetivo: verificar se o gestor pode realizar
-- transferencias de veiculos entre stands.
-- Resultado esperado: transferencia criada
-- com estado EmTransito.
-- O ROLLBACK desfaz as alteracoes realizadas.

EXECUTE AS USER = 'marta.lopes';

DECLARE @idTransferencia INT;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarTransferencia
        @idVeiculo = 1,
        @idStandDestino = 2,
        @idColaborador = 1,
        @idTransferencia = @idTransferencia OUTPUT;

    SELECT * FROM dbo.Transferencia
    WHERE idTransferencia = @idTransferencia;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO


-- Objetivo: impedir o gestor de consultar
-- os registos de auditoria das vendas.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'marta.lopes';

SELECT * FROM dbo.AuditoriaVenda;

REVERT;
GO


-- Objetivo: impedir a alteracao direta
-- dos precos dos veiculos pelo gestor.
-- Resultado esperado: erro 229 - UPDATE recusado.
-- A condicao 1 = 0 impede a alteracao efetiva dos dados.

EXECUTE AS USER = 'marta.lopes';

UPDATE dbo.Veiculo
SET Preco = 1
WHERE 1 = 0;

REVERT;
GO


/* -----------------------------------------
   1.6 PERFIL DIRETOR REGIONAL - RICARDO COSTA
----------------------------------------- */

-- Objetivo: verificar se o diretor regional pode
-- consultar os stands da empresa.
-- Resultado esperado: apresentacao dos 6 stands.

EXECUTE AS USER = 'ricardo.costa';

SELECT * FROM dbo.Stand;

REVERT;
GO


-- Objetivo: verificar se o diretor regional pode
-- analisar o desempenho comercial dos stands.
-- Resultado esperado: numero de vendas e valor
-- total das vendas por stand.
-- Nota: nesta implementacao nao existe restricao por regiao.

EXECUTE AS USER = 'ricardo.costa';

SELECT s.Nome AS Stand,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotal
FROM dbo.Stand s
INNER JOIN dbo.Venda v
    ON s.idStand = v.idStand
GROUP BY s.Nome;

REVERT;
GO


-- Objetivo: impedir o acesso do diretor regional
-- aos registos de auditoria.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'ricardo.costa';

SELECT * FROM dbo.AuditoriaVenda;

REVERT;
GO


-- Objetivo: impedir a eliminacao direta
-- de veiculos pelo diretor regional.
-- Resultado esperado: erro 229 - DELETE recusado.
-- A condicao 1 = 0 impede a eliminacao efetiva dos dados.

EXECUTE AS USER = 'ricardo.costa';

DELETE FROM dbo.Veiculo
WHERE 1 = 0;

REVERT;
GO


/* -----------------------------------------
   1.7 PERFIL DIRETOR GERAL - PEDRO SANTOS
----------------------------------------- */

-- Objetivo: verificar se o diretor geral possui
-- permissao para consultar a auditoria das vendas.
-- Resultado esperado: apresentacao de 10 registos.

EXECUTE AS USER = 'pedro.santos';

SELECT TOP 10 * FROM dbo.AuditoriaVenda;

REVERT;
GO


-- Objetivo: verificar se o diretor geral pode
-- analisar o desempenho global da empresa.
-- Resultado esperado: total de vendas,
-- valor total e valor medio das vendas.

EXECUTE AS USER = 'pedro.santos';

SELECT COUNT(*) AS TotalVendas,
       SUM(PrecoFinal) AS ValorTotalVendas,
       AVG(PrecoFinal) AS ValorMedioVenda
FROM dbo.Venda;

REVERT;
GO


-- Objetivo: verificar se o diretor geral pode
-- consultar o historico de alteracoes dos veiculos.
-- Resultado esperado: apresentacao de 10 registos.

EXECUTE AS USER = 'pedro.santos';

SELECT TOP 10 * FROM dbo.HistoricoVeiculo;

REVERT;
GO


-- Objetivo: garantir que o diretor geral pode
-- consultar a auditoria, mas nao eliminar os seus registos.
-- Resultado esperado: erro 229 - DELETE recusado.
-- A condicao 1 = 0 impede a eliminacao efetiva dos dados.

EXECUTE AS USER = 'pedro.santos';

DELETE FROM dbo.AuditoriaVenda
WHERE 1 = 0;

REVERT;
GO


/* -----------------------------------------
   1.8 PERFIL ADMINISTRADORA - ANA SILVA
----------------------------------------- */

-- Objetivo: verificar se a administradora possui
-- acesso aos dados pessoais dos clientes.
-- Resultado esperado: apresentacao de 10 clientes.

EXECUTE AS USER = 'ana.silva';

SELECT TOP 10 * FROM dbo.Cliente;

REVERT;
GO


-- Objetivo: verificar se a administradora pode
-- consultar os registos de auditoria.
-- Resultado esperado: apresentacao de 10 registos.

EXECUTE AS USER = 'ana.silva';

SELECT TOP 10 * FROM dbo.AuditoriaVenda;

REVERT;
GO


-- Objetivo: demonstrar que a administradora,
-- pertencente a role db_owner, pode alterar
-- diretamente os dados das tabelas.
-- Resultado esperado: veiculo 1 com preco de 40000.
-- O ROLLBACK repoe o preco original e desfaz
-- os registos de historico gerados pela alteracao.

EXECUTE AS USER = 'ana.silva';

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Veiculo
    SET Preco = 40000
    WHERE idVeiculo = 1;

    SELECT idVeiculo, Preco
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO


-- Objetivo: demonstrar que a administradora
-- possui permissoes para criar objetos na base de dados.
-- Resultado esperado: criacao de uma tabela
-- e apresentacao de um registo com idTeste = 1.
-- O ROLLBACK desfaz a criacao da tabela e do registo.

EXECUTE AS USER = 'ana.silva';

BEGIN TRY
    BEGIN TRANSACTION;

    CREATE TABLE dbo.TesteSeguranca
    (
        idTeste INT PRIMARY KEY
    );

    INSERT INTO dbo.TesteSeguranca
    VALUES (1);

    SELECT * FROM dbo.TesteSeguranca;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO


/* -----------------------------------------
   1.9 SEGUNDO VENDEDOR - MIGUEL SOUSA
----------------------------------------- */

-- Objetivo: demonstrar que dois utilizadores
-- pertencentes a mesma role possuem as mesmas
-- permissoes atribuidas atraves dessa role.
-- Resultado esperado: identificacao do utilizador
-- miguel.sousa e apresentacao de 10 veiculos.

EXECUTE AS USER = 'miguel.sousa';

SELECT USER_NAME() AS UtilizadorAtual;

SELECT TOP 10 * FROM dbo.Veiculo;

REVERT;
GO


-- Objetivo: confirmar que o segundo vendedor
-- possui as mesmas restricoes financeiras que o primeiro.
-- Resultado esperado: erro 229 - SELECT recusado.

EXECUTE AS USER = 'miguel.sousa';

SELECT * FROM dbo.Pagamento;

REVERT;
GO


/* ==========================================
   1.10 TESTE DE AUTENTICACAO REAL

   Objetivo: demonstrar a autenticacao de um
   login SQL Server e as respetivas permissoes
   na base de dados GestaoStands.

   Procedimento:
   1. Abrir uma nova ligacao ao servidor.
   2. Selecionar SQL Server Authentication.
   3. Introduzir o login joao.ferreira.
   4. Introduzir a respetiva palavra-passe.
   5. Executar os seguintes comandos:

   USE GestaoStands;
   GO

   SELECT SUSER_SNAME() AS LoginAtual,
          USER_NAME() AS UtilizadorAtual;

   SELECT TOP 10 * FROM dbo.Veiculo;
   GO

   Resultado esperado:
   - LoginAtual: joao.ferreira.
   - UtilizadorAtual: joao.ferreira.
   - Apresentacao de 10 veiculos.

   Este teste demonstra a diferenca entre
   autenticacao e autorizacao.
========================================== */

/* ==========================================
   2. TESTES DE INTEGRIDADE DOS DADOS

   Executar o ficheiro:
   12_ValidacaoRestricoes.sql

   Esse ficheiro contem os 18 testes de
   PRIMARY KEY, FOREIGN KEY, UNIQUE,
   NOT NULL e CHECK.
========================================== */

/* ==========================================
   3. TESTES DAS STORED PROCEDURES
========================================== */

USE GestaoStands;
GO

/* -----------------------------------------
   3.1 CRIAR, CONFIRMAR E CANCELAR RESERVA
----------------------------------------- */

-- Objetivo: verificar o ciclo de vida de uma reserva.
-- Resultado esperado:
-- 1. Reserva criada com estado Pendente.
-- 2. Veiculo passa para Reservado.
-- 3. Reserva passa para Confirmada.
-- 4. Reserva passa para Cancelada.
-- 5. Veiculo regressa a Disponivel.

DECLARE @idReserva INT;
DECLARE @DataInicio DATETIME;
DECLARE @DataFim DATETIME;

SET @DataInicio = DATEADD(DAY, 1, GETDATE());
SET @DataFim = DATEADD(DAY, 3, GETDATE());

BEGIN TRY
    BEGIN TRANSACTION;

    -- Criar a reserva

    EXEC dbo.sp_CriarReserva
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @DataInicio,
        @DataFim = @DataFim,
        @idReserva = @idReserva OUTPUT;

    SELECT idReserva, EstadoReserva
    FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    SELECT idVeiculo, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    -- Confirmar a reserva

    EXEC dbo.sp_AlterarEstadoReserva
        @idReserva = @idReserva,
        @NovoEstado = 'Confirmada';

    SELECT idReserva, EstadoReserva
    FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    -- Cancelar a reserva

    EXEC dbo.sp_AlterarEstadoReserva
        @idReserva = @idReserva,
        @NovoEstado = 'Cancelada';

    SELECT idReserva, EstadoReserva
    FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    SELECT idVeiculo, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    -- Desfazer todas as alteracoes do teste

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.2 RESERVA COM PERIODO INVALIDO
----------------------------------------- */

-- Objetivo: impedir uma reserva cuja data de fim
-- seja anterior a data de inicio.
-- Procedure testada: sp_CriarReserva.
-- Resultado esperado: erro 51101.

DECLARE @idReserva INT;
DECLARE @DataInicio DATETIME;
DECLARE @DataFim DATETIME;

SET @DataInicio = DATEADD(DAY, 5, GETDATE());
SET @DataFim = DATEADD(DAY, 2, GETDATE());

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarReserva
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @DataInicio,
        @DataFim = @DataFim,
        @idReserva = @idReserva OUTPUT;

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a reserva nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.3 CRIAR E CONCLUIR TRANSFERENCIA
----------------------------------------- */

-- Objetivo: verificar se a transferencia altera
-- corretamente o estado e a localizacao do veiculo.
-- Resultado esperado:
-- 1. Transferencia criada com estado EmTransito.
-- 2. Veiculo passa para EmTransferencia.
-- 3. Transferencia passa para Concluida.
-- 4. Veiculo passa para Disponivel no stand 2.

DECLARE @idTransferencia INT;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Criar a transferencia

    EXEC dbo.sp_CriarTransferencia
        @idVeiculo = 1,
        @idStandDestino = 2,
        @idColaborador = 1,
        @idTransferencia = @idTransferencia OUTPUT;

    SELECT *
    FROM dbo.Transferencia
    WHERE idTransferencia = @idTransferencia;

    SELECT idVeiculo, idStand, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    -- Concluir a transferencia

    EXEC dbo.sp_ConcluirTransferencia
        @idTransferencia = @idTransferencia;

    SELECT *
    FROM dbo.Transferencia
    WHERE idTransferencia = @idTransferencia;

    SELECT idVeiculo, idStand, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    -- Repor os dados originais

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.4 CANCELAR TRANSFERENCIA
----------------------------------------- */

-- Objetivo: verificar se o cancelamento de uma
-- transferencia repoe a disponibilidade do veiculo
-- sem alterar o seu stand de origem.
-- Resultado esperado:
-- Transferencia com estado Cancelada.
-- Veiculo Disponivel no stand 1.

DECLARE @idTransferencia INT;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarTransferencia
        @idVeiculo = 1,
        @idStandDestino = 2,
        @idColaborador = 1,
        @idTransferencia = @idTransferencia OUTPUT;

    EXEC dbo.sp_CancelarTransferencia
        @idTransferencia = @idTransferencia;

    SELECT *
    FROM dbo.Transferencia
    WHERE idTransferencia = @idTransferencia;

    SELECT idVeiculo, idStand, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.5 REGISTAR E INCORPORAR RETOMA
----------------------------------------- */

-- Objetivo: verificar o processo de retoma,
-- desde a avaliacao ate a entrada em stock.
-- Resultado esperado:
-- 1. Retoma com estado Aceite.
-- 2. Avaliacao com resultado Favoravel.
-- 3. Retoma passa para Integrada.
-- 4. Veiculo criado com condicao Usado.
-- 5. Veiculo usado com origem Retoma.

DECLARE @idRetoma INT;
DECLARE @idVeiculo INT;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Registar e aceitar a retoma

    EXEC dbo.sp_RegistarRetoma
        @idCliente = 1,
        @idColaborador = 1,
        @VIN = 'BD2TESTRET0000001',
        @Ano = 2020,
        @idVersao = 1,
        @DataPrimeiraMatricula = '2020-06-15',
        @Quilometragem = 65000,
        @EstadoGeral = 'Bom',
        @ValorAvaliacao = 12000,
        @Aceite = 1,
        @Cor = 'Preto',
        @NumeroProprietarios = 1,
        @EstadoBateria = 85,
        @idRetoma = @idRetoma OUTPUT;

    SELECT *
    FROM dbo.Retoma
    WHERE idRetoma = @idRetoma;

    SELECT *
    FROM dbo.AvaliacaoRetoma
    WHERE idRetoma = @idRetoma;

    -- Incorporar a retoma em stock

    EXEC dbo.sp_IncorporarRetomaEmStock
        @idRetoma = @idRetoma,
        @idStand = 1,
        @PrecoVenda = 15000,
        @idVeiculo = @idVeiculo OUTPUT;

    SELECT *
    FROM dbo.Retoma
    WHERE idRetoma = @idRetoma;

    SELECT *
    FROM dbo.Veiculo
    WHERE idVeiculo = @idVeiculo;

    SELECT *
    FROM dbo.VeiculoUsado
    WHERE idVeiculo = @idVeiculo;

    -- Desfazer todas as alteracoes

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.6 REALIZAR VENDA COM FINANCIAMENTO
----------------------------------------- */

-- Objetivo: verificar se a venda regista corretamente
-- o pagamento, o financiamento e a atualizacao do stock.
-- Resultado esperado:
-- 1. Venda registada.
-- 2. Pagamento com estado Confirmado.
-- 3. Financiamento com estado Aprovado.
-- 4. Veiculo com estado Vendido.

DECLARE @idVenda INT;
DECLARE @Preco DECIMAL(12,2);
DECLARE @ValorPagamento DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

SET @ValorPagamento = @Preco - 10000;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = 1,
        @idCliente = 1,
        @idColaborador = 1,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = @ValorPagamento,
        @EntidadeFinanceira = 'Banco Teste',
        @ValorFinanciado = 10000,
        @NumeroPrestacoes = 36,
        @TaxaJuro = 5,
        @idVenda = @idVenda OUTPUT;

    -- Verificar a venda

    SELECT *
    FROM dbo.Venda
    WHERE idVenda = @idVenda;

    -- Verificar o pagamento

    SELECT *
    FROM dbo.Pagamento
    WHERE idVenda = @idVenda;

    -- Verificar o financiamento

    SELECT *
    FROM dbo.Financiamento
    WHERE idVenda = @idVenda;

    -- Verificar o estado comercial do veiculo

    SELECT idVeiculo, Preco, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.7 IMPEDIR SEGUNDA VENDA
----------------------------------------- */

-- Objetivo: impedir a venda de um veiculo
-- que ja foi comercializado anteriormente.
-- Resultado esperado: erro 51803.
-- Mensagem: O veiculo ja foi vendido.

DECLARE @idVenda INT;
DECLARE @idVeiculo INT;

SELECT TOP 1 @idVeiculo = idVeiculo
FROM dbo.Venda
ORDER BY idVenda;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = @idVeiculo,
        @idCliente = 1,
        @idColaborador = 1,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = 39000,
        @idVenda = @idVenda OUTPUT;

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.8 EXPIRAR RESERVAS
----------------------------------------- */

-- Objetivo: verificar se as reservas cujo
-- prazo terminou passam para Expirada.
-- Resultado esperado:
-- 1. Reserva inicialmente Pendente.
-- 2. Reserva passa para Expirada.
-- 3. Veiculo regressa a Disponivel.

DECLARE @idReserva INT;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Criar uma reserva de teste com prazo terminado

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (DATEADD(DAY, -5, GETDATE()),
         DATEADD(DAY, -3, GETDATE()),
         'Pendente', 1, 1, 1, 1);

    SET @idReserva = SCOPE_IDENTITY();

    -- Colocar o veiculo como reservado

    UPDATE dbo.Veiculo
    SET EstadoComercial = 'Reservado'
    WHERE idVeiculo = 1;

    -- Estado antes da execucao da procedure

    SELECT idReserva, DataFim, EstadoReserva
    FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    -- Executar a expiracao das reservas

    EXEC dbo.sp_ExpirarReservas;

    -- Verificar o novo estado da reserva

    SELECT idReserva, DataFim, EstadoReserva
    FROM dbo.Reserva
    WHERE idReserva = @idReserva;

    -- Verificar a disponibilidade do veiculo

    SELECT idVeiculo, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.9 EXPIRAR PROPOSTAS COMERCIAIS
----------------------------------------- */

-- Objetivo: verificar se as propostas comerciais
-- que ultrapassaram a data de validade expiram.
-- Resultado esperado:
-- Proposta inicialmente Pendente.
-- Proposta passa para Expirada.

DECLARE @idProposta INT;
DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    -- Criar uma proposta com validade terminada

    INSERT INTO dbo.PropostaComercial
        (DataProposta, DataValidade, PrecoBase,
         Desconto, ValorRetoma, PrecoFinal,
         EstadoProposta, idCliente, idVeiculo,
         idColaborador, idStand)
    VALUES
        (DATEADD(DAY, -10, GETDATE()),
         DATEADD(DAY, -2, GETDATE()),
         @Preco, 0, 0, @Preco,
         'Pendente', 1, 1, 1, 1);

    SET @idProposta = SCOPE_IDENTITY();

    -- Verificar a proposta antes da expiracao

    SELECT idProposta, DataValidade, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    -- Executar a expiracao das propostas

    EXEC dbo.sp_ExpirarPropostas;

    -- Verificar a proposta depois da expiracao

    SELECT idProposta, DataValidade, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.10 AGENDAR TEST-DRIVE
----------------------------------------- */

-- Resultado esperado: test-drive criado
-- com estado Pendente.

DECLARE @idTestDrive INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_AgendarTestDrive
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @Observacoes = 'Test-drive de teste',
        @idTestDrive = @idTestDrive OUTPUT;

    SELECT *
    FROM dbo.TestDrive
    WHERE idTestDrive = @idTestDrive;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.11 CICLO DE VIDA DA PROPOSTA COMERCIAL
----------------------------------------- */

-- Resultado esperado:
-- 1. Proposta criada como Pendente.
-- 2. Proposta passa para Aceite.
-- 3. Venda realizada.
-- 4. Proposta passa para Convertida.

DECLARE @idProposta INT;
DECLARE @idVenda INT;
DECLARE @Validade DATE;
DECLARE @PrecoFinal DECIMAL(12,2);

SET @Validade = DATEADD(DAY, 15, GETDATE());

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarProposta
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataValidade = @Validade,
        @Desconto = 1000,
        @CondicoesPagamento = 'Pagamento integral',
        @idProposta = @idProposta OUTPUT;

    SELECT idProposta, PrecoBase, Desconto,
           PrecoFinal, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    EXEC dbo.sp_AlterarEstadoProposta
        @idProposta = @idProposta,
        @NovoEstado = 'Aceite';

    SELECT idProposta, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    SELECT @PrecoFinal = PrecoFinal
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = 1,
        @idCliente = 1,
        @idColaborador = 1,
        @idProposta = @idProposta,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = @PrecoFinal,
        @idVenda = @idVenda OUTPUT;

    SELECT *
    FROM dbo.Venda
    WHERE idVenda = @idVenda;

    SELECT idProposta, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.12 RECUSAR PROPOSTA COMERCIAL
----------------------------------------- */

-- Resultado esperado: estado Recusada.

DECLARE @idProposta INT;
DECLARE @Validade DATE;

SET @Validade = DATEADD(DAY, 15, GETDATE());

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarProposta
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataValidade = @Validade,
        @idProposta = @idProposta OUTPUT;

    EXEC dbo.sp_AlterarEstadoProposta
        @idProposta = @idProposta,
        @NovoEstado = 'Recusada';

    SELECT idProposta, EstadoProposta
    FROM dbo.PropostaComercial
    WHERE idProposta = @idProposta;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.13 CICLO DE VIDA DO TEST-DRIVE
----------------------------------------- */

-- Resultado esperado:
-- Pendente -> Confirmado -> Realizado.

EXECUTE AS USER = 'joao.ferreira';

DECLARE @idTestDrive INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_AgendarTestDrive
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @idTestDrive = @idTestDrive OUTPUT;

    SELECT idTestDrive, EstadoTestDrive
    FROM dbo.TestDrive
    WHERE idTestDrive = @idTestDrive;

    EXEC dbo.sp_AlterarEstadoTestDrive
        @idTestDrive = @idTestDrive,
        @NovoEstado = 'Confirmado';

    SELECT idTestDrive, EstadoTestDrive
    FROM dbo.TestDrive
    WHERE idTestDrive = @idTestDrive;

    EXEC dbo.sp_AlterarEstadoTestDrive
        @idTestDrive = @idTestDrive,
        @NovoEstado = 'Realizado';

    SELECT idTestDrive, EstadoTestDrive
    FROM dbo.TestDrive
    WHERE idTestDrive = @idTestDrive;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO

/* -----------------------------------------
   3.14 TRANSICAO INVALIDA DO TEST-DRIVE
----------------------------------------- */

-- Resultado esperado: erro 52403.
-- Nao pode passar de Pendente para Realizado.

DECLARE @idTestDrive INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_AgendarTestDrive
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @idTestDrive = @idTestDrive OUTPUT;

    EXEC dbo.sp_AlterarEstadoTestDrive
        @idTestDrive = @idTestDrive,
        @NovoEstado = 'Realizado';

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a transicao nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.15 CANCELAR TEST-DRIVE APOS VENDA
----------------------------------------- */

-- Resultado esperado:
-- Veiculo Vendido.
-- Test-drive Cancelado.

DECLARE @idTestDrive INT;
DECLARE @idVenda INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;
DECLARE @Preco DECIMAL(12,2);

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_AgendarTestDrive
        @idCliente = 2,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @idTestDrive = @idTestDrive OUTPUT;

    EXEC dbo.sp_AlterarEstadoTestDrive
        @idTestDrive = @idTestDrive,
        @NovoEstado = 'Confirmado';

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = 1,
        @idCliente = 1,
        @idColaborador = 1,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = @Preco,
        @idVenda = @idVenda OUTPUT;

    SELECT idVeiculo, EstadoComercial
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    SELECT idTestDrive, EstadoTestDrive
    FROM dbo.TestDrive
    WHERE idTestDrive = @idTestDrive;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   3.16 TRANSFERENCIA COM TEST-DRIVE ATIVO
----------------------------------------- */

-- Resultado esperado: erro 51506.

EXECUTE AS USER = 'marta.lopes';

DECLARE @idTestDrive INT;
DECLARE @idTransferencia INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_AgendarTestDrive
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @idTestDrive = @idTestDrive OUTPUT;

    EXEC dbo.sp_AlterarEstadoTestDrive
        @idTestDrive = @idTestDrive,
        @NovoEstado = 'Confirmado';

    EXEC dbo.sp_CriarTransferencia
        @idVeiculo = 1,
        @idStandDestino = 2,
        @idColaborador = 1,
        @idTransferencia = @idTransferencia OUTPUT;

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a transferencia nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;

REVERT;
GO

/* -----------------------------------------
   3.17 VENDA COM RESERVA FUTURA
----------------------------------------- */

-- Resultado esperado: erro 51807.

DECLARE @idReserva INT;
DECLARE @idVenda INT;
DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;
DECLARE @Preco DECIMAL(12,2);

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(DAY, 2, @Inicio);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarReserva
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataInicio = @Inicio,
        @DataFim = @Fim,
        @idReserva = @idReserva OUTPUT;

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = 1,
        @idCliente = 2,
        @idColaborador = 1,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = @Preco,
        @idVenda = @idVenda OUTPUT;

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* ==========================================
   4. TESTES DOS TRIGGERS
========================================== */

USE GestaoStands;
GO

/* -----------------------------------------
   4.1 HISTORICO DE ALTERACOES DO VEICULO
----------------------------------------- */

-- Objetivo: verificar se uma alteracao do preco
-- gera automaticamente um registo no historico.
-- Trigger: trg_Veiculo_Historico.
-- Resultado esperado: registo com o preco anterior,
-- o novo preco, a data e o utilizador responsavel.

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Veiculo
    SET Preco = Preco + 1000
    WHERE idVeiculo = 1;

    SELECT idVeiculo, Preco
    FROM dbo.Veiculo
    WHERE idVeiculo = 1;

    SELECT TOP 1 *
    FROM dbo.HistoricoVeiculo
    WHERE idVeiculo = 1
    ORDER BY idHistorico DESC;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.2 TRANSICAO INVALIDA DO VEICULO
----------------------------------------- */

-- Objetivo: impedir que um veiculo vendido
-- regresse diretamente ao estado Disponivel.
-- Trigger: trg_Veiculo_ValidarTransicao.
-- Resultado esperado: erro 50101.

DECLARE @idVeiculo INT;

SELECT TOP 1 @idVeiculo = idVeiculo
FROM dbo.Veiculo
WHERE EstadoComercial = 'Vendido'
ORDER BY idVeiculo;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Veiculo
    SET EstadoComercial = 'Disponivel'
    WHERE idVeiculo = @idVeiculo;

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a transicao nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.3 RESERVAS SOBREPOSTAS
----------------------------------------- */

-- Objetivo: impedir duas reservas ativas
-- para o mesmo veiculo em periodos sobrepostos.
-- Trigger: trg_Reserva_Regras.
-- Resultado esperado: erro 50203.
-- As insercoes sao efetuadas diretamente para
-- testar o trigger e nao a stored procedure.

BEGIN TRY
    BEGIN TRANSACTION;

    -- Primeira reserva valida

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (DATEADD(DAY, 10, GETDATE()),
         DATEADD(DAY, 12, GETDATE()),
         'Pendente', 1, 1, 1, 1);

    -- Segunda reserva com periodo sobreposto

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (DATEADD(DAY, 11, GETDATE()),
         DATEADD(DAY, 13, GETDATE()),
         'Pendente', 2, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a segunda reserva nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.4 TEST-DRIVES SOBREPOSTOS
----------------------------------------- */

-- Objetivo: impedir dois test-drives para
-- o mesmo veiculo no mesmo periodo.
-- Trigger: trg_TestDrive_Regras.
-- Resultado esperado: erro 50303.

DECLARE @DataInicio DATETIME;
DECLARE @DataFim DATETIME;

SET @DataInicio = DATEADD(DAY, 10, GETDATE());
SET @DataFim = DATEADD(HOUR, 1, @DataInicio);

BEGIN TRY
    BEGIN TRANSACTION;

    -- Primeiro test-drive valido

    INSERT INTO dbo.TestDrive
        (DataInicio, DataFim, EstadoTestDrive,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@DataInicio, @DataFim,
         'Pendente', 1, 1, 1, 1);

    -- Segundo test-drive no mesmo periodo

    INSERT INTO dbo.TestDrive
        (DataInicio, DataFim, EstadoTestDrive,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@DataInicio, @DataFim,
         'Pendente', 2, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: o segundo test-drive nao foi rejeitado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.5 TRANSFERENCIA COM ORIGEM INCORRETA
----------------------------------------- */

-- Objetivo: impedir uma transferencia cuja
-- origem nao corresponde ao stand do veiculo.
-- Trigger: trg_Transferencia_Regras.
-- O veiculo 1 pertence ao stand 1.
-- Resultado esperado: erro 50402.

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Transferencia
        (DataPedido, DataSaida, EstadoTransferencia,
         idVeiculo, idStandOrigem,
         idStandDestino, idColaborador)
    VALUES
        (GETDATE(), GETDATE(), 'EmTransito',
         1, 2, 3, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a transferencia nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.6 VENDA NUM STAND INCORRETO
----------------------------------------- */

-- Objetivo: impedir o registo de uma venda
-- num stand diferente da localizacao do veiculo.
-- Trigger: trg_Venda_Regras.
-- O veiculo 1 pertence ao stand 1.
-- Resultado esperado: erro 50502.

DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Venda
        (DataVenda, PrecoBase, Desconto,
         ValorRetoma, PrecoFinal, idCliente,
         idVeiculo, idColaborador, idStand)
    VALUES
        (GETDATE(), @Preco, 0,
         0, @Preco, 1, 1, 1, 2);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.7 AUDITORIA DE VENDAS
----------------------------------------- */

-- Objetivo: verificar se o registo de uma venda
-- gera automaticamente um registo de auditoria.
-- Trigger: trg_Venda_Auditoria.
-- Resultado esperado:
-- 1. Venda registada.
-- 2. Registo de auditoria com operacao INSERT.
-- 3. PrecoAnterior igual a NULL.
-- 4. PrecoNovo igual ao preco final da venda.
-- 5. Identificacao do utilizador responsavel.

DECLARE @idVenda INT;
DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_RealizarVenda
        @idVeiculo = 1,
        @idCliente = 1,
        @idColaborador = 1,
        @MetodoPagamento = 'Transferencia',
        @ValorPagamento = @Preco,
        @idVenda = @idVenda OUTPUT;

    -- Consultar a venda criada

    SELECT *
    FROM dbo.Venda
    WHERE idVenda = @idVenda;

    -- Consultar o registo de auditoria

    SELECT *
    FROM dbo.AuditoriaVenda
    WHERE idVenda = @idVenda;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.8 RETOMA ACEITE SEM AVALIACAO FAVORAVEL
----------------------------------------- */

-- Objetivo: impedir que uma retoma seja aceite
-- sem possuir uma avaliacao favoravel.
-- Trigger: trg_Retoma_Regras.
-- Resultado esperado: erro 50602.

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Retoma
        (VIN, Ano, Cor, DataPrimeiraMatricula,
         NumeroProprietarios, DataRetoma,
         EstadoRetoma, idCliente, idVersao)
    VALUES
        ('BD2TESTTRG0000001', 2020, 'Preto',
         '2020-06-15', 1, GETDATE(),
         'Aceite', 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a retoma nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.9 RESERVA DE VEICULO INDISPONIVEL
----------------------------------------- */

-- Resultado esperado: erro 50202.

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Veiculo
    SET EstadoComercial = 'Indisponivel'
    WHERE idVeiculo = 1;

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (DATEADD(DAY, 30, GETDATE()),
         DATEADD(DAY, 32, GETDATE()),
         'Pendente', 1, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a reserva nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.10 TEST-DRIVE INCOMPATIVEL COM RESERVA
----------------------------------------- */

-- Resultado esperado: erro 50305.

DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(DAY, 2, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@Inicio, @Fim, 'Confirmada', 1, 1, 1, 1);

    INSERT INTO dbo.TestDrive
        (DataInicio, DataFim, EstadoTestDrive,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@Inicio, DATEADD(HOUR, 1, @Inicio),
         'Pendente', 2, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: o test-drive nao foi rejeitado.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.11 RESERVA INCOMPATIVEL COM TEST-DRIVE
----------------------------------------- */

-- Resultado esperado: erro 50204.

DECLARE @Inicio DATETIME;
DECLARE @Fim DATETIME;

SET @Inicio = DATEADD(DAY, 30, GETDATE());
SET @Fim = DATEADD(HOUR, 1, @Inicio);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.TestDrive
        (DataInicio, DataFim, EstadoTestDrive,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@Inicio, @Fim, 'Confirmado', 1, 1, 1, 1);

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (@Inicio, DATEADD(DAY, 2, @Inicio),
         'Pendente', 2, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a reserva nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.12 VENDA DE VEICULO INDISPONIVEL
----------------------------------------- */

-- Resultado esperado: erro 50501.

DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Veiculo
    SET EstadoComercial = 'Indisponivel'
    WHERE idVeiculo = 1;

    INSERT INTO dbo.Venda
        (DataVenda, PrecoBase, Desconto,
         ValorRetoma, PrecoFinal, idCliente,
         idVeiculo, idColaborador, idStand)
    VALUES
        (GETDATE(), @Preco, 0,
         0, @Preco, 1, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.13 VENDA DE VEICULO RESERVADO
----------------------------------------- */

-- Resultado esperado: erro 50503.

DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Reserva
        (DataInicio, DataFim, EstadoReserva,
         idCliente, idVeiculo, idColaborador, idStand)
    VALUES
        (DATEADD(DAY, 30, GETDATE()),
         DATEADD(DAY, 32, GETDATE()),
         'Confirmada', 1, 1, 1, 1);

    UPDATE dbo.Veiculo
    SET EstadoComercial = 'Reservado'
    WHERE idVeiculo = 1;

    INSERT INTO dbo.Venda
        (DataVenda, PrecoBase, Desconto,
         ValorRetoma, PrecoFinal, idCliente,
         idVeiculo, idColaborador, idStand)
    VALUES
        (GETDATE(), @Preco, 0,
         0, @Preco, 2, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.14 VENDA COM PROPOSTA INVALIDA
----------------------------------------- */

-- Resultado esperado: erro 50504.

DECLARE @idProposta INT;
DECLARE @Preco DECIMAL(12,2);
DECLARE @Validade DATE;

SET @Validade = DATEADD(DAY, 15, GETDATE());

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.sp_CriarProposta
        @idCliente = 1,
        @idVeiculo = 1,
        @idColaborador = 1,
        @DataValidade = @Validade,
        @idProposta = @idProposta OUTPUT;

    INSERT INTO dbo.Venda
        (DataVenda, PrecoBase, Desconto,
         ValorRetoma, PrecoFinal, idCliente,
         idVeiculo, idColaborador, idStand,
         idProposta)
    VALUES
        (GETDATE(), @Preco, 0,
         0, @Preco, 1, 1, 1, 1,
         @idProposta);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a venda nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.15 RETOMA COM ESTADO INCOERENTE
----------------------------------------- */

-- Resultado esperado: erro 50603.

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Retoma
    SET idVeiculoStock = 1
    WHERE EstadoRetoma = 'Recusada';

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO: nao existem retomas recusadas.';
    ELSE
        PRINT 'FALHOU: a alteracao nao foi rejeitada.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.16 ESTADO INICIAL INVALIDO DA PROPOSTA
----------------------------------------- */

-- Resultado esperado: erro 50701.

DECLARE @Preco DECIMAL(12,2);

SELECT @Preco = Preco
FROM dbo.Veiculo
WHERE idVeiculo = 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.PropostaComercial
        (DataProposta, DataValidade, PrecoBase,
         Desconto, ValorRetoma, PrecoFinal,
         EstadoProposta, idCliente, idVeiculo,
         idColaborador, idStand)
    VALUES
        (GETDATE(), DATEADD(DAY, 15, GETDATE()),
         @Preco, 0, 0, @Preco,
         'Aceite', 1, 1, 1, 1);

    ROLLBACK TRANSACTION;

    PRINT 'FALHOU: a proposta nao foi rejeitada.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* -----------------------------------------
   4.17 TRANSICAO INVALIDA DA PROPOSTA
----------------------------------------- */

-- Resultado esperado: erro 50702.

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.PropostaComercial
    SET EstadoProposta = 'Pendente'
    WHERE EstadoProposta = 'Convertida';

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO: nao existem propostas convertidas.';
    ELSE
        PRINT 'FALHOU: a transicao nao foi rejeitada.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO



/* ==========================================
   5. VALIDACAO FINAL DA BASE DE DADOS
========================================== */

USE GestaoStands;
GO

/* -----------------------------------------
   5.1 VALIDACAO DO NUMERO DE REGISTOS
----------------------------------------- */

-- Objetivo: verificar o numero de registos
-- existentes nas 21 tabelas da base de dados.
-- Resultado esperado: pelo menos 1000 registos,
-- conforme solicitado no enunciado.

DECLARE @Contagem TABLE
(
    Tabela VARCHAR(50),
    TotalRegistos INT
);

INSERT INTO @Contagem

SELECT 'Stand', COUNT(*) FROM dbo.Stand
UNION ALL
SELECT 'Cliente', COUNT(*) FROM dbo.Cliente
UNION ALL
SELECT 'Colaborador', COUNT(*) FROM dbo.Colaborador
UNION ALL
SELECT 'Marca', COUNT(*) FROM dbo.Marca
UNION ALL
SELECT 'Modelo', COUNT(*) FROM dbo.Modelo
UNION ALL
SELECT 'Versao', COUNT(*) FROM dbo.Versao
UNION ALL
SELECT 'Veiculo', COUNT(*) FROM dbo.Veiculo
UNION ALL
SELECT 'VeiculoUsado', COUNT(*) FROM dbo.VeiculoUsado
UNION ALL
SELECT 'Retoma', COUNT(*) FROM dbo.Retoma
UNION ALL
SELECT 'AvaliacaoRetoma', COUNT(*) FROM dbo.AvaliacaoRetoma
UNION ALL
SELECT 'Reserva', COUNT(*) FROM dbo.Reserva
UNION ALL
SELECT 'TestDrive', COUNT(*) FROM dbo.TestDrive
UNION ALL
SELECT 'PropostaComercial', COUNT(*) FROM dbo.PropostaComercial
UNION ALL
SELECT 'Venda', COUNT(*) FROM dbo.Venda
UNION ALL
SELECT 'Pagamento', COUNT(*) FROM dbo.Pagamento
UNION ALL
SELECT 'Financiamento', COUNT(*) FROM dbo.Financiamento
UNION ALL
SELECT 'Transferencia', COUNT(*) FROM dbo.Transferencia
UNION ALL
SELECT 'PontoCarregamento', COUNT(*) FROM dbo.PontoCarregamento
UNION ALL
SELECT 'HistoricoVeiculo', COUNT(*) FROM dbo.HistoricoVeiculo
UNION ALL
SELECT 'AuditoriaVenda', COUNT(*) FROM dbo.AuditoriaVenda
UNION ALL
SELECT 'TransicaoEstado', COUNT(*) FROM dbo.TransicaoEstado;

-- Apresentar o numero de registos por tabela

SELECT *
FROM @Contagem
ORDER BY Tabela;

-- Apresentar o total de registos da base de dados

SELECT SUM(TotalRegistos) AS TotalRegistos
FROM @Contagem;
GO

/* -----------------------------------------
   5.2 VALIDACAO DE VENDAS DUPLICADAS
----------------------------------------- */

-- Objetivo: verificar se existe algum veiculo
-- associado a mais do que uma venda.
-- Resultado esperado: 0 registos.

SELECT idVeiculo,
       COUNT(*) AS TotalVendas
FROM dbo.Venda
GROUP BY idVeiculo
HAVING COUNT(*) > 1;
GO

/* -----------------------------------------
   5.3 CONSISTENCIA DO ESTADO DOS VEICULOS
----------------------------------------- */

-- Objetivo: identificar veiculos associados
-- a vendas que nao estejam no estado Vendido.
-- Resultado esperado: 0 registos.

SELECT v.idVenda,
       ve.idVeiculo,
       ve.EstadoComercial
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
WHERE ve.EstadoComercial <> 'Vendido';
GO


-- Objetivo: identificar veiculos com estado
-- Vendido que nao possuem uma venda associada.
-- Resultado esperado: 0 registos.

SELECT ve.idVeiculo,
       ve.EstadoComercial
FROM dbo.Veiculo ve
LEFT JOIN dbo.Venda v
    ON ve.idVeiculo = v.idVeiculo
WHERE ve.EstadoComercial = 'Vendido'
AND v.idVenda IS NULL;
GO

/* -----------------------------------------
   5.4 VALIDACAO DE RESERVAS SOBREPOSTAS
----------------------------------------- */

-- Objetivo: identificar reservas ativas
-- sobrepostas para o mesmo veiculo.
-- Resultado esperado: 0 registos.
-- A comparacao dos IDs evita repetir os pares.

SELECT r1.idReserva AS Reserva1,
       r2.idReserva AS Reserva2,
       r1.idVeiculo
FROM dbo.Reserva r1
INNER JOIN dbo.Reserva r2
    ON r1.idVeiculo = r2.idVeiculo
    AND r1.idReserva < r2.idReserva
WHERE r1.EstadoReserva IN ('Pendente', 'Confirmada')
AND r2.EstadoReserva IN ('Pendente', 'Confirmada')
AND r1.DataInicio < r2.DataFim
AND r1.DataFim > r2.DataInicio;
GO

/* -----------------------------------------
   5.5 VALIDACAO DE TEST-DRIVES SOBREPOSTOS
----------------------------------------- */

-- Objetivo: verificar se existem test-drives
-- ativos sobrepostos para o mesmo veiculo
-- ou para o mesmo colaborador.
-- Resultado esperado: 0 registos.

SELECT t1.idTestDrive AS TestDrive1,
       t2.idTestDrive AS TestDrive2,
       t1.idVeiculo AS Veiculo1,
       t2.idVeiculo AS Veiculo2,
       t1.idColaborador AS Colaborador1,
       t2.idColaborador AS Colaborador2
FROM dbo.TestDrive t1
INNER JOIN dbo.TestDrive t2
    ON t1.idTestDrive < t2.idTestDrive
WHERE
    (t1.idVeiculo = t2.idVeiculo
     OR t1.idColaborador = t2.idColaborador)
AND t1.EstadoTestDrive IN ('Pendente', 'Confirmado')
AND t2.EstadoTestDrive IN ('Pendente', 'Confirmado')
AND t1.DataInicio < t2.DataFim
AND t1.DataFim > t2.DataInicio;
GO

/* -----------------------------------------
   5.6 VALIDACAO DOS VALORES DAS VENDAS
----------------------------------------- */

-- Objetivo: confirmar que o preco final
-- corresponde ao preco base menos o desconto
-- e o valor da retoma.
-- Resultado esperado: 0 registos.

SELECT idVenda,
       PrecoBase,
       Desconto,
       ValorRetoma,
       PrecoFinal
FROM dbo.Venda
WHERE PrecoFinal <> PrecoBase - Desconto - ValorRetoma;
GO

/* -----------------------------------------
   5.7 VALIDACAO FINANCEIRA DAS VENDAS
----------------------------------------- */

-- Objetivo: garantir que o total dos pagamentos
-- confirmados e financiamentos aprovados
-- corresponde ao preco final da venda.
-- Resultado esperado: 0 registos.

SELECT v.idVenda,
       v.PrecoFinal
FROM dbo.Venda v
WHERE v.PrecoFinal <>

    ISNULL(
        (SELECT SUM(p.Valor)
         FROM dbo.Pagamento p
         WHERE p.idVenda = v.idVenda
         AND p.EstadoPagamento = 'Confirmado'), 0
    )

    +

    ISNULL(
        (SELECT SUM(f.ValorFinanciado)
         FROM dbo.Financiamento f
         WHERE f.idVenda = v.idVenda
         AND f.EstadoFinanciamento = 'Aprovado'), 0
    );
GO

/* -----------------------------------------
   5.8 VALIDACAO DAS RETOMAS
----------------------------------------- */

-- Objetivo: verificar se existem retomas
-- aceites ou integradas sem avaliacao favoravel.
-- Resultado esperado: 0 registos.

SELECT r.idRetoma,
       r.EstadoRetoma
FROM dbo.Retoma r
WHERE r.EstadoRetoma IN ('Aceite', 'Integrada')
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.AvaliacaoRetoma a
    WHERE a.idRetoma = r.idRetoma
    AND a.Resultado = 'Favoravel'
);
GO


-- Objetivo: verificar se todas as retomas
-- integradas correspondem a veiculos usados
-- existentes em stock, com o mesmo VIN.
-- Resultado esperado: 0 registos.

SELECT r.idRetoma,
       r.VIN,
       r.idVeiculoStock
FROM dbo.Retoma r
WHERE r.EstadoRetoma = 'Integrada'
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.Veiculo v
    INNER JOIN dbo.VeiculoUsado vu
        ON v.idVeiculo = vu.idVeiculo
    WHERE v.idVeiculo = r.idVeiculoStock
    AND v.VIN = r.VIN
    AND v.Condicao = 'Usado'
);
GO

/* -----------------------------------------
   5.9 VALIDACAO DAS TRANSFERENCIAS
----------------------------------------- */

-- Objetivo: verificar se os veiculos em
-- transito possuem o estado e a localizacao
-- correspondentes a transferencia.
-- Resultado esperado: 0 registos.

SELECT t.idTransferencia,
       t.idVeiculo,
       t.idStandOrigem,
       v.idStand,
       v.EstadoComercial
FROM dbo.Transferencia t
INNER JOIN dbo.Veiculo v
    ON t.idVeiculo = v.idVeiculo
WHERE t.EstadoTransferencia = 'EmTransito'
AND
(
    v.EstadoComercial <> 'EmTransferencia'
    OR v.idStand <> t.idStandOrigem
);
GO

/* -----------------------------------------
   5.10 VALIDACAO DOS TRIGGERS
----------------------------------------- */

-- Objetivo: garantir que nenhum trigger ficou
-- desativado durante os testes anteriores.
-- Resultado esperado: todos os triggers ativos,
-- com is_disabled igual a 0.

SELECT name AS NomeTrigger,
       is_disabled AS Desativado
FROM sys.triggers
ORDER BY name;
GO

-- Objetivo: confirmar que nao existem
-- transacoes abertas nesta sessao.
-- Resultado esperado: 0.

SELECT @@TRANCOUNT AS TransacoesAbertas;
GO

/* -----------------------------------------
   5.11 VALIDACAO DAS PROPOSTAS COMERCIAIS
----------------------------------------- */

-- Resultado esperado: 0 registos.

SELECT p.idProposta,
       p.EstadoProposta,
       p.PrecoFinal
FROM dbo.PropostaComercial p
WHERE p.PrecoFinal <>
      p.PrecoBase - p.Desconto - p.ValorRetoma

OR p.EstadoProposta NOT IN
   ('Pendente', 'Aceite', 'Recusada',
    'Expirada', 'Convertida');
GO


-- Confirmar que todas as propostas convertidas
-- possuem uma venda associada.

-- Resultado esperado: 0 registos.

SELECT p.idProposta,
       p.EstadoProposta
FROM dbo.PropostaComercial p
WHERE p.EstadoProposta = 'Convertida'
AND NOT EXISTS
(
    SELECT 1
    FROM dbo.Venda v
    WHERE v.idProposta = p.idProposta
);
GO


/* -----------------------------------------
   5.12 CONTAGEM DOS TRIGGERS E PROCEDURES
----------------------------------------- */

-- Resultado esperado: 9 triggers ativos.

SELECT COUNT(*) AS TotalTriggersAtivos
FROM sys.triggers
WHERE is_disabled = 0
AND parent_class = 1;
GO

-- Listar as stored procedures do projeto.

SELECT name AS NomeProcedure
FROM sys.procedures
WHERE name LIKE 'sp[_]%'
AND is_ms_shipped = 0
ORDER BY name;
GO

/* -----------------------------------------
   5.13 VALIDACAO DOS TEST-DRIVES ATIVOS
----------------------------------------- */

-- Verificar se existem test-drives ativos
-- associados a veiculos indisponiveis.

-- Resultado esperado: 0 registos.

SELECT t.idTestDrive,
       t.idVeiculo,
       t.EstadoTestDrive,
       v.EstadoComercial
FROM dbo.TestDrive t
INNER JOIN dbo.Veiculo v
    ON t.idVeiculo = v.idVeiculo
WHERE t.EstadoTestDrive IN ('Pendente', 'Confirmado')
AND v.EstadoComercial IN
    ('Vendido', 'EmTransferencia', 'Indisponivel');
GO