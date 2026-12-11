USE GestaoStands;
GO

/* ---------------------------------------
   1. NUMERO DE VEICULOS VENDIDOS POR STAND
------------------------------------------ */

SELECT s.idStand,
       s.Nome AS Stand,
       COUNT(v.idVenda) AS TotalVendas
FROM dbo.Stand s
LEFT JOIN dbo.Venda v
    ON s.idStand = v.idStand
GROUP BY s.idStand, s.Nome
ORDER BY TotalVendas DESC;
GO


/* ---------------------
   2. VENDAS POR MARCA
------------------------ */

SELECT m.Nome AS Marca,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotal
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
INNER JOIN dbo.Modelo mo
    ON vs.idModelo = mo.idModelo
INNER JOIN dbo.Marca m
    ON mo.idMarca = m.idMarca
GROUP BY m.idMarca, m.Nome
ORDER BY TotalVendas DESC;
GO


/* ---------------------
   3. VENDAS POR MODELO
------------------------ */

SELECT m.Nome AS Marca,
       mo.Nome AS Modelo,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotal
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
INNER JOIN dbo.Modelo mo
    ON vs.idModelo = mo.idModelo
INNER JOIN dbo.Marca m
    ON mo.idMarca = m.idMarca
GROUP BY m.Nome, mo.idModelo, mo.Nome
ORDER BY TotalVendas DESC;
GO


/* -----------------------------
   4. ELETRICOS VERSUS HIBRIDOS
-------------------------------- */

SELECT vs.TipoVeiculo,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotal
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
GROUP BY vs.TipoVeiculo
ORDER BY TotalVendas DESC;
GO


/* -------------------------
   5. NOVOS VERSUS USADOS
---------------------------- */

SELECT ve.Condicao,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotal
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
GROUP BY ve.Condicao
ORDER BY TotalVendas DESC;
GO


/* -------------------------------
   6. EVOLUCAO MENSAL DAS VENDAS
---------------------------------- */

SELECT YEAR(DataVenda) AS Ano,
       MONTH(DataVenda) AS Mes,
       COUNT(*) AS TotalVendas,
       SUM(PrecoFinal) AS ValorTotal
FROM dbo.Venda
GROUP BY YEAR(DataVenda), MONTH(DataVenda)
ORDER BY Ano, Mes;
GO


/* -------------------------
   7. VALOR MEDIO DE VENDA
---------------------------- */

SELECT COUNT(*) AS TotalVendas,
       CAST(AVG(PrecoFinal) AS DECIMAL(12,2))
           AS ValorMedioVenda,
       MIN(PrecoFinal) AS MenorVenda,
       MAX(PrecoFinal) AS MaiorVenda
FROM dbo.Venda;
GO


/* ----------------------------
   8. VALOR MEDIO DAS RETOMAS
------------------------------- */

SELECT COUNT(*) AS TotalVendasComRetoma,
       CAST(AVG(ValorRetoma) AS DECIMAL(12,2))
           AS ValorMedioRetoma,
       SUM(ValorRetoma) AS ValorTotalRetomas
FROM dbo.Venda
WHERE idRetoma IS NOT NULL;
GO


/* ----------------------------------------
   9. VENDEDORES COM MAIOR VOLUME DE VENDAS
------------------------------------------- */

SELECT c.idColaborador,
       c.Nome AS Vendedor,
       COUNT(v.idVenda) AS TotalVendas,
       SUM(v.PrecoFinal) AS ValorTotalVendas
FROM dbo.Colaborador c
INNER JOIN dbo.Venda v
    ON c.idColaborador = v.idColaborador
WHERE c.Funcao = 'Vendedor'
GROUP BY c.idColaborador, c.Nome
ORDER BY ValorTotalVendas DESC;
GO


/* -----------------------------------------
   10. MODELOS COM MAIOR NUMERO DE RESERVAS
-------------------------------------------- */

SELECT m.Nome AS Marca,
       mo.Nome AS Modelo,
       COUNT(r.idReserva) AS TotalReservas
FROM dbo.Reserva r
INNER JOIN dbo.Veiculo ve
    ON r.idVeiculo = ve.idVeiculo
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
INNER JOIN dbo.Modelo mo
    ON vs.idModelo = mo.idModelo
INNER JOIN dbo.Marca m
    ON mo.idMarca = m.idMarca
GROUP BY m.Nome, mo.idModelo, mo.Nome
ORDER BY TotalReservas DESC;
GO


/* --------------------------------------------
   11. TAXA DE CONVERSAO DE TEST-DRIVES EM VENDAS
----------------------------------------------- */

SELECT COUNT(t.idTestDrive) AS TotalTestDrives,
       COUNT(v.idVenda) AS TestDrivesConvertidos,
       CAST(
           100.0 * COUNT(v.idVenda) /
           NULLIF(COUNT(t.idTestDrive), 0)
           AS DECIMAL(5,2)
       ) AS TaxaConversaoPercentagem
