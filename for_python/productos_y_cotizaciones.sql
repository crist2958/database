
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 1;


CREATE TABLE IF NOT EXISTS categorias (
  idCategoria     INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre          VARCHAR(120) NOT NULL,
  descripcion     VARCHAR(300),
  fechaRegistro   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idCategoria),
  UNIQUE KEY ux_categorias_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


CREATE TABLE IF NOT EXISTS proveedores (
  idProveedor   INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre        VARCHAR(160) NOT NULL,
  telefono      VARCHAR(20) NOT NULL,
  email         VARCHAR(255),
  direccion     VARCHAR(255),
  pagWeb        VARCHAR(255),
  idCategoria   INT UNSIGNED NOT NULL,
  fechaRegistro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idProveedor),
  KEY ix_proveedores_categoria (idCategoria),
  CONSTRAINT fk_proveedores_categoria
    FOREIGN KEY (idCategoria) REFERENCES categorias(idCategoria)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


CREATE TABLE IF NOT EXISTS contacto_proveedor (
  idContaProv    INT UNSIGNED NOT NULL AUTO_INCREMENT,
  idProveedor    INT UNSIGNED NOT NULL,
  nombre         VARCHAR(160) NOT NULL,
  area           VARCHAR(120),
  telefono       VARCHAR(20) NOT NULL,
  email          VARCHAR(255) NOT NULL,
  fechaRegistro  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idContaProv),
  KEY ix_contacto_proveedor_prov (idProveedor),
  CONSTRAINT fk_contacto_proveedor_proveedor
    FOREIGN KEY (idProveedor) REFERENCES proveedores(idProveedor)
    ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


CREATE TABLE IF NOT EXISTS productos (
  idProducto    INT UNSIGNED NOT NULL AUTO_INCREMENT,
  nombre        VARCHAR(200) NOT NULL,
  NoSerie       VARCHAR(120) NOT NULL,
  marca         VARCHAR(120) NOT NULL,
  modelo        VARCHAR(160) NOT NULL,
  descripcion   TEXT,
  precio        DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  stock         INT NOT NULL DEFAULT 0,
  idProveedor   INT UNSIGNED NOT NULL,
  idCategoria   INT UNSIGNED NOT NULL,
  foto          VARCHAR(255), 
  fechaRegistro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (idProducto),
  UNIQUE KEY ux_productos_noserie (NoSerie),
  KEY ix_productos_categoria (idCategoria),
  KEY ix_productos_proveedor (idProveedor),
  KEY ix_productos_nombre (nombre),
  CONSTRAINT fk_productos_proveedor
    FOREIGN KEY (idProveedor) REFERENCES proveedores(idProveedor)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_productos_categoria
    FOREIGN KEY (idCategoria) REFERENCES categorias(idCategoria)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


CREATE TABLE IF NOT EXISTS cotizaciones (
  idCotizacion          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  folio                 VARCHAR(32) NOT NULL,       
  fecha                 DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  idCliente             INT UNSIGNED NOT NULL,
  idContacto            INT UNSIGNED NULL,         
  idUsuario             INT NOT NULL,      
  estatus               ENUM('guardada','enviada','borrador','cancelada') NOT NULL DEFAULT 'guardada',
  descuentoPorcentaje   DECIMAL(5,2) NOT NULL DEFAULT 0.00,
  ivaHabilitado         TINYINT(1) NOT NULL DEFAULT 1,
  ivaPorcentaje         DECIMAL(5,2) NOT NULL DEFAULT 16.00,
  subtotal              DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  descuentoImporte      DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  ivaImporte            DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  total                 DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  fechaCreacion         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  fechaActualizacion    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (idCotizacion),
  UNIQUE KEY ux_cotizaciones_folio (folio),
  KEY ix_cotizaciones_cliente (idCliente),
  KEY ix_cotizaciones_usuario (idUsuario),
  KEY ix_cotizaciones_status_fecha (estatus, fecha),
  CONSTRAINT fk_cotizaciones_cliente
    FOREIGN KEY (idCliente) REFERENCES clientes(idCliente)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_cotizaciones_contacto
    FOREIGN KEY (idContacto) REFERENCES contacto(idContacto)
    ON UPDATE CASCADE ON DELETE SET NULL,
  CONSTRAINT fk_cotizaciones_usuario
    FOREIGN KEY (idUsuario) REFERENCES usuarios(idUsuario)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS cotizacion_items (
  idItem         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  idCotizacion   INT UNSIGNED NOT NULL,
  idProducto     INT UNSIGNED NULL,  -- opcional (pueden ser ítems libres)
  nombre         VARCHAR(200) NOT NULL,
  marca          VARCHAR(120),
  modelo         VARCHAR(160),
  NoSerie        VARCHAR(160),
  precioUnitario DECIMAL(12,2) NOT NULL DEFAULT 0.00,
  cantidad       INT UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (idItem),
  KEY ix_cotitems_cot (idCotizacion),
  KEY ix_cotitems_producto (idProducto),
  CONSTRAINT fk_cotitems_cot
    FOREIGN KEY (idCotizacion) REFERENCES cotizaciones(idCotizacion)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_cotitems_producto
    FOREIGN KEY (idProducto) REFERENCES productos(idProducto)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


DROP VIEW IF EXISTS vw_cotizaciones_listado;
CREATE VIEW vw_cotizaciones_listado AS
SELECT
  ct.idCotizacion        AS id,
  ct.folio,
  ct.fecha,
  ct.total,
  ct.estatus,
  CASE
    WHEN c.tipoCliente = 'Persona'
      THEN CONCAT(c.nombre, ' ', COALESCE(c.apellidoP,''), ' ', COALESCE(c.apellidoM,''))
    ELSE c.nombre
  END AS clienteNombre
FROM cotizaciones ct
JOIN clientes c ON c.idCliente = ct.idCliente;

DROP VIEW IF EXISTS vw_productos_detalle;
CREATE VIEW vw_productos_detalle AS
SELECT
  p.idProducto, p.nombre, p.NoSerie, p.marca, p.modelo, p.descripcion,
  p.precio, p.stock, p.foto, p.fechaRegistro,
  pr.idProveedor, pr.nombre AS proveedorNombre,
  cat.idCategoria, cat.nombre AS categoriaNombre
FROM productos p
JOIN proveedores pr ON pr.idProveedor = p.idProveedor
JOIN categorias cat ON cat.idCategoria = p.idCategoria;

CREATE INDEX IF NOT EXISTS ix_categorias_fecha ON categorias(fechaRegistro);
CREATE INDEX IF NOT EXISTS ix_proveedores_nombre ON proveedores(nombre);
CREATE INDEX IF NOT EXISTS ix_productos_precio ON productos(precio);
CREATE INDEX IF NOT EXISTS ix_cotizaciones_total ON cotizaciones(total);

