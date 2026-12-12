/* ==========================================
   12_ValidacaoRestricoes.sql
   Base de dados: GestaoStands

   Executar depois de 02, 04, 05 e 03.

   Objetivos:
   1. Identificar as restricoes existentes.
   2. Verificar se as restricoes estao ativas.
   3. Validar os dados existentes.
   4. Testar operacoes invalidas.

   Os testes negativos utilizam transacoes
   com ROLLBACK para preservar os dados.
========================================== */

USE GestaoStands;
GO

/* ---------------------------------------------------------------------------
   1. INVENTARIO
   --------------------------------------------------------------------------- */

-- 1.1 Quantidade de restricoes por tabela
SELECT t.name AS Tabela,
       (SELECT COUNT(*) FROM sys.key_constraints k WHERE k.parent_object_id = t.object_id AND k.type = 'PK') AS PK,
       (SELECT COUNT(*) FROM sys.foreign_keys f WHERE f.parent_object_id = t.object_id)                      AS FK,
       (SELECT COUNT(*) FROM sys.key_constraints k WHERE k.parent_object_id = t.object_id AND k.type = 'UQ') AS [UNIQUE],
       (SELECT COUNT(*) FROM sys.check_constraints c WHERE c.parent_object_id = t.object_id)                 AS [CHECK],
       (SELECT COUNT(*) FROM sys.default_constraints d WHERE d.parent_object_id = t.object_id)               AS [DEFAULT]
FROM sys.tables t
WHERE t.name <> 'sysdiagrams'
ORDER BY t.name;

-- 1.2 Chaves estrangeiras: tabela.coluna -> tabela referenciada.coluna
SELECT OBJECT_NAME(fk.parent_object_id)     AS Tabela,
       COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS Coluna,
       OBJECT_NAME(fk.referenced_object_id) AS TabelaReferenciada,
       COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ColunaReferenciada,
       fk.name AS Restricao
FROM sys.foreign_keys fk
JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
ORDER BY Tabela, Coluna;

-- 1.3 Restricoes CHECK e a respetiva regra
SELECT OBJECT_NAME(parent_object_id) AS Tabela, name AS Restricao, definition AS Regra
FROM sys.check_constraints
ORDER BY Tabela, Restricao;
GO


/* ---------------------------------------------------------------------------
   2. CONFIANCA
   Uma restricao pode estar desativada (is_disabled) ou ativa mas "nao
   fidedigna" (is_not_trusted), tipicamente depois de uma carga em massa feita
   com a restricao desligada. Nesse caso o otimizador nao a usa e nao ha
   garantia de que os dados a cumprem. Esperado: 0 linhas.
   --------------------------------------------------------------------------- */
SELECT 'FOREIGN KEY' AS Tipo, OBJECT_NAME(parent_object_id) AS Tabela, name AS Restricao,
       is_disabled, is_not_trusted
FROM sys.foreign_keys
WHERE is_disabled = 1 OR is_not_trusted = 1
UNION ALL
SELECT 'CHECK', OBJECT_NAME(parent_object_id), name, is_disabled, is_not_trusted
FROM sys.check_constraints
WHERE is_disabled = 1 OR is_not_trusted = 1;

-- Se aparecerem linhas, reativar e validar os dados (por tabela):
--   ALTER TABLE dbo.<Tabela> WITH CHECK CHECK CONSTRAINT ALL;
GO


/* ---------------------------------------------------------------------------
   3. OS DADOS EXISTENTES CUMPREM AS RESTRICOES
   Devolve uma linha por cada registo que viola alguma restricao.
   Esperado: nenhuma linha.
   --------------------------------------------------------------------------- */
DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS, NO_INFOMSGS;
GO


/* ==========================================
   4. TESTES NEGATIVOS
========================================== */

-- Teste 1: chave primaria repetida
-- Erro esperado: 2627 - PK_TransicaoEstado

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.TransicaoEstado
        (Entidade, EstadoOrigem, EstadoDestino)
    SELECT TOP (1)
        Entidade, EstadoOrigem, EstadoDestino
    FROM dbo.TransicaoEstado;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Chave primaria repetida aceite.';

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
   TESTES UNIQUE
========================================== */

-- Teste 2: NIF repetido
-- Erro esperado: 2627 - UQ_Cliente_NIF

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Cliente (Nome, NIF)
    SELECT TOP (1) 'Cliente Teste', NIF
    FROM dbo.Cliente;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - NIF repetido aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 3: marca repetida
-- Erro esperado: 2627 - UQ_Marca_Nome

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Marca (Nome)
    SELECT TOP (1) Nome
    FROM dbo.Marca;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Marca repetida aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 4: VIN repetido