FROM dbo.TestDrive t
LEFT JOIN dbo.Venda v
    ON t.idCliente = v.idCliente
    AND t.idVeiculo = v.idVeiculo
    AND v.DataVenda >= t.DataFim
WHERE t.EstadoTestDrive = 'Realizado';
GO


/* ---------------------------------------------
   12. AUTONOMIA MEDIA DOS VEICULOS COMERCIALIZADOS
------------------------------------------------ */

SELECT vs.TipoVeiculo,
       COUNT(*) AS TotalVeiculosComAutonomia,
       CAST(AVG(CAST(vs.AutonomiaKm AS DECIMAL(10,2)))
           AS DECIMAL(10,2)) AS AutonomiaMediaKm
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
WHERE vs.AutonomiaKm IS NOT NULL
GROUP BY vs.TipoVeiculo;
GO


/* --------------------------------
   13. RELACAO ENTRE PRECO E AUTONOMIA
----------------------------------- */

SELECT ve.idVeiculo,
       m.Nome AS Marca,
       mo.Nome AS Modelo,
       vs.Nome AS Versao,
       vs.TipoVeiculo,
       ve.Preco,
       vs.AutonomiaKm,
       CAST(ve.Preco / vs.AutonomiaKm
           AS DECIMAL(12,2)) AS PrecoPorKmAutonomia
FROM dbo.Veiculo ve
INNER JOIN dbo.Versao vs
    ON ve.idVersao = vs.idVersao
INNER JOIN dbo.Modelo mo
    ON vs.idModelo = mo.idModelo
INNER JOIN dbo.Marca m
    ON mo.idMarca = m.idMarca
WHERE vs.AutonomiaKm > 0
AND ve.EstadoComercial = 'Disponivel'
ORDER BY PrecoPorKmAutonomia;
GO


/* -----------------------------
   14. ORIGEM DOS VEICULOS USADOS
-------------------------------- */

SELECT Origem,
       COUNT(*) AS TotalVeiculos,
       CAST(AVG(ValorAquisicao) AS DECIMAL(12,2))
           AS ValorMedioAquisicao
FROM dbo.VeiculoUsado
GROUP BY Origem
ORDER BY TotalVeiculos DESC;
GO


/* ------------------------------------
   15. TEMPO MEDIO DE PERMANENCIA EM STOCK
--------------------------------------- */

-- Tempo medio entre a entrada em stock e a venda

SELECT CAST(
           AVG(CAST(
               DATEDIFF(DAY, ve.DataEntradaStock, v.DataVenda)
               AS DECIMAL(10,2)
           ))
           AS DECIMAL(10,2)
       ) AS TempoMedioStockDias
FROM dbo.Venda v
INNER JOIN dbo.Veiculo ve
    ON v.idVeiculo = ve.idVeiculo;
GO

-- Tempo medio em stock dos veiculos ainda nao vendidos

SELECT CAST(
           AVG(CAST(
               DATEDIFF(DAY, DataEntradaStock, GETDATE())
               AS DECIMAL(10,2)
           ))
           AS DECIMAL(10,2)
       ) AS TempoMedioStockAtualDias
FROM dbo.Veiculo
WHERE EstadoComercial <> 'Vendido';
GO


/* --------------------------------
   16. STOCK DISPONIVEL POR STAND
----------------------------------- */

SELECT s.Nome AS Stand,
       COUNT(ve.idVeiculo) AS TotalDisponiveis,
       SUM(ve.Preco) AS ValorTotalStock
FROM dbo.Stand s
LEFT JOIN dbo.Veiculo ve
    ON s.idStand = ve.idStand
    AND ve.EstadoComercial = 'Disponivel'
GROUP BY s.idStand, s.Nome
ORDER BY TotalDisponiveis DESC;
GO


/* -------------------------------------
   17. METODOS DE PAGAMENTO MAIS UTILIZADOS
---------------------------------------- */

SELECT MetodoPagamento,
       COUNT(*) AS TotalPagamentos,
       SUM(Valor) AS ValorTotal
FROM dbo.Pagamento
WHERE EstadoPagamento = 'Confirmado'
GROUP BY MetodoPagamento
ORDER BY TotalPagamentos DESC;
GO


/* -----------------------------------------
   18. PERCENTAGEM DE VENDAS COM FINANCIAMENTO
-------------------------------------------- */

SELECT COUNT(v.idVenda) AS TotalVendas,
       COUNT(f.idFinanciamento) AS VendasComFinanciamento,
       CAST(
           100.0 * COUNT(f.idFinanciamento) /
           NULLIF(COUNT(v.idVenda), 0)
           AS DECIMAL(5,2)
       ) AS PercentagemFinanciamento
FROM dbo.Venda v
LEFT JOIN dbo.Financiamento f
    ON v.idVenda = f.idVenda
    AND f.EstadoFinanciamento = 'Aprovado';
GO