USE master;
GO
-- Substituir os marcadores das passwords
-- antes de executar o script.

-- Criacao dos logins

CREATE LOGIN [ana.silva]
WITH PASSWORD = '<PASSWORD_ANA>';

CREATE LOGIN [pedro.santos]
WITH PASSWORD = '<PASSWORD_PEDRO>';

CREATE LOGIN [ricardo.costa]
WITH PASSWORD = '<PASSWORD_RICARDO>';

CREATE LOGIN [marta.lopes]
WITH PASSWORD = '<PASSWORD_MARTA>';

CREATE LOGIN [joao.ferreira]
WITH PASSWORD = '<PASSWORD_JOAO>';

CREATE LOGIN [miguel.sousa]
WITH PASSWORD = '<PASSWORD_MIGUEL>';

CREATE LOGIN [andre.martins]
WITH PASSWORD = '<PASSWORD_ANDRE>';

CREATE LOGIN [sofia.gomes]
WITH PASSWORD = '<PASSWORD_SOFIA>';
GO

USE GestaoStands;
GO

-- Criacao dos utilizadores

CREATE USER [ana.silva]
FOR LOGIN [ana.silva];

CREATE USER [pedro.santos]
FOR LOGIN [pedro.santos];

CREATE USER [ricardo.costa]
FOR LOGIN [ricardo.costa];

CREATE USER [marta.lopes]
FOR LOGIN [marta.lopes];

CREATE USER [joao.ferreira]
FOR LOGIN [joao.ferreira];

CREATE USER [miguel.sousa]
FOR LOGIN [miguel.sousa];

CREATE USER [andre.martins]
FOR LOGIN [andre.martins];

CREATE USER [sofia.gomes]
FOR LOGIN [sofia.gomes];
GO
-- Criacao das roles

CREATE ROLE roleDiretorGeral;

CREATE ROLE roleDiretorRegional;

CREATE ROLE roleGestorStand;

CREATE ROLE roleVendedor;

CREATE ROLE roleTecnico;

CREATE ROLE roleAdministrativo;
GO

--Associação dos utilizadores às roles

-- Administradora
EXEC sp_addrolemember 'db_owner', 'ana.silva';

-- Diretor Geral
EXEC sp_addrolemember 'roleDiretorGeral', 'pedro.santos';

-- Diretor Regional
EXEC sp_addrolemember 'roleDiretorRegional', 'ricardo.costa';

-- Gestora de Stand
EXEC sp_addrolemember 'roleGestorStand', 'marta.lopes';

-- Vendedores
EXEC sp_addrolemember 'roleVendedor', 'joao.ferreira';

EXEC sp_addrolemember 'roleVendedor', 'miguel.sousa';

-- Tecnico
EXEC sp_addrolemember 'roleTecnico', 'andre.martins';

-- Administrativa
EXEC sp_addrolemember 'roleAdministrativo', 'sofia.gomes';
GO


--Atribuição das permissões de consulta

-- Diretor Geral
GRANT SELECT ON SCHEMA::dbo
TO roleDiretorGeral;
GO

-- Diretor Regional
GRANT SELECT ON dbo.Stand TO roleDiretorRegional;
GRANT SELECT ON dbo.Colaborador TO roleDiretorRegional;
GRANT SELECT ON dbo.Cliente TO roleDiretorRegional;
GRANT SELECT ON dbo.Marca TO roleDiretorRegional;
GRANT SELECT ON dbo.Modelo TO roleDiretorRegional;
GRANT SELECT ON dbo.Versao TO roleDiretorRegional;
GRANT SELECT ON dbo.Veiculo TO roleDiretorRegional;
GRANT SELECT ON dbo.VeiculoUsado TO roleDiretorRegional;
GRANT SELECT ON dbo.Reserva TO roleDiretorRegional;
GRANT SELECT ON dbo.TestDrive TO roleDiretorRegional;
GRANT SELECT ON dbo.PropostaComercial TO roleDiretorRegional;
GRANT SELECT ON dbo.Venda TO roleDiretorRegional;
GRANT SELECT ON dbo.Retoma TO roleDiretorRegional;
GRANT SELECT ON dbo.AvaliacaoRetoma TO roleDiretorRegional;
GRANT SELECT ON dbo.Transferencia TO roleDiretorRegional;
GRANT SELECT ON dbo.Pagamento TO roleDiretorRegional;
GRANT SELECT ON dbo.Financiamento TO roleDiretorRegional;
GRANT SELECT ON dbo.PontoCarregamento TO roleDiretorRegional;
GO

--Gestor de Stand

GRANT SELECT ON dbo.Stand TO roleGestorStand;
GRANT SELECT ON dbo.Colaborador TO roleGestorStand;
GRANT SELECT ON dbo.Cliente TO roleGestorStand;
GRANT SELECT ON dbo.Marca TO roleGestorStand;
GRANT SELECT ON dbo.Modelo TO roleGestorStand;
GRANT SELECT ON dbo.Versao TO roleGestorStand;
GRANT SELECT ON dbo.Veiculo TO roleGestorStand;
GRANT SELECT ON dbo.VeiculoUsado TO roleGestorStand;
GRANT SELECT ON dbo.Reserva TO roleGestorStand;
GRANT SELECT ON dbo.TestDrive TO roleGestorStand;
GRANT SELECT ON dbo.PropostaComercial TO roleGestorStand;
GRANT SELECT ON dbo.Venda TO roleGestorStand;
GRANT SELECT ON dbo.Retoma TO roleGestorStand;
GRANT SELECT ON dbo.AvaliacaoRetoma TO roleGestorStand;
GRANT SELECT ON dbo.Transferencia TO roleGestorStand;
GRANT SELECT ON dbo.Pagamento TO roleGestorStand;
GRANT SELECT ON dbo.Financiamento TO roleGestorStand;
GRANT SELECT ON dbo.PontoCarregamento TO roleGestorStand;
GRANT SELECT ON dbo.HistoricoVeiculo TO roleGestorStand;
GO