-- Erro esperado: 2627 - UQ_Veiculo_VIN

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Veiculo
        (VIN, Ano, Cor, Preco, Condicao,
         EstadoComercial, DataEntradaStock,
         idVersao, idStand)
    SELECT TOP (1)
        VIN, Ano, Cor, Preco, Condicao,
        EstadoComercial, DataEntradaStock,
        idVersao, idStand
    FROM dbo.Veiculo;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - VIN repetido aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 5: segunda venda do mesmo veiculo
-- Erro esperado: 2627 - UQ_Venda_Veiculo

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Venda
        (DataVenda, PrecoBase, Desconto,
         ValorRetoma, PrecoFinal, idCliente,
         idVeiculo, idColaborador, idStand)
    SELECT TOP (1)
        GETDATE(), PrecoBase, Desconto,
        ValorRetoma, PrecoFinal, idCliente,
        idVeiculo, idColaborador, idStand
    FROM dbo.Venda;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Segunda venda aceite.';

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
   TESTES NOT NULL
========================================== */

-- Teste 6: cliente sem nome
-- Erro esperado: 515 - coluna Nome

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Cliente
    SET Nome = NULL;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Nome NULL aceite.';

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
   TESTES FOREIGN KEY
========================================== */

-- Teste 7: colaborador com stand inexistente
-- Erro esperado: 547 - FK_Colaborador_Stand

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Colaborador
        (Nome, Funcao, idStand)
    VALUES
        ('Colaborador Teste', 'Vendedor', -1);

    PRINT 'FALHOU - Stand inexistente aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 8: veiculo com versao inexistente
-- Erro esperado: 547 - FK_Veiculo_Versao

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Veiculo
    SET idVersao = -1;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Versao inexistente aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 9: eliminar cliente referenciado
-- Erro esperado: 547 - FOREIGN KEY

BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.Cliente
    WHERE idCliente = (
        SELECT TOP (1) idCliente
        FROM dbo.Reserva
    );

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Cliente eliminado.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 10: eliminar stand referenciado
-- Erro esperado: 547 - FOREIGN KEY

BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.Stand
    WHERE idStand = (
        SELECT TOP (1) idStand
        FROM dbo.Veiculo
    );

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Stand eliminado.';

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
   TESTES CHECK
========================================== */

-- Teste 11: condicao invalida
-- Erro esperado: 547 - CK_Veiculo_Condicao

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Veiculo
    SET Condicao = 'Seminovo';

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Condicao invalida aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 12: estado comercial invalido
-- Erro esperado: 547 - CK_Veiculo_EstadoComercial

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Veiculo
    SET EstadoComercial = 'Perdido';

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Estado invalido aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 13: preco negativo
-- Erro esperado: 547 - CK_Veiculo_Preco

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Veiculo
    SET Preco = -100;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Preco negativo aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 14: datas de reserva invalidas
-- Erro esperado: 547 - CK_Reserva_Datas

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Reserva
    SET DataFim = DATEADD(DAY, -1, DataInicio);

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Datas invalidas aceites.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 15: estado de reserva invalido
-- Erro esperado: 547 - CK_Reserva_Estado

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Reserva
    SET EstadoReserva = 'Talvez';

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Estado invalido aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 16: preco final incoerente
-- Erro esperado: 547 - CK_PropostaComercial_PrecoFinal

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.PropostaComercial
    SET PrecoFinal = PrecoBase - Desconto - ValorRetoma + 1;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Preco final incorreto aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 17: transferencia para o mesmo stand
-- Erro esperado: 547 - CK_Transferencia_Stands

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Transferencia
    SET idStandDestino = idStandOrigem;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Transferencia invalida aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO


-- Teste 18: pagamento negativo
-- Erro esperado: 547 - CK_Pagamento_Valor

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE TOP (1) dbo.Pagamento
    SET Valor = -50;

    IF @@ROWCOUNT = 0
        PRINT 'SALTADO - Sem dados.';
    ELSE
        PRINT 'FALHOU - Pagamento negativo aceite.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS CodigoErro,
           ERROR_MESSAGE() AS Erro;
END CATCH;
GO

/* ============================================================================
   NOTAS PARA O RELATORIO (seccao 6 - Regras de integridade)
   - Cada tipo de restricao protege uma coisa diferente:
       PK/UNIQUE  identidade e duplicados (NIF, VIN, uma venda por veiculo)
       FK         nao existem registos "orfaos" (reserva de um veiculo inexistente)
       CHECK      dominios e coerencia na mesma linha (estados, precos, datas)
       NOT NULL   dados obrigatorios
     O que depende de varias linhas ou tabelas (reservas sobrepostas, venda de
     veiculo reservado) nao cabe numa restricao declarativa e esta nos triggers.
   - Mostrar o resultado do passo 2 (zero restricoes nao fidedignas) e do passo 3
     (CHECKCONSTRAINTS sem linhas) como prova de que os dados sao consistentes.
   ============================================================================ */