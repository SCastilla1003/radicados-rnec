/// Migración 1: esquema inicial. Las sentencias se separan con `-- @@`.
const m001EsquemaInicial = r'''
CREATE TABLE usuarios (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(120) NOT NULL,
  usuario VARCHAR(40) NOT NULL UNIQUE,
  hash_contrasena VARCHAR(100) NOT NULL,
  rol ENUM('SECRETARIO','ADMIN') NOT NULL,
  activo TINYINT(1) NOT NULL DEFAULT 1,
  creado_en DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ultimo_ingreso DATETIME NULL,
  intentos_fallidos INT NOT NULL DEFAULT 0,
  bloqueado_hasta DATETIME NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE tipos_solicitud (
  id INT AUTO_INCREMENT PRIMARY KEY,
  nombre VARCHAR(80) NOT NULL UNIQUE,
  plazo_dias_habiles INT NOT NULL,
  activo TINYINT(1) NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE dias_no_habiles (
  fecha DATE PRIMARY KEY,
  descripcion VARCHAR(120) NOT NULL DEFAULT ''
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE consecutivos (
  anio SMALLINT NOT NULL,
  tipo ENUM('RAD','SAL') NOT NULL,
  ultimo INT NOT NULL,
  PRIMARY KEY (anio, tipo)
) ENGINE=InnoDB
-- @@
CREATE TABLE solicitudes (
  id INT AUTO_INCREMENT PRIMARY KEY,
  radicado_entrada VARCHAR(20) NOT NULL UNIQUE,
  fecha_ingreso DATETIME NOT NULL,
  remitente_nombre VARCHAR(150) NOT NULL,
  remitente_correo VARCHAR(150) NULL,
  remitente_telefono VARCHAR(30) NULL,
  medio_ingreso ENUM('FISICO','CORREO','WEB','PRESENCIAL') NOT NULL,
  folios INT NULL,
  anexos VARCHAR(255) NULL,
  tipo_solicitud_id INT NOT NULL,
  asunto VARCHAR(500) NOT NULL,
  plazo_dias_habiles INT NOT NULL,
  fecha_limite DATE NOT NULL,
  estado ENUM('EN_TRAMITE','CERRADO') NOT NULL DEFAULT 'EN_TRAMITE',
  radicado_salida VARCHAR(20) NULL UNIQUE,
  medio_entrega ENUM('CORREO','FISICO') NULL,
  fecha_cierre DATETIME NULL,
  creado_por INT NOT NULL,
  cerrado_por INT NULL,
  INDEX idx_estado_limite (estado, fecha_limite),
  INDEX idx_fecha_ingreso (fecha_ingreso),
  CONSTRAINT fk_sol_tipo FOREIGN KEY (tipo_solicitud_id) REFERENCES tipos_solicitud (id),
  CONSTRAINT fk_sol_creado FOREIGN KEY (creado_por) REFERENCES usuarios (id),
  CONSTRAINT fk_sol_cerrado FOREIGN KEY (cerrado_por) REFERENCES usuarios (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE documentos (
  id INT AUTO_INCREMENT PRIMARY KEY,
  solicitud_id INT NOT NULL,
  clase ENUM('ENTRADA','RESPUESTA','RECIBIDO_FISICO') NOT NULL,
  nombre_archivo VARCHAR(255) NOT NULL,
  tamano_bytes INT NOT NULL,
  sha256 CHAR(64) NOT NULL,
  contenido LONGBLOB NOT NULL,
  version INT NOT NULL DEFAULT 1,
  subido_por INT NOT NULL,
  subido_en DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_doc_solicitud (solicitud_id),
  CONSTRAINT fk_doc_sol FOREIGN KEY (solicitud_id) REFERENCES solicitudes (id),
  CONSTRAINT fk_doc_usuario FOREIGN KEY (subido_por) REFERENCES usuarios (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE seguimientos (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  solicitud_id INT NOT NULL,
  usuario_id INT NOT NULL,
  accion ENUM('RADICACION','ENVIO_ACUSE','NOTA','CORRECCION','ENVIO_CORREO','CIERRE','REAPERTURA') NOT NULL,
  comentario TEXT NOT NULL,
  fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_seg_solicitud (solicitud_id, fecha_hora),
  CONSTRAINT fk_seg_sol FOREIGN KEY (solicitud_id) REFERENCES solicitudes (id),
  CONSTRAINT fk_seg_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE actividad (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  usuario_id INT NULL,
  evento VARCHAR(40) NOT NULL,
  detalle VARCHAR(500) NOT NULL DEFAULT '',
  equipo VARCHAR(100) NOT NULL,
  fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_act_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TABLE configuracion (
  clave VARCHAR(60) PRIMARY KEY,
  valor TEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
-- @@
CREATE TRIGGER seguimientos_sin_update BEFORE UPDATE ON seguimientos FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La bitácora no se puede modificar'
-- @@
CREATE TRIGGER seguimientos_sin_delete BEFORE DELETE ON seguimientos FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La bitácora no se puede modificar'
-- @@
CREATE TRIGGER seguimientos_nota_cerrado BEFORE INSERT ON seguimientos FOR EACH ROW
BEGIN
  IF NEW.accion = 'NOTA' AND
     (SELECT estado FROM solicitudes WHERE id = NEW.solicitud_id) = 'CERRADO' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El caso está cerrado';
  END IF;
END
-- @@
CREATE TRIGGER documentos_sin_update BEFORE UPDATE ON documentos FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Los documentos no se pueden modificar'
-- @@
CREATE TRIGGER documentos_sin_delete BEFORE DELETE ON documentos FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Los documentos no se pueden modificar'
-- @@
CREATE TRIGGER actividad_sin_update BEFORE UPDATE ON actividad FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El registro de actividad no se puede modificar'
-- @@
CREATE TRIGGER actividad_sin_delete BEFORE DELETE ON actividad FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El registro de actividad no se puede modificar'
-- @@
CREATE TRIGGER solicitudes_sin_delete BEFORE DELETE ON solicitudes FOR EACH ROW
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Las solicitudes no se pueden borrar'
-- @@
CREATE TRIGGER solicitudes_cerrada BEFORE UPDATE ON solicitudes FOR EACH ROW
BEGIN
  IF OLD.estado = 'CERRADO' AND COALESCE(@permitir_cambio_cerrado, 0) <> 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El caso está cerrado y no se puede modificar';
  END IF;
END
-- @@
INSERT INTO tipos_solicitud (nombre, plazo_dias_habiles) VALUES
  ('Petición general', 15),
  ('Petición de documentos o información', 10),
  ('Consulta', 30),
  ('Queja', 15),
  ('Reclamo', 15),
  ('Sugerencia', 15),
  ('Denuncia', 15),
  ('Otro', 15)
''';
