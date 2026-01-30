-- ============================================================================
-- Compusur – Núcleo de Usuarios/Roles/Permisos/Sesiones/Auditoría (Compat)
-- MySQL / MariaDB compatible (sin UNSIGNED, SP con VARCHAR)
-- ============================================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- USE tu_base_de_datos;

-- ============================================================================
-- Limpieza (orden correcto por FKs)
-- ============================================================================
DROP VIEW IF EXISTS vw_usuarios_con_roles;
DROP TABLE IF EXISTS usuario_permisos;
DROP TABLE IF EXISTS rol_permisos;
DROP TABLE IF EXISTS historico_sesiones;
DROP TABLE IF EXISTS auditoria;
DROP TABLE IF EXISTS usuarios;
DROP TABLE IF EXISTS roles;
DROP TABLE IF EXISTS permisos;

-- ============================================================================
-- Tablas
-- ============================================================================

CREATE TABLE roles (
  idRol        INT NOT NULL AUTO_INCREMENT,
  nombreRol    VARCHAR(80) NOT NULL UNIQUE,
  descripcion  VARCHAR(255) NULL,
  PRIMARY KEY (idRol)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE permisos (
  idPermiso  INT NOT NULL AUTO_INCREMENT,
  tabla      VARCHAR(100) NOT NULL,
  accion     VARCHAR(30)  NOT NULL,
  PRIMARY KEY (idPermiso),
  UNIQUE KEY uq_permiso (tabla, accion)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE usuarios (
  idUsuario      INT NOT NULL AUTO_INCREMENT,
  nombreUsuario  VARCHAR(50)  NOT NULL,
  nombre         VARCHAR(120) NOT NULL,
  apellidop      VARCHAR(120) NOT NULL,
  apellidom      VARCHAR(120) NOT NULL,
  email          VARCHAR(255) NOT NULL,
  telefono       VARCHAR(20)  NULL,
  password_hash  VARCHAR(255) NOT NULL,
  idRol          INT NOT NULL,
  estatus        ENUM('Activo','Inactivo') NOT NULL DEFAULT 'Activo',
  foto           VARCHAR(255) NULL,
  is_superadmin  TINYINT(1) NOT NULL DEFAULT 0,
  fechaRegistro  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idUsuario),
  UNIQUE KEY uq_usuarios_username (nombreUsuario),
  UNIQUE KEY uq_usuarios_email (email),
  KEY idx_usuarios_idRol (idRol),
  CONSTRAINT fk_usuarios_rol
    FOREIGN KEY (idRol) REFERENCES roles(idRol)
    ON UPDATE RESTRICT ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE usuario_permisos (
  idUsuario  INT NOT NULL,
  idPermiso  INT NOT NULL,
  PRIMARY KEY (idUsuario, idPermiso),
  KEY idx_up_permiso (idPermiso),
  CONSTRAINT fk_up_usuario
    FOREIGN KEY (idUsuario) REFERENCES usuarios(idUsuario)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_up_permiso
    FOREIGN KEY (idPermiso) REFERENCES permisos(idPermiso)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE rol_permisos (
  idRol     INT NOT NULL,
  idPermiso INT NOT NULL,
  PRIMARY KEY (idRol, idPermiso),
  KEY idx_rp_permiso (idPermiso),
  CONSTRAINT fk_rp_rol
    FOREIGN KEY (idRol) REFERENCES roles(idRol)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_rp_permiso
    FOREIGN KEY (idPermiso) REFERENCES permisos(idPermiso)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE historico_sesiones (
  idSesion      BIGINT NOT NULL AUTO_INCREMENT,
  idUsuario     INT NOT NULL,
  direccion_ip  VARCHAR(45)  NULL,
  user_agent    VARCHAR(512) NULL,
  token_sesion  VARCHAR(512) NOT NULL,
  fechaLogin    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fechaLogout   DATETIME NULL,
  PRIMARY KEY (idSesion),
  KEY idx_hs_usuario (idUsuario),
  KEY idx_hs_token (token_sesion),
  CONSTRAINT fk_hs_usuario
    FOREIGN KEY (idUsuario) REFERENCES usuarios(idUsuario)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Auditoría (usada por utils/auditoria.py)
CREATE TABLE auditoria (
  idAuditoria        BIGINT NOT NULL AUTO_INCREMENT,
  idUsuario          INT NULL,
  accion             VARCHAR(30) NOT NULL,
  tabla              VARCHAR(100) NOT NULL,
  idRegistro         BIGINT NULL,
  valoresAnteriores  JSON NULL,
  valoresNuevos      JSON NULL,
  fechaAccion        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idAuditoria),
  KEY idx_aud_usuario (idUsuario),
  KEY idx_aud_tabla_accion (tabla, accion),
  CONSTRAINT fk_aud_usuario
    FOREIGN KEY (idUsuario) REFERENCES usuarios(idUsuario)
    ON UPDATE SET NULL ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- Vista
-- ============================================================================
CREATE VIEW vw_usuarios_con_roles AS
SELECT
  u.idUsuario,
  u.nombreUsuario,
  u.nombre,
  u.apellidop,
  u.apellidom,
  u.email,
  u.telefono,
  u.estatus,
  u.foto,
  u.is_superadmin,
  u.fechaRegistro,
  u.idRol,
  r.nombreRol AS rol
FROM usuarios u
JOIN roles r ON r.idRol = u.idRol;

-- ============================================================================
-- SP: sp_GestionarPermiso (compat: parámetros VARCHAR)
-- tipoDestino: 'usuario' | 'rol'
-- operacion : 'asignar' | 'revocar'
-- ============================================================================
DROP PROCEDURE IF EXISTS sp_GestionarPermiso;
DELIMITER $$

CREATE PROCEDURE sp_GestionarPermiso(
    IN p_tipoDestino ENUM('usuario','rol'),
    IN p_idDestino   INT UNSIGNED,
    IN p_tabla       VARCHAR(100)
        CHARACTER SET utf8mb4
        COLLATE utf8mb4_unicode_ci,
    IN p_accion      VARCHAR(30)
        CHARACTER SET utf8mb4
        COLLATE utf8mb4_unicode_ci,
    IN p_operacion   ENUM('asignar','revocar')
)
BEGIN
    DECLARE v_idPermiso INT UNSIGNED;
    DECLARE v_exists INT DEFAULT 0;

    IF p_tipoDestino NOT IN ('usuario','rol') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'tipoDestino inválido';
    END IF;

    IF p_operacion NOT IN ('asignar','revocar') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'operacion inválida';
    END IF;

    SELECT idPermiso INTO v_idPermiso
    FROM permisos
    WHERE tabla = p_tabla
      AND accion = p_accion
    LIMIT 1;

    IF v_idPermiso IS NULL THEN
        INSERT INTO permisos(tabla, accion)
        VALUES(p_tabla, p_accion);
        SET v_idPermiso = LAST_INSERT_ID();
    END IF;

    IF p_tipoDestino = 'usuario' THEN
        SELECT COUNT(*) INTO v_exists FROM usuarios WHERE idUsuario = p_idDestino;
        IF v_exists = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Usuario no encontrado';
        END IF;

        IF p_operacion = 'asignar' THEN
            INSERT IGNORE INTO usuario_permisos(idUsuario, idPermiso)
            VALUES (p_idDestino, v_idPermiso);
        ELSE
            DELETE FROM usuario_permisos
            WHERE idUsuario = p_idDestino AND idPermiso = v_idPermiso;
        END IF;
    ELSE
        SELECT COUNT(*) INTO v_exists FROM roles WHERE idRol = p_idDestino;
        IF v_exists = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rol no encontrado';
        END IF;

        IF p_operacion = 'asignar' THEN
            INSERT IGNORE INTO rol_permisos(idRol, idPermiso)
            VALUES (p_idDestino, v_idPermiso);
        ELSE
            DELETE FROM rol_permisos
            WHERE idRol = p_idDestino AND idPermiso = v_idPermiso;
        END IF;
    END IF;
END$$
DELIMITER ;

-- DBeaver no permite la sintaxis como delimiter 
-- version sin delimiter

DROP PROCEDURE IF EXISTS sp_GestionarPermiso;

CREATE PROCEDURE sp_GestionarPermiso(
    IN p_tipoDestino ENUM('usuario','rol'),
    IN p_idDestino   INT UNSIGNED,
    IN p_tabla       VARCHAR(100)
        CHARACTER SET utf8mb4
        COLLATE utf8mb4_unicode_ci,
    IN p_accion      VARCHAR(30)
        CHARACTER SET utf8mb4
        COLLATE utf8mb4_unicode_ci,
    IN p_operacion   ENUM('asignar','revocar')
)
BEGIN
    DECLARE v_idPermiso INT UNSIGNED;
    DECLARE v_exists INT DEFAULT 0;

    IF p_tipoDestino NOT IN ('usuario','rol') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'tipoDestino inválido';
    END IF;

    IF p_operacion NOT IN ('asignar','revocar') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'operacion inválida';
    END IF;

    SELECT idPermiso INTO v_idPermiso
    FROM permisos
    WHERE tabla = p_tabla
      AND accion = p_accion
    LIMIT 1;

    IF v_idPermiso IS NULL THEN
        INSERT INTO permisos(tabla, accion)
        VALUES(p_tabla, p_accion);
        SET v_idPermiso = LAST_INSERT_ID();
    END IF;

    IF p_tipoDestino = 'usuario' THEN

        SELECT COUNT(*) INTO v_exists
        FROM usuarios
        WHERE idUsuario = p_idDestino;

        IF v_exists = 0 THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Usuario no encontrado';
        END IF;

        IF p_operacion = 'asignar' THEN
            INSERT IGNORE INTO usuario_permisos(idUsuario, idPermiso)
            VALUES (p_idDestino, v_idPermiso);
        ELSE
            DELETE FROM usuario_permisos
            WHERE idUsuario = p_idDestino
              AND idPermiso = v_idPermiso;
        END IF;

    ELSE

        SELECT COUNT(*) INTO v_exists
        FROM roles
        WHERE idRol = p_idDestino;

        IF v_exists = 0 THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Rol no encontrado';
        END IF;

        IF p_operacion = 'asignar' THEN
            INSERT IGNORE INTO rol_permisos(idRol, idPermiso)
            VALUES (p_idDestino, v_idPermiso);
        ELSE
            DELETE FROM rol_permisos
            WHERE idRol = p_idDestino
              AND idPermiso = v_idPermiso;
        END IF;

    END IF;
END;


-- ============================================================================
-- Seeds mínimos
-- ============================================================================

INSERT INTO roles (nombreRol, descripcion) VALUES
  ('Administrador', 'Acceso total'),
  ('Operador', 'Acceso operativo'),
  ('Consulta', 'Solo lectura')
ON DUPLICATE KEY UPDATE descripcion = VALUES(descripcion);

-- Permisos base (si ya existen, no se duplican)
INSERT INTO permisos (tabla, accion) VALUES
  ('usuarios','read'), ('usuarios','create'), ('usuarios','update'), ('usuarios','delete'),
  ('roles','read'), ('roles','create'), ('roles','update'), ('roles','delete'),
  ('permisos','read'), ('permisos','update')
ON DUPLICATE KEY UPDATE accion = VALUES(accion);

-- Asignar todos los permisos al rol Administrador
INSERT IGNORE INTO rol_permisos (idRol, idPermiso)
SELECT r.idRol, p.idPermiso
  FROM roles r CROSS JOIN permisos p
 WHERE r.nombreRol = 'Administrador';

-- ============================================================================
-- Usuarios (5 normales + 1 superadmin)
-- Reemplaza los hashes por tus bcrypt reales
-- ============================================================================

-- Superadmin
INSERT INTO usuarios
(nombreUsuario, nombre, apellidop, apellidom, email, telefono, password_hash, idRol, estatus, is_superadmin)
VALUES
('superadmin', 'Root', 'Sys', 'Master', 'root@example.com', NULL,
 '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy', 1, 'Activo', 1)
ON DUPLICATE KEY UPDATE
 password_hash = VALUES(password_hash),
 idRol = VALUES(idRol),
 estatus = VALUES(estatus),
 is_superadmin = VALUES(is_superadmin);

-- Cinco usuarios
INSERT INTO usuarios
(nombreUsuario, nombre, apellidop, apellidom, email, telefono, password_hash, idRol, estatus, is_superadmin)
VALUES
('admin',   'Ada',     'Lovelace',  'Tech',   'admin@example.com',   '5551112222', '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy',   1, 'Activo', 0),
('oper1',   'Alan',    'Turing',    'Ops',    'oper1@example.com',   '5551113333', '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy',   2, 'Activo', 0),
('oper2',   'Grace',   'Hopper',    'Ops',    'oper2@example.com',   '5551114444', '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy',   2, 'Activo', 0),
('cons1',   'Linus',   'Torvalds',  'View',   'cons1@example.com',   '5551115555', '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy',   3, 'Activo', 0),
('cons2',   'Margaret','Hamilton',  'View',   'cons2@example.com',   '5551116666', '$2b$12$cAkE6DgsMAiFGN4zT63FYec6dw2zDMvmVGr6Oe0G6.c63ykhYoIYy',   3, 'Activo', 0)
ON DUPLICATE KEY UPDATE
 password_hash = VALUES(password_hash),
 idRol = VALUES(idRol),
 estatus = VALUES(estatus);

-- (Opcional) Ejemplos de uso del SP
-- CALL sp_GestionarPermiso('usuario', 2, 'clientes', 'read', 'asignar');
-- CALL sp_GestionarPermiso('rol', 2, 'ventas', 'create', 'asignar');
