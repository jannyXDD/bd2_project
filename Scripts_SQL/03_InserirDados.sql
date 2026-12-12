/* BD2 - GestaoStands | Dados sinteticos para desenvolvimento e testes
   Executar depois de 01, 02, 04 e 05. Nao executar 06 antes deste script.
   Executar uma vez, numa base vazia de dados comerciais, com triggers ativos.
   Nomes, NIF, VIN, contactos, precos e especificacoes das versoes sao ficticios
   ou ilustrativos; nao constituem dados de clientes nem um catalogo oficial.
*/
USE GestaoStands;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Protecao contra repeticao e contra uma transacao anterior ainda aberta.
IF @@TRANCOUNT <> 0
    THROW 51900, 'Termine a transacao anterior antes de carregar os dados.', 1;

IF EXISTS (SELECT 1 FROM dbo.Stand)
 OR EXISTS (SELECT 1 FROM dbo.Cliente)
 OR EXISTS (SELECT 1 FROM dbo.Colaborador)
 OR EXISTS (SELECT 1 FROM dbo.Marca)
 OR EXISTS (SELECT 1 FROM dbo.Modelo)
 OR EXISTS (SELECT 1 FROM dbo.Versao)
 OR EXISTS (SELECT 1 FROM dbo.Veiculo)
 OR EXISTS (SELECT 1 FROM dbo.VeiculoUsado)
 OR EXISTS (SELECT 1 FROM dbo.Retoma)
 OR EXISTS (SELECT 1 FROM dbo.AvaliacaoRetoma)
 OR EXISTS (SELECT 1 FROM dbo.Reserva)
 OR EXISTS (SELECT 1 FROM dbo.TestDrive)
 OR EXISTS (SELECT 1 FROM dbo.PropostaComercial)
 OR EXISTS (SELECT 1 FROM dbo.Venda)
 OR EXISTS (SELECT 1 FROM dbo.Pagamento)
 OR EXISTS (SELECT 1 FROM dbo.Financiamento)
 OR EXISTS (SELECT 1 FROM dbo.Transferencia)
 OR EXISTS (SELECT 1 FROM dbo.PontoCarregamento)
 OR EXISTS (SELECT 1 FROM dbo.HistoricoVeiculo)
 OR EXISTS (SELECT 1 FROM dbo.AuditoriaVenda)
    THROW 51901, 'Ja existem dados comerciais ou historicos. Nao execute novamente o carregamento.', 1;

