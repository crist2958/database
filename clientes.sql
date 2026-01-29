
-- ============================================================================
-- Compusur – Clientes / Empresas / Contactos / Direcciones (MySQL 8.x)
-- Inferred from Flask endpoints provided
-- ============================================================================
SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- CREATE DATABASE IF NOT EXISTS compusur CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
-- USE compusur;

-- Drop in dependency order
DROP TABLE IF EXISTS contacto;
DROP TABLE IF EXISTS direcciones_envio;
DROP TABLE IF EXISTS empresas;
DROP TABLE IF EXISTS clientes;

-- ============================================================================
-- Base table: clientes
--   tipoCliente: 'Persona' | 'Empresa'
--   estatus    : 'Activo' | 'Inactivo'
--   rfc UNIQUE (permite NULL; múltiples NULL válidos)
-- ============================================================================
CREATE TABLE clientes (
  idCliente      INT UNSIGNED NOT NULL AUTO_INCREMENT,
  tipoCliente    ENUM('Persona','Empresa') NOT NULL,
  nombre         VARCHAR(160) NOT NULL,
  apellidoP      VARCHAR(160) NULL,
  apellidoM      VARCHAR(160) NULL,
  rfc            VARCHAR(13) NULL,
  telefono       VARCHAR(20) NULL,
  email          VARCHAR(255) NOT NULL,
  direccion      VARCHAR(255) NULL,
  notas          TEXT NULL,
  estatus        ENUM('Activo','Inactivo') NOT NULL DEFAULT 'Activo',
  fechaRegistro  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idCliente),
  UNIQUE KEY uq_clientes_rfc (rfc),
  KEY idx_clientes_tipo (tipoCliente),
  KEY idx_clientes_estatus (estatus),
  KEY idx_clientes_email (email),
  KEY idx_clientes_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- empresas: datos fiscales y de facturación vinculados a clientes (tipo Empresa)
--   ON DELETE CASCADE desde clientes
-- ============================================================================
CREATE TABLE empresas (
  idEmpresa          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  idCliente          INT UNSIGNED NOT NULL,
  razonSocial        VARCHAR(200) NOT NULL,
  telefonoContacto   VARCHAR(20) NULL,
  domicilioFiscal    VARCHAR(255) NOT NULL,
  numFacturacion     VARCHAR(50) NULL,
  PRIMARY KEY (idEmpresa),
  UNIQUE KEY uq_empresas_cliente (idCliente),
  KEY idx_empresas_razon (razonSocial),
  CONSTRAINT fk_empresas_cliente
    FOREIGN KEY (idCliente) REFERENCES clientes(idCliente)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- contacto: contactos de empresa (N..* por empresa)
--   ON DELETE CASCADE desde empresas
-- ============================================================================
CREATE TABLE contacto (
  idContacto     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  idEmpresa      INT UNSIGNED NOT NULL,
  nombre         VARCHAR(160) NOT NULL,
  apellidoP      VARCHAR(160) NULL,
  apellidoM      VARCHAR(160) NULL,
  Area           VARCHAR(120) NULL,
  telefono       VARCHAR(20) NULL,
  email          VARCHAR(255) NOT NULL,
  PRIMARY KEY (idContacto),
  KEY idx_contacto_empresa (idEmpresa),
  KEY idx_contacto_email (email),
  CONSTRAINT fk_contacto_empresa
    FOREIGN KEY (idEmpresa) REFERENCES empresas(idEmpresa)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- direcciones_envio: direcciones por cliente (Persona o Empresa)
--   ON DELETE CASCADE desde clientes
-- ============================================================================
CREATE TABLE direcciones_envio (
  idDireccionEnvio  INT UNSIGNED NOT NULL AUTO_INCREMENT,
  idCliente         INT UNSIGNED NOT NULL,
  calle             VARCHAR(160) NOT NULL,
  numero            VARCHAR(30) NULL,
  colonia           VARCHAR(160) NULL,
  codigoPostal      VARCHAR(10) NOT NULL,
  pais              VARCHAR(90) NOT NULL,
  estado            VARCHAR(120) NOT NULL,
  ciudad            VARCHAR(120) NOT NULL,
  PRIMARY KEY (idDireccionEnvio),
  KEY idx_dir_cliente (idCliente),
  KEY idx_dir_cp (codigoPostal),
  CONSTRAINT fk_dir_cliente
    FOREIGN KEY (idCliente) REFERENCES clientes(idCliente)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- Vistas útiles para listados y exportes (opcional)
--   No son estrictamente necesarias para los endpoints, pero ayudan.
-- ============================================================================
DROP VIEW IF EXISTS vw_empresas_listado;
CREATE VIEW vw_empresas_listado AS
SELECT
  c.idCliente,
  e.idEmpresa,
  c.nombre,
  c.rfc,
  c.telefono,
  c.email,
  c.fechaRegistro,
  c.estatus,
  e.razonSocial,
  e.domicilioFiscal
FROM clientes c
JOIN empresas e ON e.idCliente = c.idCliente
WHERE c.tipoCliente = 'Empresa';

DROP VIEW IF EXISTS vw_personas_listado;
CREATE VIEW vw_personas_listado AS
SELECT
  c.idCliente,
  c.nombre,
  c.apellidoP,
  c.apellidoM,
  c.rfc,
  c.telefono,
  c.email,
  c.direccion,
  c.fechaRegistro,
  c.estatus
FROM clientes c
WHERE c.tipoCliente = 'Persona';