--Vendedor
GRANT SELECT ON dbo.Stand TO roleVendedor;
GRANT SELECT ON dbo.Cliente TO roleVendedor;
GRANT SELECT ON dbo.Marca TO roleVendedor;
GRANT SELECT ON dbo.Modelo TO roleVendedor;
GRANT SELECT ON dbo.Versao TO roleVendedor;
GRANT SELECT ON dbo.Veiculo TO roleVendedor;
GRANT SELECT ON dbo.VeiculoUsado TO roleVendedor;
GRANT SELECT ON dbo.Reserva TO roleVendedor;
GRANT SELECT ON dbo.TestDrive TO roleVendedor;
GRANT SELECT ON dbo.PropostaComercial TO roleVendedor;
GRANT SELECT ON dbo.Venda TO roleVendedor;
GRANT SELECT ON dbo.Retoma TO roleVendedor;
GRANT SELECT ON dbo.AvaliacaoRetoma TO roleVendedor;
GO

--Técnico

GRANT SELECT ON dbo.Stand TO roleTecnico;
GRANT SELECT ON dbo.Marca TO roleTecnico;
GRANT SELECT ON dbo.Modelo TO roleTecnico;
GRANT SELECT ON dbo.Versao TO roleTecnico;
GRANT SELECT ON dbo.Veiculo TO roleTecnico;
GRANT SELECT ON dbo.VeiculoUsado TO roleTecnico;
GRANT SELECT ON dbo.AvaliacaoRetoma TO roleTecnico;
GRANT SELECT ON dbo.PontoCarregamento TO roleTecnico;
GRANT SELECT ON dbo.HistoricoVeiculo TO roleTecnico;
GO

-- Administrativo
GRANT SELECT ON dbo.Stand TO roleAdministrativo;
GRANT SELECT ON dbo.Cliente TO roleAdministrativo;
GRANT SELECT ON dbo.Colaborador TO roleAdministrativo;
GRANT SELECT ON dbo.Veiculo TO roleAdministrativo;
GRANT SELECT ON dbo.Venda TO roleAdministrativo;
GRANT SELECT ON dbo.PropostaComercial TO roleAdministrativo;
GRANT SELECT ON dbo.Pagamento TO roleAdministrativo;
GRANT SELECT ON dbo.Financiamento TO roleAdministrativo;
GRANT SELECT ON dbo.Reserva TO roleAdministrativo;
GRANT SELECT ON dbo.Retoma TO roleAdministrativo;
GO

--Permissões de execução das stored procedures
--Diretor-Geral

GRANT EXECUTE ON OBJECT::dbo.sp_CriarTransferencia
TO roleDiretorGeral;

GRANT EXECUTE ON OBJECT::dbo.sp_ConcluirTransferencia
TO roleDiretorGeral;

GRANT EXECUTE ON OBJECT::dbo.sp_CancelarTransferencia
TO roleDiretorGeral;
GO

--Diretor Regional

GRANT EXECUTE ON OBJECT::dbo.sp_CriarTransferencia
TO roleDiretorRegional;

GRANT EXECUTE ON OBJECT::dbo.sp_ConcluirTransferencia
TO roleDiretorRegional;

GRANT EXECUTE ON OBJECT::dbo.sp_CancelarTransferencia
TO roleDiretorRegional;
GO

--Gestor de Stand

GRANT EXECUTE ON OBJECT::dbo.sp_CriarReserva
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoReserva
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_RegistarRetoma
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_IncorporarRetomaEmStock
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_CriarTransferencia
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_ConcluirTransferencia
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_CancelarTransferencia
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_RealizarVenda
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_AgendarTestDrive
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoTestDrive 
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_CriarProposta
TO roleGestorStand;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoProposta
TO roleGestorStand;
GO

--Vendedor

GRANT EXECUTE ON OBJECT::dbo.sp_CriarReserva
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoReserva
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_RegistarRetoma
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_RealizarVenda
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_AgendarTestDrive
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoTestDrive 
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_CriarProposta
TO roleVendedor;

GRANT EXECUTE ON OBJECT::dbo.sp_AlterarEstadoProposta
TO roleVendedor;
GO

--Restrições de acesso - DENY
--Impedir alterações diretas às tabelas

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleDiretorGeral;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleDiretorRegional;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleGestorStand;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleVendedor;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleTecnico;

DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo
TO roleAdministrativo;
GO

--Proteger a auditoria
DENY SELECT ON OBJECT::dbo.AuditoriaVenda
TO roleDiretorRegional;

DENY SELECT ON OBJECT::dbo.AuditoriaVenda
TO roleGestorStand;

DENY SELECT ON OBJECT::dbo.AuditoriaVenda
TO roleVendedor;

DENY SELECT ON OBJECT::dbo.AuditoriaVenda
TO roleTecnico;

DENY SELECT ON OBJECT::dbo.AuditoriaVenda
TO roleAdministrativo;
GO

--Proteger dados pessoais e financeiros

-- Restricoes do tecnico

DENY SELECT ON OBJECT::dbo.Cliente
TO roleTecnico;

DENY SELECT ON OBJECT::dbo.Pagamento
TO roleTecnico;

DENY SELECT ON OBJECT::dbo.Financiamento
TO roleTecnico;

-- Restricoes do vendedor

DENY SELECT ON OBJECT::dbo.Pagamento
TO roleVendedor;

DENY SELECT ON OBJECT::dbo.Financiamento
TO roleVendedor;
GO

