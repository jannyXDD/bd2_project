/* ============================================================================
   10_ValidacaoRestricoes.sql
   Base de dados: GestaoStands
   Requer: 02 e 03 (restricoes) e dados carregados

   Valida as restricoes das tabelas em quatro passos:
     1. INVENTARIO       o que existe (PK, FK, UNIQUE, CHECK, DEFAULT por tabela)
     2. CONFIANCA        nenhuma restricao desativada nem "nao fidedigna"
     3. DADOS EXISTENTES os dados ja carregados cumprem todas as restricoes
     4. TESTES NEGATIVOS operacoes invalidas sao mesmo rejeitadas

   Os testes do passo 4 correm cada um dentro de uma transacao que e sempre
   desfeita, por isso nao deixam dados na base. Podem correr-se de uma vez.
   ============================================================================ */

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


/* ---------------------------------------------------------------------------
   4. TESTES NEGATIVOS
   Cada teste tenta uma operacao INVALIDA e espera que seja rejeitada.
     OK       a base rejeitou a operacao (mostra a mensagem de erro)
     FALHOU   a operacao foi aceite: falta ou esta mal definida uma restricao
     SALTADO  nao ha dados para montar o teste (tabela vazia)
   --------------------------------------------------------------------------- */
CREATE PROCEDURE #Rejeitado
    @Descricao NVARCHAR(200),
    @Sql       NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT = -1, @Completo NVARCHAR(MAX) = @Sql + N'; SET @n = @@ROWCOUNT;';

    BEGIN TRANSACTION;
    BEGIN TRY
        EXEC sys.sp_executesql @Completo, N'@n INT OUTPUT', @n = @n OUTPUT;
        IF @n = 0
            PRINT CONCAT('SALTADO ', @Descricao, ' (sem dados para testar)');
        ELSE
            PRINT CONCAT('FALHOU  ', @Descricao, ' (a operacao foi aceite!)');
    END TRY
    BEGIN CATCH
        PRINT CONCAT('OK      ', @Descricao, '  ->  ', LEFT(ERROR_MESSAGE(), 150));
    END CATCH;
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
END
GO

SET NOCOUNT ON;
PRINT '--- UNIQUE ---';
EXEC #Rejeitado N'Cliente com NIF repetido',
     N'INSERT dbo.Cliente (Nome, NIF) SELECT TOP (1) ''TESTE dup'', NIF FROM dbo.Cliente';
EXEC #Rejeitado N'Marca com nome repetido',
     N'INSERT dbo.Marca (Nome) SELECT TOP (1) Nome FROM dbo.Marca';
EXEC #Rejeitado N'Veiculo com VIN repetido',
     N'INSERT dbo.Veiculo (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
       SELECT TOP (1) VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand FROM dbo.Veiculo';
EXEC #Rejeitado N'Segunda venda do mesmo veiculo',
     N'INSERT dbo.Venda (DataVenda, PrecoBase, Desconto, ValorRetoma, PrecoFinal, idCliente, idVeiculo, idColaborador, idStand)
       SELECT TOP (1) GETDATE(), PrecoBase, Desconto, ValorRetoma, PrecoFinal, idCliente, idVeiculo, idColaborador, idStand FROM dbo.Venda';

PRINT '--- NOT NULL ---';
EXEC #Rejeitado N'Cliente sem nome',
     N'INSERT dbo.Cliente (Nome, NIF) VALUES (NULL, ''900000099'')';

PRINT '--- FOREIGN KEY ---';
EXEC #Rejeitado N'Colaborador com stand inexistente',
     N'INSERT dbo.Colaborador (Nome, Funcao, idStand) VALUES (''TESTE'', ''Vendedor'', -1)';
EXEC #Rejeitado N'Veiculo com versao inexistente',
     N'INSERT dbo.Veiculo (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
       SELECT TOP (1) ''TESTE00000000001'', Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, -1, idStand FROM dbo.Veiculo';
EXEC #Rejeitado N'Apagar cliente que tem reservas',
     N'DELETE FROM dbo.Cliente WHERE idCliente IN (SELECT TOP (1) idCliente FROM dbo.Reserva)';