IF (SELECT COUNT(*) FROM sys.triggers
    WHERE is_disabled = 0 AND parent_class = 1 AND name IN
    ('trg_Veiculo_Historico','trg_Veiculo_ValidarTransicao',
     'trg_Reserva_Regras','trg_TestDrive_Regras',
     'trg_Transferencia_Regras','trg_Venda_Regras',
     'trg_Venda_Auditoria','trg_Retoma_Regras',
     'trg_PropostaComercial_ValidarTransicao')) <> 9
    THROW 51902, 'Os nove triggers do projeto devem estar criados e ativos.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @Hoje DATE = CAST(GETDATE() AS DATE), @Agora DATETIME = GETDATE();
    DECLARE @i INT, @j INT, @n INT, @s INT, @v INT;
    DECLARE @idStand INT, @idMarca INT, @idModelo INT, @idVersao INT, @idVeiculo INT;
    DECLARE @idCliente INT, @idColaborador INT, @idRetoma INT, @idReserva INT;
    DECLARE @idProposta INT, @idVenda INT, @idTransferencia INT, @idDestino INT;
    DECLARE @Nome VARCHAR(100), @VIN VARCHAR(17), @NIF VARCHAR(9), @Cor VARCHAR(50);
    DECLARE @Tipo VARCHAR(20), @Condicao VARCHAR(10), @Ano INT, @Idade INT, @Preco DECIMAL(12,2);
    DECLARE @Desconto DECIMAL(12,2), @ValorRetoma DECIMAL(12,2), @Final DECIMAL(12,2);
    DECLARE @ValorFinanciado DECIMAL(12,2), @ValorPagamento DECIMAL(12,2);
    DECLARE @Avaliacao DECIMAL(12,2), @Km INT, @Bateria DECIMAL(5,2), @Aceite BIT;
    DECLARE @DataStock DATE, @Matricula DATE, @DataVenda DATETIME, @Inicio DATETIME, @Fim DATETIME;
    DECLARE @DataProposta DATE, @Validade DATE, @Estado VARCHAR(30);
    DECLARE @Potencia INT, @Autonomia INT, @Capacidade DECIMAL(6,2), @Consumo DECIMAL(6,2);
    DECLARE @Cilindrada INT, @Combustao INT, @Tempo INT, @Carregamento VARCHAR(50), @Conector VARCHAR(50);

    -- Mapas temporarios: nao dependem de IDENTITY iniciar em 1.
    CREATE TABLE #SeedStand (n INT PRIMARY KEY, id INT NOT NULL);
    CREATE TABLE #SeedCliente (n INT PRIMARY KEY, id INT NOT NULL);
    CREATE TABLE #SeedColaborador (n INT PRIMARY KEY, id INT NOT NULL, stand INT NOT NULL);
    CREATE TABLE #SeedVersao (n INT PRIMARY KEY, id INT NOT NULL, preco DECIMAL(12,2) NOT NULL);
    CREATE TABLE #SeedVeiculo (n INT PRIMARY KEY, id INT NOT NULL);
    CREATE TABLE #SeedRetoma (n INT PRIMARY KEY, id INT NOT NULL, valor DECIMAL(12,2) NOT NULL);

    /* 1. TRANSICOES DE ESTADO */
    INSERT INTO dbo.TransicaoEstado (Entidade, EstadoOrigem, EstadoDestino)
    SELECT x.Entidade, x.EstadoOrigem, x.EstadoDestino
    FROM (VALUES
        ('Veiculo','Disponivel','Reservado'),
        ('Veiculo','Reservado','Disponivel'),
        ('Veiculo','Disponivel','EmTransferencia'),
        ('Veiculo','EmTransferencia','Disponivel'),
        ('Veiculo','Disponivel','Vendido'),
        ('Veiculo','Reservado','Vendido'),
        ('Veiculo','Disponivel','Indisponivel'),
        ('Veiculo','Indisponivel','Disponivel'),
        ('Reserva','Pendente','Confirmada'),
        ('Reserva','Pendente','Cancelada'),
        ('Reserva','Pendente','Expirada'),
        ('Reserva','Pendente','Concluida'),
        ('Reserva','Confirmada','Cancelada'),
        ('Reserva','Confirmada','Expirada'),
        ('Reserva','Confirmada','Concluida'),
        ('TestDrive','Pendente','Confirmado'),
        ('TestDrive','Pendente','Cancelado'),
        ('TestDrive','Confirmado','Cancelado'),
        ('TestDrive','Confirmado','Realizado'),
        ('Transferencia','EmTransito','Concluida'),
        ('Transferencia','EmTransito','Cancelada'),
        ('Retoma','EmAvaliacao','Aceite'),
        ('Retoma','EmAvaliacao','Recusada'),
        ('Retoma','Aceite','Integrada'),
        ('PropostaComercial','Pendente','Aceite'),
        ('PropostaComercial','Pendente','Recusada'),
        ('PropostaComercial','Pendente','Expirada'),
        ('PropostaComercial','Aceite','Convertida')
    ) x(Entidade, EstadoOrigem, EstadoDestino)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.TransicaoEstado t
                      WHERE t.Entidade = x.Entidade AND t.EstadoOrigem = x.EstadoOrigem
                        AND t.EstadoDestino = x.EstadoDestino);

    /* 2. STANDS: 6 */
    INSERT INTO dbo.Stand (Nome, Regiao, Morada, Telefone, Email)
    VALUES ('Stand Lisboa','Lisboa','Zona comercial de Lisboa',NULL,'lisboa@example.invalid'),
           ('Stand Porto','Norte','Zona comercial do Porto',NULL,'porto@example.invalid'),
           ('Stand Coimbra','Centro','Zona comercial de Coimbra',NULL,'coimbra@example.invalid'),
           ('Stand Beja','Alentejo','Zona comercial de Beja',NULL,'beja@example.invalid'),
           ('Stand Faro','Algarve','Zona comercial de Faro',NULL,'faro@example.invalid'),
           ('Stand Evora','Alentejo','Zona comercial de Evora',NULL,'evora@example.invalid');

    SET @i = 1;
    WHILE @i <= 6
    BEGIN
        SET @Nome = CASE @i WHEN 1 THEN 'Stand Lisboa' WHEN 2 THEN 'Stand Porto'
                           WHEN 3 THEN 'Stand Coimbra' WHEN 4 THEN 'Stand Beja'
                           WHEN 5 THEN 'Stand Faro' ELSE 'Stand Evora' END;
        SELECT @idStand = idStand FROM dbo.Stand WHERE Nome = @Nome;
        INSERT INTO #SeedStand VALUES (@i,@idStand);
        SET @i = @i + 1;
    END;

    /* 3. CLIENTES: 250 (NIF sintetico de 9 caracteres, nao fiscalmente validado) */
    SET @i = 1;
    WHILE @i <= 250
    BEGIN
        SET @NIF = RIGHT('000000000' + CAST(@i AS VARCHAR(9)),9);
        SET @Nome = CASE @i % 5 WHEN 0 THEN 'Ana' WHEN 1 THEN 'Joao'
                       WHEN 2 THEN 'Rita' WHEN 3 THEN 'Pedro' ELSE 'Ines' END
                    + ' Cliente Teste ' + CAST(@i AS VARCHAR(10));
        INSERT INTO dbo.Cliente (Nome,NIF,Telefone,Email,Morada)
        VALUES (@Nome,@NIF,NULL,'cliente'+CAST(@i AS VARCHAR(10))+'@example.invalid',NULL);
        SELECT @idCliente = idCliente FROM dbo.Cliente WHERE NIF = @NIF;
        INSERT INTO #SeedCliente VALUES (@i,@idCliente);
        SET @i = @i + 1;
    END;

    /* 4. COLABORADORES: 5 por stand, incluindo 3 vendedores */
    SET @i = 1;
    WHILE @i <= 30
    BEGIN
        SET @s = (@i-1)/5 + 1;
        SELECT @idStand = id FROM #SeedStand WHERE n = @s;
        SET @Nome = 'Colaborador Teste '+CAST(@i AS VARCHAR(10));
        SET @Estado = CASE (@i-1)%5 WHEN 3 THEN 'Gestor' WHEN 4 THEN 'Tecnico' ELSE 'Vendedor' END;
        INSERT INTO dbo.Colaborador (Nome,Funcao,Telefone,Email,idStand)
        VALUES (@Nome,@Estado,NULL,'colaborador'+CAST(@i AS VARCHAR(10))+'@example.invalid',@idStand);
        SELECT @idColaborador = idColaborador FROM dbo.Colaborador WHERE Nome = @Nome;
        INSERT INTO #SeedColaborador VALUES (@i,@idColaborador,@idStand);
        SET @i = @i + 1;
    END;

    /* 5. MARCAS, MODELOS E VERSOES: 12, 36 e 72 */
    INSERT INTO dbo.Marca (Nome) VALUES ('Tesla'),('BMW'),('Renault'),('Hyundai'),('Kia'),('BYD'),
        ('Volkswagen'),('Peugeot'),('Mercedes-Benz'),('Volvo'),('Audi'),('Toyota');

    CREATE TABLE #SeedCatalogo (
        n INT PRIMARY KEY, Marca VARCHAR(50), Modelo VARCHAR(50), Tipo VARCHAR(20),
        Potencia INT, Autonomia INT, Bateria DECIMAL(6,2), Consumo DECIMAL(6,2), Preco DECIMAL(12,2)
    );
    -- Dados tecnicos aproximados, exclusivamente para testes; Base/Plus nao sao versoes oficiais.
    INSERT INTO #SeedCatalogo VALUES
      (1,'Tesla','Model 3','Eletrico',180,490,60,15,39000),
      (2,'Tesla','Model Y','Eletrico',200,455,65,17,43000),
      (3,'Tesla','Model S','Eletrico',350,600,95,19,85000),
      (4,'BMW','i4','Eletrico',210,490,70,17,55000),
      (5,'BMW','iX1','Eletrico',150,430,64,18,47000),
      (6,'BMW','330e','HibridoPlugIn',80,70,15,19,50000),
      (7,'Renault','Megane E-Tech','Eletrico',130,420,60,16,33000),
      (8,'Renault','Scenic E-Tech','Eletrico',160,480,72,17,39000),
      (9,'Renault','Austral E-Tech','Hibrido',50,NULL,2,NULL,35000),
      (10,'Hyundai','IONIQ 5','Eletrico',170,470,72,18,43000),
      (11,'Hyundai','IONIQ 6','Eletrico',170,540,72,15,46000),
      (12,'Hyundai','Tucson PHEV','HibridoPlugIn',66,60,14,20,39000),
      (13,'Kia','EV3','Eletrico',150,430,58,16,35000),
      (14,'Kia','EV6','Eletrico',170,490,74,18,45000),
      (15,'Kia','Niro HEV','Hibrido',32,NULL,2,NULL,30000),
      (16,'BYD','Atto 3','Eletrico',150,420,60,17,35000),
      (17,'BYD','Dolphin','Eletrico',100,340,45,15,27000),
      (18,'BYD','Seal U DM-i','HibridoPlugIn',145,80,18,20,38000),
      (19,'Volkswagen','ID.3','Eletrico',150,420,58,16,33000),
      (20,'Volkswagen','ID.4','Eletrico',150,450,70,18,40000),
      (21,'Volkswagen','Golf eHybrid','HibridoPlugIn',85,100,20,18,36000),
      (22,'Peugeot','e-208','Eletrico',100,360,48,15,27000),
      (23,'Peugeot','e-2008','Eletrico',115,390,51,17,32000),
      (24,'Peugeot','308 Hybrid','HibridoPlugIn',81,60,12,19,35000),
      (25,'Mercedes-Benz','EQA','Eletrico',140,430,66,18,48000),
      (26,'Mercedes-Benz','EQB','Eletrico',150,420,70,20,54000),
      (27,'Mercedes-Benz','C 300 e','HibridoPlugIn',95,100,23,21,57000),
      (28,'Volvo','EX30','Eletrico',200,340,51,17,36000),
      (29,'Volvo','EX40','Eletrico',175,450,70,19,48000),
      (30,'Volvo','XC60 Recharge','HibridoPlugIn',105,75,18,23,62000),
      (31,'Audi','Q4 e-tron','Eletrico',150,460,72,18,49000),
      (32,'Audi','A6 e-tron','Eletrico',210,600,90,17,67000),
      (33,'Audi','A3 TFSI e','HibridoPlugIn',85,100,20,19,39000),
      (34,'Toyota','bZ4X','Eletrico',150,430,70,18,40000),
      (35,'Toyota','Prius Plug-in','HibridoPlugIn',120,70,14,18,37000),
      (36,'Toyota','Corolla Hybrid','Hibrido',53,NULL,2,NULL,29000);

    DECLARE @Marca VARCHAR(50), @Modelo VARCHAR(50), @PrecoCatalogo DECIMAL(12,2);
    DECLARE @PotenciaBase INT, @AutonomiaBase INT, @CapacidadeBase DECIMAL(6,2);
    SET @i = 1;
    WHILE @i <= 36
    BEGIN
        SELECT @Marca = Marca,@Modelo = Modelo,@Tipo = Tipo,@PotenciaBase = Potencia,
               @AutonomiaBase = Autonomia,@CapacidadeBase = Bateria,@Consumo = Consumo,@PrecoCatalogo = Preco
        FROM #SeedCatalogo WHERE n = @i;
        SELECT @idMarca = idMarca FROM dbo.Marca WHERE Nome = @Marca;
        INSERT INTO dbo.Modelo (Nome,idMarca) VALUES (@Modelo,@idMarca);
        SELECT @idModelo = idModelo FROM dbo.Modelo WHERE Nome = @Modelo AND idMarca = @idMarca;
        SET @j = 1;
        WHILE @j <= 2
        BEGIN
            SET @Nome = CASE @j WHEN 1 THEN 'Base' ELSE 'Plus' END;
            SET @Potencia = @PotenciaBase + (@j-1)*15;
            SET @Autonomia = @AutonomiaBase + (@j-1)*CASE WHEN @Tipo = 'Eletrico' THEN 35 ELSE 10 END;
            SET @Capacidade = @CapacidadeBase + (@j-1)*CASE WHEN @Tipo = 'Eletrico' THEN 5 WHEN @Tipo = 'HibridoPlugIn' THEN 2 ELSE 0 END;
            SET @Carregamento = CASE @Tipo WHEN 'Eletrico' THEN 'AC/DC' WHEN 'HibridoPlugIn' THEN 'AC' ELSE NULL END;
            SET @Conector = CASE @Tipo WHEN 'Eletrico' THEN 'Tipo 2 / CCS2' WHEN 'HibridoPlugIn' THEN 'Tipo 2' ELSE NULL END;
            SET @Tempo = CASE @Tipo WHEN 'Eletrico' THEN 35 + (@j-1)*5 WHEN 'HibridoPlugIn' THEN 150 ELSE NULL END;
            SET @Cilindrada = CASE WHEN @Tipo = 'Eletrico' THEN NULL ELSE 1800 END;
            SET @Combustao = CASE WHEN @Tipo = 'Eletrico' THEN NULL ELSE 100+(@j-1)*15 END;
            INSERT INTO dbo.Versao (Nome,TipoVeiculo,PotenciaEletricaKW,AutonomiaKm,CapacidadeBateriaKWh,
                ConsumoKWh100Km,TipoCarregamento,TempoCarregamentoMin,TipoConector,CilindradaCC,PotenciaCombustaoKW,idModelo)
            VALUES (@Nome,@Tipo,@Potencia,@Autonomia,@Capacidade,@Consumo,@Carregamento,@Tempo,@Conector,@Cilindrada,@Combustao,@idModelo);
            SELECT @idVersao = idVersao FROM dbo.Versao WHERE Nome = @Nome AND idModelo = @idModelo;
            INSERT INTO #SeedVersao VALUES ((@i-1)*2+@j,@idVersao,@PrecoCatalogo+(@j-1)*3000);
            SET @j = @j + 1;
        END;
        SET @i = @i + 1;
    END;

    /* 6. STOCK INICIAL: 300 veiculos, 150 novos e 150 usados */
    SET @i = 1;
    WHILE @i <= 300
    BEGIN
        SET @s = (@i-1)%6+1;
        SET @v = ((@i-1)+((@i-1)/72)*7)%72+1;
        SELECT @idStand = id FROM #SeedStand WHERE n = @s;
        SELECT @idVersao = id,@Preco = preco FROM #SeedVersao WHERE n = @v;
        SET @VIN = 'BD2'+RIGHT('00000000000000'+CAST(@i AS VARCHAR(14)),14);
        SET @Cor = CASE @i%5 WHEN 0 THEN 'Branco' WHEN 1 THEN 'Preto' WHEN 2 THEN 'Cinzento' WHEN 3 THEN 'Azul' ELSE 'Vermelho' END;
        SET @Condicao = CASE WHEN ((@i-1)/6)%2 = 0 THEN 'Novo' ELSE 'Usado' END;
        SET @DataStock = DATEADD(DAY,-240-(@i%100),@Hoje);
        SET @Idade = CASE WHEN (@v-1)/2+1 IN (1,2,3,6,10,12,15,19,20,21,22,23,25,26,27,30,31,36)
                          THEN 1+@i%3 ELSE 1 END;
        SET @Ano = CASE WHEN @Condicao = 'Novo' THEN YEAR(@DataStock) ELSE YEAR(@DataStock)-@Idade END;
        IF @Condicao = 'Usado' SET @Preco = @Preco*0.68;
        INSERT INTO dbo.Veiculo (VIN,Ano,Cor,Preco,Condicao,EstadoComercial,DataEntradaStock,idVersao,idStand)
        VALUES (@VIN,@Ano,@Cor,@Preco,@Condicao,'Disponivel',@DataStock,@idVersao,@idStand);
        SELECT @idVeiculo = idVeiculo FROM dbo.Veiculo WHERE VIN = @VIN;
        INSERT INTO #SeedVeiculo VALUES (@i,@idVeiculo);
        IF @Condicao = 'Usado'
        BEGIN
            SET @Matricula = DATEADD(YEAR,-@Idade,@DataStock);
            INSERT INTO dbo.VeiculoUsado (idVeiculo,DataPrimeiraMatricula,Quilometragem,NumeroProprietarios,
                EstadoGeral,ValorAquisicao,ValorAvaliacao,EstadoBateria,Origem)
            VALUES (@idVeiculo,@Matricula,20000+@i%100*800,1+@i%3,
                CASE WHEN @i%4 = 0 THEN 'Bom' ELSE 'Muito bom' END,@Preco*0.78,@Preco*0.85,85+@i%12,'AquisicaoDireta');
        END;
        SET @i = @i + 1;
    END;

    /* 7. PONTOS DE CARREGAMENTO: 18 */
    SET @i = 1;
    WHILE @i <= 6
    BEGIN
        SELECT @idStand = id FROM #SeedStand WHERE n = @i;
        INSERT INTO dbo.PontoCarregamento (Codigo,TipoCarregamento,PotenciaKW,TipoConector,Localizacao,EstadoFuncionamento,idStand)
        VALUES ('AC01','AC',11,'Tipo 2','Oficina','Operacional',@idStand),
               ('AC02','AC',22,'Tipo 2','Zona de entrega',CASE WHEN @i=3 THEN 'Manutencao' ELSE 'Operacional' END,@idStand),
               ('DC01','DC',60,'CCS2','Parque interno',CASE WHEN @i=5 THEN 'Avariado' ELSE 'Operacional' END,@idStand);
        SET @i = @i + 1;
    END;

    /* 8. RETOMAS: 30 avaliacoes, 20 aceites e 10 recusadas.
       As primeiras 15 pertencem aos clientes das vendas atuais (21 a 35).
       Sao integradas no stock depois das respetivas vendas. */
    SET @i = 1;
    WHILE @i <= 30
    BEGIN
        SELECT @idCliente = id FROM #SeedCliente WHERE n = 20+@i;
        -- Avaliador do stand do veiculo que sera vendido (121 a 150).
        SELECT @idStand = v.idStand FROM dbo.Veiculo v JOIN #SeedVeiculo d ON d.id=v.idVeiculo WHERE d.n=120+@i;
        SELECT @idColaborador = MIN(id) FROM #SeedColaborador WHERE stand=@idStand;
        SET @v=(@i*7)%72+1;
        SELECT @idVersao = id FROM #SeedVersao WHERE n=@v;
        SET @VIN = 'RT2'+RIGHT('00000000000000'+CAST(@i AS VARCHAR(14)),14);
        SET @Idade = CASE WHEN (@v-1)/2+1 IN (1,2,3,6,10,12,15,19,20,21,22,23,25,26,27,30,31,36)
                          THEN 1+@i%3 ELSE 1 END;
        SET @Ano = YEAR(@Hoje)-@Idade;
        SET @Matricula = DATEADD(YEAR,-@Idade,@Hoje);
        SET @Km = 30000+@i*1100;
        SET @Bateria = 84+@i%12;
        SET @Avaliacao = 7000+@i*200;
        SET @Aceite = CASE WHEN @i<=20 THEN 1 ELSE 0 END;
        EXEC dbo.sp_RegistarRetoma @idCliente=@idCliente,@idColaborador=@idColaborador,
             @VIN=@VIN,@Ano=@Ano,@idVersao=@idVersao,@DataPrimeiraMatricula=@Matricula,
             @Quilometragem=@Km,@EstadoGeral='Bom',@ValorAvaliacao=@Avaliacao,@Aceite=@Aceite,
             @Cor='Cinzento',@NumeroProprietarios=1,@EstadoBateria=@Bateria,
             @Observacoes='Avaliacao de demonstracao',@idRetoma=@idRetoma OUTPUT;
        INSERT INTO #SeedRetoma VALUES (@i,@idRetoma,@Avaliacao);
        SET @i = @i + 1;
    END;

    /* 9. 40 VENDAS COM RESERVA, TEST-DRIVE E PROPOSTA.
       20 historicas: importacao controlada com triggers ativos e data passada.
       20 atuais: procedimentos de reserva e venda, 15 com retoma.
       A auditoria regista a data real do carregamento, nao uma data retroativa. */
    SET @i = 1;
    WHILE @i <= 40
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=100+@i;
        SELECT @idStand=idStand,@Preco=Preco FROM dbo.Veiculo WHERE idVeiculo=@idVeiculo;
        SELECT @idCliente=id FROM #SeedCliente WHERE n=@i;
        -- Alterna entre os tres vendedores de cada stand.
        SELECT @s=n FROM #SeedStand WHERE id=@idStand;
        SELECT @idColaborador=id FROM #SeedColaborador WHERE n=(@s-1)*5+1+((@i-1)/6)%3;
        SET @DataVenda = CASE WHEN @i<=20 THEN DATEADD(DAY,-30*(1+(@i-1)%6),@Agora) ELSE @Agora END;
        SET @Inicio = CASE WHEN @i<=20 THEN DATEADD(DAY,-5-@i,@DataVenda)
                           ELSE DATEADD(DAY,-(@i-19),@DataVenda) END;
        SET @Fim = DATEADD(MINUTE,45,@Inicio);
        INSERT INTO dbo.TestDrive (DataInicio,DataFim,EstadoTestDrive,Observacoes,idCliente,idVeiculo,idColaborador,idStand)
        VALUES (@Inicio,@Fim,'Pendente','Test-drive de demonstracao',@idCliente,@idVeiculo,@idColaborador,@idStand);
        UPDATE dbo.TestDrive SET EstadoTestDrive='Confirmado' WHERE idVeiculo=@idVeiculo AND idCliente=@idCliente;
        UPDATE dbo.TestDrive SET EstadoTestDrive='Realizado' WHERE idVeiculo=@idVeiculo AND idCliente=@idCliente;

        SET @Inicio=DATEADD(DAY,-1,@DataVenda);
        SET @Fim=DATEADD(DAY,2,@DataVenda);
        IF @i<=20
        BEGIN
            INSERT INTO dbo.Reserva (DataInicio,DataFim,EstadoReserva,idCliente,idVeiculo,idColaborador,idStand)
            VALUES (@Inicio,@Fim,'Confirmada',@idCliente,@idVeiculo,@idColaborador,@idStand);
            SELECT @idReserva=idReserva FROM dbo.Reserva WHERE idVeiculo=@idVeiculo AND idCliente=@idCliente;
            UPDATE dbo.Veiculo SET EstadoComercial='Reservado' WHERE idVeiculo=@idVeiculo;
        END
        ELSE
        BEGIN
            EXEC dbo.sp_CriarReserva @idCliente=@idCliente,@idVeiculo=@idVeiculo,@idColaborador=@idColaborador,
                 @DataInicio=@Inicio,@DataFim=@Fim,@idReserva=@idReserva OUTPUT;
            EXEC dbo.sp_AlterarEstadoReserva @idReserva=@idReserva,@NovoEstado='Confirmada';
        END;

        SET @Desconto=500+(@i%4)*250;
        SET @idRetoma=NULL;
        SET @ValorRetoma=0;
        IF @i BETWEEN 21 AND 35
            SELECT @idRetoma=id,@ValorRetoma=valor FROM #SeedRetoma WHERE n=@i-20;
        SET @Final=@Preco-@Desconto-@ValorRetoma;
        SET @DataProposta=CASE WHEN @i<=20 THEN DATEADD(DAY,-4,@DataVenda) ELSE @Hoje END;
        SET @Validade=DATEADD(DAY,7,@DataVenda);
        INSERT INTO dbo.PropostaComercial (DataProposta,DataValidade,PrecoBase,Desconto,ValorRetoma,PrecoFinal,
            CondicoesPagamento,EstadoProposta,idCliente,idVeiculo,idColaborador,idStand,idRetoma)
        VALUES (@DataProposta,@Validade,@Preco,@Desconto,@ValorRetoma,@Final,
            CASE WHEN @i<=10 OR @i BETWEEN 21 AND 25 THEN 'Entrada e financiamento' ELSE 'Pagamento integral' END,
            'Pendente',@idCliente,@idVeiculo,@idColaborador,@idStand,@idRetoma);

        SELECT @idProposta=idProposta
        FROM dbo.PropostaComercial
        WHERE idVeiculo=@idVeiculo AND idCliente=@idCliente;

        UPDATE dbo.PropostaComercial
        SET EstadoProposta = 'Aceite'
        WHERE idProposta = @idProposta;

        SET @ValorFinanciado=CASE WHEN @i<=10 OR @i BETWEEN 21 AND 25 THEN @Final*0.60 ELSE 0 END;
        SET @ValorPagamento=@Final-@ValorFinanciado;
        IF @i<=20
        BEGIN
            INSERT INTO dbo.Venda (DataVenda,PrecoBase,Desconto,ValorRetoma,PrecoFinal,idCliente,idVeiculo,
                idColaborador,idStand,idProposta,idRetoma,idReserva)
            VALUES (@DataVenda,@Preco,@Desconto,@ValorRetoma,@Final,@idCliente,@idVeiculo,
                @idColaborador,@idStand,@idProposta,@idRetoma,@idReserva);
            SELECT @idVenda=idVenda FROM dbo.Venda WHERE idVeiculo=@idVeiculo;
            UPDATE dbo.Veiculo SET EstadoComercial='Vendido' WHERE idVeiculo=@idVeiculo;
            UPDATE dbo.Reserva SET EstadoReserva='Concluida' WHERE idReserva=@idReserva;
            UPDATE dbo.PropostaComercial SET EstadoProposta='Convertida' WHERE idProposta=@idProposta;
            INSERT INTO dbo.Pagamento (DataPagamento,Valor,MetodoPagamento,EstadoPagamento,Referencia,idVenda)
            VALUES (@DataVenda,@ValorPagamento,'Transferencia','Confirmado',NULL,@idVenda);
            IF @ValorFinanciado>0
                INSERT INTO dbo.Financiamento (EntidadeFinanceira,ValorFinanciado,NumeroPrestacoes,TaxaJuro,
                    DataFinanciamento,EstadoFinanciamento,idVenda)
                VALUES ('Financeira Teste',@ValorFinanciado,48,5.50,CAST(@DataVenda AS DATE),'Aprovado',@idVenda);
        END
        ELSE
        BEGIN
            EXEC dbo.sp_RealizarVenda @idVeiculo=@idVeiculo,@idCliente=@idCliente,@idColaborador=@idColaborador,
                 @idProposta=@idProposta,@idRetoma=@idRetoma,@idReserva=@idReserva,
                 @MetodoPagamento='Transferencia',@ValorPagamento=@ValorPagamento,@ValorFinanciado=@ValorFinanciado,
                 @EntidadeFinanceira='Financeira Teste',@NumeroPrestacoes=48,@TaxaJuro=5.50,@idVenda=@idVenda OUTPUT;
        END;
        IF @idRetoma IS NOT NULL
        BEGIN
            SET @Avaliacao=@ValorRetoma+2500;
            EXEC dbo.sp_IncorporarRetomaEmStock @idRetoma=@idRetoma,@idStand=@idStand,
                 @PrecoVenda=@Avaliacao,@idVeiculo=@n OUTPUT;
        END;
        SET @i=@i+1;
    END;

    /* 10. OUTRAS RESERVAS: 40, 30 ativas e 10 canceladas */
    SET @i=1;
    WHILE @i<=40
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=140+@i;
        SELECT @idStand=idStand FROM dbo.Veiculo WHERE idVeiculo=@idVeiculo;
        SELECT @idCliente=id FROM #SeedCliente WHERE n=60+@i;
        SELECT @idColaborador=MIN(id) FROM #SeedColaborador WHERE stand=@idStand;
        SET @Inicio=DATEADD(DAY,2+@i%10,@Agora);
        SET @Fim=DATEADD(DAY,2,@Inicio);
        EXEC dbo.sp_CriarReserva @idCliente=@idCliente,@idVeiculo=@idVeiculo,@idColaborador=@idColaborador,
             @DataInicio=@Inicio,@DataFim=@Fim,@idReserva=@idReserva OUTPUT;
        IF @i<=15 EXEC dbo.sp_AlterarEstadoReserva @idReserva=@idReserva,@NovoEstado='Confirmada';
        IF @i>30 EXEC dbo.sp_AlterarEstadoReserva @idReserva=@idReserva,@NovoEstado='Cancelada';
        SET @i=@i+1;
    END;

    /* 11. OUTROS TEST-DRIVES: 20; 10 confirmados, 10 pendentes */
    SET @i=1;
    WHILE @i<=20
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=180+@i;
        SELECT @idStand=idStand FROM dbo.Veiculo WHERE idVeiculo=@idVeiculo;
        SELECT @idCliente=id FROM #SeedCliente WHERE n=110+@i;
        SELECT @idColaborador=MIN(id) FROM #SeedColaborador WHERE stand=@idStand;
        SET @Inicio=DATEADD(DAY,@i+2,DATEADD(HOUR,10,CAST(@Hoje AS DATETIME)));
        SET @Fim=DATEADD(MINUTE,45,@Inicio);
        INSERT INTO dbo.TestDrive (DataInicio,DataFim,EstadoTestDrive,Observacoes,idCliente,idVeiculo,idColaborador,idStand)
        VALUES (@Inicio,@Fim,'Pendente','Agendamento de demonstracao',@idCliente,@idVeiculo,@idColaborador,@idStand);
        IF @i<=10 UPDATE dbo.TestDrive SET EstadoTestDrive='Confirmado' WHERE idVeiculo=@idVeiculo;
        SET @i=@i+1;
    END;

    /* 12. OUTRAS PROPOSTAS: 10, incluindo 3 a expirar */
    SET @i=1;
    WHILE @i<=10
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=200+@i;
        SELECT @idStand=idStand,@Preco=Preco FROM dbo.Veiculo WHERE idVeiculo=@idVeiculo;
        SELECT @idCliente=id FROM #SeedCliente WHERE n=140+@i;
        SELECT @idColaborador=MIN(id) FROM #SeedColaborador WHERE stand=@idStand;
        SET @Desconto=500+@i*100;
        SET @DataProposta=CASE WHEN @i<=3 THEN DATEADD(DAY,-15,@Hoje) ELSE @Hoje END;
        SET @Validade=DATEADD(DAY,10,@DataProposta);
        INSERT INTO dbo.PropostaComercial (DataProposta,DataValidade,PrecoBase,Desconto,ValorRetoma,PrecoFinal,
            CondicoesPagamento,EstadoProposta,idCliente,idVeiculo,idColaborador,idStand,idRetoma)
        VALUES (@DataProposta,@Validade,@Preco,@Desconto,0,@Preco-@Desconto,'Pagamento integral',
            'Pendente',@idCliente,@idVeiculo,@idColaborador,@idStand,NULL);

            IF @i >= 9
            BEGIN
                UPDATE dbo.PropostaComercial
                SET EstadoProposta = 'Recusada'
                WHERE idVeiculo = @idVeiculo
                  AND idCliente = @idCliente;
            END;
        SET @i=@i+1;
    END;
    EXEC dbo.sp_ExpirarPropostas;

    /* 13. TRANSFERENCIAS: 12 concluidas, 4 canceladas e 4 em transito */
    SET @i=1;
    WHILE @i<=20
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=220+@i;
        SELECT @idStand=idStand FROM dbo.Veiculo WHERE idVeiculo=@idVeiculo;
        SELECT @idColaborador=MIN(id) FROM #SeedColaborador WHERE stand=@idStand;
        SELECT @s=n FROM #SeedStand WHERE id=@idStand;
        SELECT @idDestino=id FROM #SeedStand WHERE n=@s%6+1;
        EXEC dbo.sp_CriarTransferencia @idVeiculo=@idVeiculo,@idStandDestino=@idDestino,
             @idColaborador=@idColaborador,@Observacoes='Transferencia de demonstracao',@idTransferencia=@idTransferencia OUTPUT;
        IF @i<=12 EXEC dbo.sp_ConcluirTransferencia @idTransferencia=@idTransferencia;
        ELSE IF @i<=16 EXEC dbo.sp_CancelarTransferencia @idTransferencia=@idTransferencia;
        SET @i=@i+1;
    END;

    /* 14. ALTERACOES DE PRECO: 10 veiculos disponiveis, historico automatico */
    SET @i=241;
    WHILE @i<=250
    BEGIN
        SELECT @idVeiculo=id FROM #SeedVeiculo WHERE n=@i;
        UPDATE dbo.Veiculo SET Preco=Preco-500 WHERE idVeiculo=@idVeiculo;
        SET @i=@i+1;
    END;

    /* 15. VALIDACOES BASICAS ANTES DO COMMIT */
    IF EXISTS (SELECT 1 FROM dbo.Veiculo v LEFT JOIN dbo.VeiculoUsado u ON u.idVeiculo=v.idVeiculo
               WHERE (v.Condicao='Usado' AND u.idVeiculo IS NULL) OR (v.Condicao='Novo' AND u.idVeiculo IS NOT NULL))
        THROW 51903,'Inconsistencia dos dados de veiculos usados.',1;
    IF EXISTS (SELECT 1 FROM dbo.Venda v JOIN dbo.Veiculo a ON a.idVeiculo=v.idVeiculo
               WHERE a.EstadoComercial<>'Vendido' OR v.PrecoFinal<>v.PrecoBase-v.Desconto-v.ValorRetoma)
        THROW 51904,'Inconsistencia nos dados das vendas.',1;
    IF EXISTS (SELECT 1 FROM dbo.Venda v
               WHERE v.PrecoFinal<>ISNULL((SELECT SUM(p.Valor) FROM dbo.Pagamento p WHERE p.idVenda=v.idVenda AND p.EstadoPagamento='Confirmado'),0)
                   +ISNULL((SELECT SUM(f.ValorFinanciado) FROM dbo.Financiamento f WHERE f.idVenda=v.idVenda AND f.EstadoFinanciamento='Aprovado'),0))
        THROW 51905,'Pagamento ou financiamento nao corresponde ao preco final. Confirme os estados no 05.',1;
    IF EXISTS (SELECT 1 FROM dbo.Reserva a JOIN dbo.Reserva b ON a.idVeiculo=b.idVeiculo AND a.idReserva<b.idReserva
               WHERE a.EstadoReserva IN ('Pendente','Confirmada') AND b.EstadoReserva IN ('Pendente','Confirmada')
                 AND a.DataInicio<b.DataFim AND a.DataFim>b.DataInicio)
        THROW 51906,'Foram encontradas reservas ativas sobrepostas.',1;

    DROP TABLE #SeedCatalogo;
    DROP TABLE #SeedRetoma;
    DROP TABLE #SeedVeiculo;
    DROP TABLE #SeedVersao;
    DROP TABLE #SeedColaborador;
    DROP TABLE #SeedCliente;
    DROP TABLE #SeedStand;

    COMMIT TRANSACTION;
    PRINT 'Carregamento de dados concluido.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

