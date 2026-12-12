USE GestaoStands;
GO

-- Remover os indices caso ja existam

IF EXISTS (
    SELECT * FROM sys.indexes
    WHERE OBJECT_ID = OBJECT_ID('dbo.Veiculo')
    AND name = 'IX_Veiculo_Stock'
)
    DROP INDEX dbo.Veiculo.IX_Veiculo_Stock;
GO

IF EXISTS (
    SELECT * FROM sys.indexes
    WHERE OBJECT_ID = OBJECT_ID('dbo.Reserva')
    AND name = 'IX_Reserva_Veiculo_Data'
)
    DROP INDEX dbo.Reserva.IX_Reserva_Veiculo_Data;
GO

IF EXISTS (
    SELECT * FROM sys.indexes
    WHERE OBJECT_ID = OBJECT_ID('dbo.Venda')
    AND name = 'IX_Venda_Stand_Data'
)
    DROP INDEX dbo.Venda.IX_Venda_Stand_Data;
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- ==========================================
-- CENARIO 1 - Pesquisa de veiculos em stock
-- ==========================================

-- Consulta antes da criacao do indice

SELECT idVeiculo,
       idStand,
       EstadoComercial,
       Preco
FROM dbo.Veiculo
WHERE idStand = 1
AND EstadoComercial = 'Disponivel'
AND Preco BETWEEN 39000 AND 40000;
GO

-- Criacao do indice nao clusterizado composto

CREATE NONCLUSTERED INDEX IX_Veiculo_Stock
ON dbo.Veiculo (idStand, EstadoComercial, Preco)
ON Indices;
GO

-- Consulta depois da criacao do indice

SELECT idVeiculo,
       idStand,
       EstadoComercial,
       Preco
FROM dbo.Veiculo
WHERE idStand = 1
AND EstadoComercial = 'Disponivel'
AND Preco BETWEEN 39000 AND 40000;
GO


-- ==========================================
-- CENARIO 2 - Pesquisa de reservas
-- ==========================================

-- Consulta antes da criacao do indice

SELECT idReserva,
       idVeiculo,
       EstadoReserva,
       DataInicio,
       DataFim
FROM dbo.Reserva
WHERE idVeiculo = 141
AND EstadoReserva IN ('Pendente', 'Confirmada')
AND DataInicio < '2030-12-31'
AND DataFim > '2025-01-01';
GO

-- Criacao do indice nao clusterizado composto

CREATE NONCLUSTERED INDEX IX_Reserva_Veiculo_Data
ON dbo.Reserva (idVeiculo, EstadoReserva, DataInicio, DataFim)
ON Indices;
GO

-- Consulta depois da criacao do indice

SELECT idReserva,
       idVeiculo,
       EstadoReserva,
       DataInicio,
       DataFim
FROM dbo.Reserva
WHERE idVeiculo = 141
AND EstadoReserva IN ('Pendente', 'Confirmada')
AND DataInicio < '2030-12-31'
AND DataFim > '2025-01-01';
GO

-- ==========================================
-- CENARIO 3 - Vendas por stand e data
-- ==========================================

-- Consulta antes da criacao do indice

SELECT idVenda,
       idStand,
       DataVenda,
       PrecoFinal
FROM dbo.Venda
WHERE idStand = 1
AND DataVenda >= '2025-01-01'
AND DataVenda < '2030-01-01';
GO

-- Criacao do indice nao clusterizado composto

CREATE NONCLUSTERED INDEX IX_Venda_Stand_Data
ON dbo.Venda (idStand, DataVenda, PrecoFinal)
ON Indices;
GO

-- Consulta depois da criacao do indice

SELECT idVenda,
       idStand,
       DataVenda,
       PrecoFinal
FROM dbo.Venda
WHERE idStand = 1
AND DataVenda >= '2025-01-01'
AND DataVenda < '2030-01-01';
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO