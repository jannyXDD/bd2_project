USE GestaoStands;
GO

-- Criacao da tabela Stand

CREATE TABLE Stand
(
    idStand INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    Regiao VARCHAR(50) NOT NULL,
    Morada VARCHAR(200) NOT NULL,
    Telefone VARCHAR(15),
    Email VARCHAR(100),

    CONSTRAINT PK_Stand PRIMARY KEY (idStand)
)
ON Dados;
GO


-- Criacao da tabela Cliente

CREATE TABLE Cliente
(
    idCliente INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    NIF VARCHAR(9) NOT NULL,
    Telefone VARCHAR(15),
    Email VARCHAR(100),
    Morada VARCHAR(200),

    CONSTRAINT PK_Cliente PRIMARY KEY (idCliente),
    CONSTRAINT UQ_Cliente_NIF UNIQUE (NIF)
)
ON Dados;
GO


-- Criacao da tabela Colaborador

CREATE TABLE Colaborador
(
    idColaborador INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    Funcao VARCHAR(50) NOT NULL,
    Telefone VARCHAR(15),
    Email VARCHAR(100),
    idStand INT NOT NULL,

    CONSTRAINT PK_Colaborador PRIMARY KEY (idColaborador),

    CONSTRAINT FK_Colaborador_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Marca

CREATE TABLE Marca
(
    idMarca INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(50) NOT NULL,

    CONSTRAINT PK_Marca PRIMARY KEY (idMarca),
    CONSTRAINT UQ_Marca_Nome UNIQUE (Nome)
)
ON Dados;
GO

-- Criacao da tabela Modelo

CREATE TABLE Modelo
(
    idModelo INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(50) NOT NULL,
    idMarca INT NOT NULL,

    CONSTRAINT PK_Modelo PRIMARY KEY (idModelo),

    CONSTRAINT FK_Modelo_Marca
    FOREIGN KEY (idMarca)
    REFERENCES Marca(idMarca),

    CONSTRAINT UQ_Modelo UNIQUE (Nome, idMarca)
)
ON Dados;
GO


-- Criacao da tabela Versao

CREATE TABLE Versao
(
    idVersao INT IDENTITY(1,1) NOT NULL,
    Nome VARCHAR(100) NOT NULL,
    TipoVeiculo VARCHAR(20) NOT NULL,
    PotenciaEletricaKW INT NOT NULL,
    AutonomiaKm INT,
    CapacidadeBateriaKWh DECIMAL(6,2),
    ConsumoKWh100Km DECIMAL(6,2),
    TipoCarregamento VARCHAR(50),
    TempoCarregamentoMin INT,
    TipoConector VARCHAR(50),
    CilindradaCC INT,
    PotenciaCombustaoKW INT,
    idModelo INT NOT NULL,

    CONSTRAINT PK_Versao PRIMARY KEY (idVersao),

    CONSTRAINT FK_Versao_Modelo
    FOREIGN KEY (idModelo)
    REFERENCES Modelo(idModelo),

    CONSTRAINT UQ_Versao UNIQUE (Nome, idModelo)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Veiculo

CREATE TABLE Veiculo
(
    idVeiculo INT IDENTITY(1,1) NOT NULL,
    VIN VARCHAR(17) NOT NULL,
    Ano INT NOT NULL,
    Cor VARCHAR(50) NOT NULL,
    Preco DECIMAL(12,2) NOT NULL,
    Condicao VARCHAR(10) NOT NULL,
    EstadoComercial VARCHAR(30) NOT NULL,
    DataEntradaStock DATE NOT NULL,
    idVersao INT NOT NULL,
    idStand INT NOT NULL,

    CONSTRAINT PK_Veiculo PRIMARY KEY (idVeiculo),

    CONSTRAINT UQ_Veiculo_VIN UNIQUE (VIN),

    CONSTRAINT FK_Veiculo_Versao
    FOREIGN KEY (idVersao)
    REFERENCES Versao(idVersao),

    CONSTRAINT FK_Veiculo_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand)
)
ON Dados;
GO


-- Criacao da tabela VeiculoUsado

CREATE TABLE VeiculoUsado
(
    idVeiculo INT NOT NULL,
    DataPrimeiraMatricula DATE NOT NULL,
    Quilometragem INT NOT NULL,
    NumeroProprietarios INT,
    EstadoGeral VARCHAR(50) NOT NULL,
    ValorAquisicao DECIMAL(12,2) NOT NULL,
    ValorAvaliacao DECIMAL(12,2),
    EstadoBateria DECIMAL(5,2),
    Origem VARCHAR(30) NOT NULL,

    CONSTRAINT PK_VeiculoUsado 
    PRIMARY KEY (idVeiculo),

    CONSTRAINT FK_VeiculoUsado_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Retoma

CREATE TABLE Retoma
(
    idRetoma INT IDENTITY(1,1) NOT NULL,
    VIN VARCHAR(17) NOT NULL,
    Ano INT NOT NULL,
    Cor VARCHAR(50),
    DataPrimeiraMatricula DATE NOT NULL,
    NumeroProprietarios INT,
    DataRetoma DATE NOT NULL,
    EstadoRetoma VARCHAR(30) NOT NULL,
    idCliente INT NOT NULL,
    idVersao INT NOT NULL,
    idVeiculoStock INT,

    CONSTRAINT PK_Retoma PRIMARY KEY (idRetoma),

    CONSTRAINT FK_Retoma_Cliente
    FOREIGN KEY (idCliente)
    REFERENCES Cliente(idCliente),

    CONSTRAINT FK_Retoma_Versao
    FOREIGN KEY (idVersao)
    REFERENCES Versao(idVersao),

    CONSTRAINT FK_Retoma_Veiculo
    FOREIGN KEY (idVeiculoStock)
    REFERENCES Veiculo(idVeiculo)
)
ON Dados;
GO


-- Criacao da tabela AvaliacaoRetoma

CREATE TABLE AvaliacaoRetoma
(
    idAvaliacao INT IDENTITY(1,1) NOT NULL,
    DataAvaliacao DATE NOT NULL,
    Quilometragem INT NOT NULL,
    EstadoGeral VARCHAR(50) NOT NULL,
    EstadoBateria DECIMAL(5,2),
    ValorAvaliacao DECIMAL(12,2) NOT NULL,
    Resultado VARCHAR(30) NOT NULL,
    Observacoes VARCHAR(500),
    idRetoma INT NOT NULL,
    idColaborador INT NOT NULL,

    CONSTRAINT PK_AvaliacaoRetoma
    PRIMARY KEY (idAvaliacao),

    CONSTRAINT FK_AvaliacaoRetoma_Retoma
    FOREIGN KEY (idRetoma)
    REFERENCES Retoma(idRetoma),

    CONSTRAINT FK_AvaliacaoRetoma_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Reserva

CREATE TABLE Reserva
(
    idReserva INT IDENTITY(1,1) NOT NULL,
    DataInicio DATETIME NOT NULL,
    DataFim DATETIME NOT NULL,
    EstadoReserva VARCHAR(30) NOT NULL,
    idCliente INT NOT NULL,
    idVeiculo INT NOT NULL,
    idColaborador INT NOT NULL,
    idStand INT NOT NULL,

    CONSTRAINT PK_Reserva PRIMARY KEY (idReserva),

    CONSTRAINT FK_Reserva_Cliente
    FOREIGN KEY (idCliente)
    REFERENCES Cliente(idCliente),

    CONSTRAINT FK_Reserva_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_Reserva_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador),

    CONSTRAINT FK_Reserva_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand)
)
ON Dados;
GO


-- Criacao da tabela TestDrive

CREATE TABLE TestDrive
(
    idTestDrive INT IDENTITY(1,1) NOT NULL,
    DataInicio DATETIME NOT NULL,
    DataFim DATETIME NOT NULL,
    EstadoTestDrive VARCHAR(30) NOT NULL,
    Observacoes VARCHAR(500),
    idCliente INT NOT NULL,
    idVeiculo INT NOT NULL,
    idColaborador INT NOT NULL,
    idStand INT NOT NULL,

    CONSTRAINT PK_TestDrive PRIMARY KEY (idTestDrive),

    CONSTRAINT FK_TestDrive_Cliente
    FOREIGN KEY (idCliente)
    REFERENCES Cliente(idCliente),

    CONSTRAINT FK_TestDrive_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_TestDrive_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador),

    CONSTRAINT FK_TestDrive_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela PropostaComercial

CREATE TABLE PropostaComercial
(
    idProposta INT IDENTITY(1,1) NOT NULL,
    DataProposta DATE NOT NULL,
    DataValidade DATE NOT NULL,
    PrecoBase DECIMAL(12,2) NOT NULL,
    Desconto DECIMAL(12,2) NOT NULL,
    ValorRetoma DECIMAL(12,2) NOT NULL,
    PrecoFinal DECIMAL(12,2) NOT NULL,
    CondicoesPagamento VARCHAR(500),
    EstadoProposta VARCHAR(30) NOT NULL,
    idCliente INT NOT NULL,
    idVeiculo INT NOT NULL,
    idColaborador INT NOT NULL,
    idStand INT NOT NULL,
    idRetoma INT,

    CONSTRAINT PK_PropostaComercial
    PRIMARY KEY (idProposta),

    CONSTRAINT FK_PropostaComercial_Cliente
    FOREIGN KEY (idCliente)
    REFERENCES Cliente(idCliente),

    CONSTRAINT FK_PropostaComercial_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_PropostaComercial_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador),

    CONSTRAINT FK_PropostaComercial_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand),

    CONSTRAINT FK_PropostaComercial_Retoma
    FOREIGN KEY (idRetoma)
    REFERENCES Retoma(idRetoma)
)
ON Dados;
GO