/* 16. CONTAGEM DE REGISTOS E TOTAL */
SELECT Tabela, Total FROM (
    SELECT 'Stand' AS Tabela,COUNT(*) AS Total FROM dbo.Stand
    UNION ALL SELECT 'Cliente',COUNT(*) FROM dbo.Cliente
    UNION ALL SELECT 'Colaborador',COUNT(*) FROM dbo.Colaborador
    UNION ALL SELECT 'Marca',COUNT(*) FROM dbo.Marca
    UNION ALL SELECT 'Modelo',COUNT(*) FROM dbo.Modelo
    UNION ALL SELECT 'Versao',COUNT(*) FROM dbo.Versao
    UNION ALL SELECT 'Veiculo',COUNT(*) FROM dbo.Veiculo
    UNION ALL SELECT 'VeiculoUsado',COUNT(*) FROM dbo.VeiculoUsado
    UNION ALL SELECT 'Retoma',COUNT(*) FROM dbo.Retoma
    UNION ALL SELECT 'AvaliacaoRetoma',COUNT(*) FROM dbo.AvaliacaoRetoma
    UNION ALL SELECT 'Reserva',COUNT(*) FROM dbo.Reserva
    UNION ALL SELECT 'TestDrive',COUNT(*) FROM dbo.TestDrive
    UNION ALL SELECT 'PropostaComercial',COUNT(*) FROM dbo.PropostaComercial
    UNION ALL SELECT 'Venda',COUNT(*) FROM dbo.Venda
    UNION ALL SELECT 'Pagamento',COUNT(*) FROM dbo.Pagamento
    UNION ALL SELECT 'Financiamento',COUNT(*) FROM dbo.Financiamento
    UNION ALL SELECT 'Transferencia',COUNT(*) FROM dbo.Transferencia
    UNION ALL SELECT 'PontoCarregamento',COUNT(*) FROM dbo.PontoCarregamento
    UNION ALL SELECT 'HistoricoVeiculo',COUNT(*) FROM dbo.HistoricoVeiculo
    UNION ALL SELECT 'AuditoriaVenda',COUNT(*) FROM dbo.AuditoriaVenda
    UNION ALL SELECT 'TransicaoEstado',COUNT(*) FROM dbo.TransicaoEstado
    UNION ALL SELECT 'TOTAL', (SELECT COUNT(*) FROM dbo.Stand)+(SELECT COUNT(*) FROM dbo.Cliente)
       +(SELECT COUNT(*) FROM dbo.Colaborador)+(SELECT COUNT(*) FROM dbo.Marca)+(SELECT COUNT(*) FROM dbo.Modelo)
       +(SELECT COUNT(*) FROM dbo.Versao)+(SELECT COUNT(*) FROM dbo.Veiculo)+(SELECT COUNT(*) FROM dbo.VeiculoUsado)
       +(SELECT COUNT(*) FROM dbo.Retoma)+(SELECT COUNT(*) FROM dbo.AvaliacaoRetoma)+(SELECT COUNT(*) FROM dbo.Reserva)
       +(SELECT COUNT(*) FROM dbo.TestDrive)+(SELECT COUNT(*) FROM dbo.PropostaComercial)+(SELECT COUNT(*) FROM dbo.Venda)
       +(SELECT COUNT(*) FROM dbo.Pagamento)+(SELECT COUNT(*) FROM dbo.Financiamento)+(SELECT COUNT(*) FROM dbo.Transferencia)
       +(SELECT COUNT(*) FROM dbo.PontoCarregamento)+(SELECT COUNT(*) FROM dbo.HistoricoVeiculo)
       +(SELECT COUNT(*) FROM dbo.AuditoriaVenda)+(SELECT COUNT(*) FROM dbo.TransicaoEstado)
) t;

/* 17. IDENTIFICADORES PARA O 06 (veiculo dedicado, dois clientes, vendedor do stand) */
SELECT idVeiculo,VIN,idStand,EstadoComercial,Preco FROM dbo.Veiculo WHERE VIN='BD200000000000001';
SELECT idCliente,Nome FROM dbo.Cliente WHERE NIF IN ('000000001','000000002') ORDER BY NIF;
SELECT TOP (1) c.idColaborador,c.Nome,c.idStand FROM dbo.Colaborador c
JOIN dbo.Veiculo v ON v.idStand=c.idStand WHERE v.VIN='BD200000000000001' AND c.Funcao='Vendedor' ORDER BY c.idColaborador;
GO