EXEC #Rejeitado N'Apagar stand que tem veiculos',
     N'DELETE FROM dbo.Stand WHERE idStand IN (SELECT TOP (1) idStand FROM dbo.Veiculo)';

PRINT '--- CHECK ---';
EXEC #Rejeitado N'Veiculo com condicao invalida',
     N'INSERT dbo.Veiculo (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
       SELECT TOP (1) ''TESTE00000000002'', Ano, Cor, Preco, ''Seminovo'', EstadoComercial, DataEntradaStock, idVersao, idStand FROM dbo.Veiculo';
EXEC #Rejeitado N'Veiculo com estado comercial invalido',
     N'INSERT dbo.Veiculo (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
       SELECT TOP (1) ''TESTE00000000003'', Ano, Cor, Preco, Condicao, ''Perdido'', DataEntradaStock, idVersao, idStand FROM dbo.Veiculo';
EXEC #Rejeitado N'Veiculo com preco negativo',
     N'INSERT dbo.Veiculo (VIN, Ano, Cor, Preco, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand)
       SELECT TOP (1) ''TESTE00000000004'', Ano, Cor, -100, Condicao, EstadoComercial, DataEntradaStock, idVersao, idStand FROM dbo.Veiculo';
EXEC #Rejeitado N'Reserva com DataFim anterior a DataInicio',
     N'INSERT dbo.Reserva (DataInicio, DataFim, EstadoReserva, idCliente, idVeiculo, idColaborador, idStand)
       SELECT TOP (1) ''2031-01-02'', ''2031-01-01'', ''Pendente'',
              (SELECT TOP (1) idCliente FROM dbo.Cliente), v.idVeiculo, (SELECT TOP (1) idColaborador FROM dbo.Colaborador), v.idStand
       FROM dbo.Veiculo v';
EXEC #Rejeitado N'Reserva com estado invalido',
     N'INSERT dbo.Reserva (DataInicio, DataFim, EstadoReserva, idCliente, idVeiculo, idColaborador, idStand)
       SELECT TOP (1) ''2031-01-01'', ''2031-01-02'', ''Talvez'',
              (SELECT TOP (1) idCliente FROM dbo.Cliente), v.idVeiculo, (SELECT TOP (1) idColaborador FROM dbo.Colaborador), v.idStand
       FROM dbo.Veiculo v';
EXEC #Rejeitado N'Proposta com PrecoFinal incoerente (1000 - 100 <> 1000)',
     N'INSERT dbo.PropostaComercial (DataProposta, DataValidade, PrecoBase, Desconto, ValorRetoma, PrecoFinal, EstadoProposta,
                                     idCliente, idVeiculo, idColaborador, idStand)
       SELECT TOP (1) CAST(GETDATE() AS DATE), CAST(GETDATE() AS DATE), 1000, 100, 0, 1000, ''Emitida'',
              (SELECT TOP (1) idCliente FROM dbo.Cliente), v.idVeiculo, (SELECT TOP (1) idColaborador FROM dbo.Colaborador), v.idStand
       FROM dbo.Veiculo v';
EXEC #Rejeitado N'Transferencia com origem igual ao destino',
     N'INSERT dbo.Transferencia (DataPedido, EstadoTransferencia, idVeiculo, idStandOrigem, idStandDestino, idColaborador)
       SELECT TOP (1) GETDATE(), ''EmTransito'', v.idVeiculo, v.idStand, v.idStand, (SELECT TOP (1) idColaborador FROM dbo.Colaborador)
       FROM dbo.Veiculo v';
EXEC #Rejeitado N'Pagamento com valor negativo',
     N'INSERT dbo.Pagamento (DataPagamento, Valor, MetodoPagamento, EstadoPagamento, idVenda)
       SELECT TOP (1) GETDATE(), -50, ''Transferencia'', ''Pago'', idVenda FROM dbo.Venda';
GO

DROP PROCEDURE #Rejeitado;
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