-- Criacao da tabela Venda

CREATE TABLE Venda
(
    idVenda INT IDENTITY(1,1) NOT NULL,
    DataVenda DATETIME NOT NULL,
    PrecoBase DECIMAL(12,2) NOT NULL,
    Desconto DECIMAL(12,2) NOT NULL,
    ValorRetoma DECIMAL(12,2) NOT NULL,
    PrecoFinal DECIMAL(12,2) NOT NULL,
    idCliente INT NOT NULL,
    idVeiculo INT NOT NULL,
    idColaborador INT NOT NULL,
    idStand INT NOT NULL,
    idProposta INT,
    idRetoma INT,
    idReserva INT,

    CONSTRAINT PK_Venda PRIMARY KEY (idVenda),

    CONSTRAINT UQ_Venda_Veiculo UNIQUE (idVeiculo),

    CONSTRAINT FK_Venda_Cliente
    FOREIGN KEY (idCliente)
    REFERENCES Cliente(idCliente),

    CONSTRAINT FK_Venda_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_Venda_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador),

    CONSTRAINT FK_Venda_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand),

    CONSTRAINT FK_Venda_PropostaComercial
    FOREIGN KEY (idProposta)
    REFERENCES PropostaComercial(idProposta),

    CONSTRAINT FK_Venda_Retoma
    FOREIGN KEY (idRetoma)
    REFERENCES Retoma(idRetoma),

    CONSTRAINT FK_Venda_Reserva
    FOREIGN KEY (idReserva)
    REFERENCES Reserva(idReserva)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Pagamento

CREATE TABLE Pagamento
(
    idPagamento INT IDENTITY(1,1) NOT NULL,
    DataPagamento DATETIME NOT NULL,
    Valor DECIMAL(12,2) NOT NULL,
    MetodoPagamento VARCHAR(50) NOT NULL,
    EstadoPagamento VARCHAR(30) NOT NULL,
    Referencia VARCHAR(100),
    idVenda INT NOT NULL,

    CONSTRAINT PK_Pagamento
    PRIMARY KEY (idPagamento),

    CONSTRAINT FK_Pagamento_Venda
    FOREIGN KEY (idVenda)
    REFERENCES Venda(idVenda)
)
ON Dados;
GO


-- Criacao da tabela Financiamento

CREATE TABLE Financiamento
(
    idFinanciamento INT IDENTITY(1,1) NOT NULL,
    EntidadeFinanceira VARCHAR(100) NOT NULL,
    ValorFinanciado DECIMAL(12,2) NOT NULL,
    NumeroPrestacoes INT NOT NULL,
    TaxaJuro DECIMAL(5,2),
    DataFinanciamento DATE NOT NULL,
    EstadoFinanciamento VARCHAR(30) NOT NULL,
    idVenda INT NOT NULL,

    CONSTRAINT PK_Financiamento
    PRIMARY KEY (idFinanciamento),

    CONSTRAINT UQ_Financiamento_Venda
    UNIQUE (idVenda),

    CONSTRAINT FK_Financiamento_Venda
    FOREIGN KEY (idVenda)
    REFERENCES Venda(idVenda)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela Transferencia

CREATE TABLE Transferencia
(
    idTransferencia INT IDENTITY(1,1) NOT NULL,
    DataPedido DATETIME NOT NULL,
    DataSaida DATETIME,
    DataChegada DATETIME,
    EstadoTransferencia VARCHAR(30) NOT NULL,
    Observacoes VARCHAR(500),
    idVeiculo INT NOT NULL,
    idStandOrigem INT NOT NULL,
    idStandDestino INT NOT NULL,
    idColaborador INT NOT NULL,

    CONSTRAINT PK_Transferencia
    PRIMARY KEY (idTransferencia),

    CONSTRAINT FK_Transferencia_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_Transferencia_StandOrigem
    FOREIGN KEY (idStandOrigem)
    REFERENCES Stand(idStand),

    CONSTRAINT FK_Transferencia_StandDestino
    FOREIGN KEY (idStandDestino)
    REFERENCES Stand(idStand),

    CONSTRAINT FK_Transferencia_Colaborador
    FOREIGN KEY (idColaborador)
    REFERENCES Colaborador(idColaborador)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela PontoCarregamento

CREATE TABLE PontoCarregamento
(
    idPontoCarregamento INT IDENTITY(1,1) NOT NULL,
    Codigo VARCHAR(20) NOT NULL,
    TipoCarregamento VARCHAR(30) NOT NULL,
    PotenciaKW DECIMAL(6,2) NOT NULL,
    TipoConector VARCHAR(50) NOT NULL,
    Localizacao VARCHAR(100) NOT NULL,
    EstadoFuncionamento VARCHAR(30) NOT NULL,
    idStand INT NOT NULL,

    CONSTRAINT PK_PontoCarregamento
    PRIMARY KEY (idPontoCarregamento),

    CONSTRAINT UQ_PontoCarregamento
    UNIQUE (Codigo, idStand),

    CONSTRAINT FK_PontoCarregamento_Stand
    FOREIGN KEY (idStand)
    REFERENCES Stand(idStand)
)
ON Dados;
GO

USE GestaoStands;
GO

-- Criacao da tabela HistoricoVeiculo

CREATE TABLE HistoricoVeiculo
(
    idHistorico INT IDENTITY(1,1) NOT NULL,
    DataAlteracao DATETIME NOT NULL,
    PrecoAnterior DECIMAL(12,2) NOT NULL,
    PrecoNovo DECIMAL(12,2) NOT NULL,
    EstadoAnterior VARCHAR(30) NOT NULL,
    EstadoNovo VARCHAR(30) NOT NULL,
    idStandAnterior INT NOT NULL,
    idStandNovo INT NOT NULL,
    Utilizador VARCHAR(128) NOT NULL,
    idVeiculo INT NOT NULL,

    CONSTRAINT PK_HistoricoVeiculo
    PRIMARY KEY (idHistorico),

    CONSTRAINT FK_HistoricoVeiculo_Veiculo
    FOREIGN KEY (idVeiculo)
    REFERENCES Veiculo(idVeiculo),

    CONSTRAINT FK_HistoricoVeiculo_StandAnterior
    FOREIGN KEY (idStandAnterior)
    REFERENCES Stand(idStand),

    CONSTRAINT FK_HistoricoVeiculo_StandNovo
    FOREIGN KEY (idStandNovo)
    REFERENCES Stand(idStand)
)
ON Dados;
GO


-- Criacao da tabela AuditoriaVenda

CREATE TABLE AuditoriaVenda
(
    idAuditoria INT IDENTITY(1,1) NOT NULL,
    idVenda INT NOT NULL,
    Operacao VARCHAR(10) NOT NULL,
    DataOperacao DATETIME NOT NULL,
    PrecoAnterior DECIMAL(12,2),
    PrecoNovo DECIMAL(12,2),
    Utilizador VARCHAR(128) NOT NULL,

    CONSTRAINT PK_AuditoriaVenda
    PRIMARY KEY (idAuditoria)
)
ON Dados;
GO

-- Criacao da tabela TransicaoEstado
CREATE TABLE TransicaoEstado
(
    Entidade VARCHAR(50) NOT NULL,
    EstadoOrigem VARCHAR(50) NOT NULL,
    EstadoDestino VARCHAR(50) NOT NULL,

    CONSTRAINT PK_TransicaoEstado
    PRIMARY KEY (Entidade, EstadoOrigem, EstadoDestino)
);
GO

-- Restricoes CHECK da tabela Veiculo

ALTER TABLE Veiculo
ADD CONSTRAINT CK_Veiculo_Condicao
CHECK (Condicao IN ('Novo', 'Usado'));
GO

ALTER TABLE Veiculo
ADD CONSTRAINT CK_Veiculo_EstadoComercial
CHECK (EstadoComercial IN ('Disponivel', 'Reservado',
    'Vendido', 'EmTransferencia', 'Indisponivel'));
GO

ALTER TABLE Veiculo
ADD CONSTRAINT CK_Veiculo_Preco
CHECK (Preco > 0);
GO


-- Restricoes CHECK da tabela Reserva

ALTER TABLE Reserva
ADD CONSTRAINT CK_Reserva_Datas
CHECK (DataFim > DataInicio);
GO

ALTER TABLE Reserva
ADD CONSTRAINT CK_Reserva_Estado
CHECK (EstadoReserva IN ('Pendente', 'Confirmada',
    'Cancelada', 'Expirada', 'Concluida'));
GO


-- Restricao CHECK da tabela PropostaComercial

ALTER TABLE PropostaComercial
ADD CONSTRAINT CK_PropostaComercial_PrecoFinal
CHECK (PrecoFinal = PrecoBase - Desconto - ValorRetoma);
GO


-- Restricao CHECK da tabela Transferencia

ALTER TABLE Transferencia
ADD CONSTRAINT CK_Transferencia_Stands
CHECK (idStandOrigem <> idStandDestino);
GO


-- Restricao CHECK da tabela Pagamento

ALTER TABLE Pagamento
ADD CONSTRAINT CK_Pagamento_Valor
CHECK (Valor > 0);
GO