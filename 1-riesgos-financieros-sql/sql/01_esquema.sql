-- ============================================================
-- Esquema: crea la base de datos y las 8 tablas (reinicia todo desde cero)
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================

-- ESQUEMA: 8 tablas (riesgo de crédito + riesgo de mercado)
DROP DATABASE IF EXISTS riesgos_financieros;
CREATE DATABASE riesgos_financieros CHARACTER SET utf8mb4;
USE riesgos_financieros;

-- ---------- Riesgo de crédito ----------
CREATE TABLE calificacion (
    id_calificacion     INT AUTO_INCREMENT PRIMARY KEY,
    codigo              VARCHAR(4) NOT NULL UNIQUE,
    prob_incumplimiento DECIMAL(6,4) NOT NULL,          -- PD
    CONSTRAINT ck_calif_pd CHECK (prob_incumplimiento BETWEEN 0 AND 1)
);

CREATE TABLE contraparte (
    id_contraparte  INT AUTO_INCREMENT PRIMARY KEY,
    nombre          VARCHAR(80) NOT NULL,
    rfc             VARCHAR(13) NOT NULL UNIQUE,
    sector          VARCHAR(40) NOT NULL,
    id_calificacion INT NOT NULL,
    CONSTRAINT fk_cp_calif FOREIGN KEY (id_calificacion) REFERENCES calificacion (id_calificacion)
);

CREATE TABLE credito (
    id_credito        INT AUTO_INCREMENT PRIMARY KEY,
    id_contraparte    INT NOT NULL,
    monto             DECIMAL(14,2) NOT NULL,
    tasa_anual        DECIMAL(5,4) NOT NULL,
    plazo_meses       INT NOT NULL,
    fecha_inicio      DATE NOT NULL,
    severidad_perdida DECIMAL(4,3) NOT NULL,            -- LGD
    CONSTRAINT fk_cred_cp    FOREIGN KEY (id_contraparte) REFERENCES contraparte (id_contraparte),
    CONSTRAINT ck_cred_monto CHECK (monto > 0),
    CONSTRAINT ck_cred_tasa  CHECK (tasa_anual BETWEEN 0 AND 1),
    CONSTRAINT ck_cred_lgd   CHECK (severidad_perdida BETWEEN 0 AND 1)
);

CREATE TABLE pago_credito (
    id_pago           INT AUTO_INCREMENT PRIMARY KEY,
    id_credito        INT NOT NULL,
    num_cuota         INT NOT NULL,
    fecha_vencimiento DATE NOT NULL,
    monto_cuota       DECIMAL(14,2) NOT NULL,
    capital_cuota     DECIMAL(14,2) NOT NULL,           -- parte de la cuota que baja la deuda
    fecha_pago        DATE NULL,                        -- NULL = cuota sin pagar
    UNIQUE (id_credito, num_cuota),
    CONSTRAINT fk_pago_cred FOREIGN KEY (id_credito) REFERENCES credito (id_credito) ON DELETE CASCADE,
    CONSTRAINT ck_pago_capital CHECK (capital_cuota <= monto_cuota)
);

-- ---------- Riesgo de mercado ----------
CREATE TABLE instrumento (
    id_instrumento INT AUTO_INCREMENT PRIMARY KEY,
    ticker         VARCHAR(12) NOT NULL UNIQUE,
    nombre         VARCHAR(60) NOT NULL,
    tipo           ENUM('Acción','Bono','Divisa') NOT NULL
);

CREATE TABLE precio_diario (
    id_instrumento INT NOT NULL,
    fecha          DATE NOT NULL,
    precio_cierre  DECIMAL(14,4) NOT NULL,
    PRIMARY KEY (id_instrumento, fecha),
    CONSTRAINT fk_precio_inst FOREIGN KEY (id_instrumento) REFERENCES instrumento (id_instrumento) ON DELETE CASCADE,
    CONSTRAINT ck_precio CHECK (precio_cierre > 0)
);

CREATE TABLE portafolio (
    id_portafolio     INT AUTO_INCREMENT PRIMARY KEY,
    nombre            VARCHAR(60) NOT NULL UNIQUE,
    limite_exposicion DECIMAL(14,2) NOT NULL,           -- máximo que se puede invertir
    CONSTRAINT ck_port_limite CHECK (limite_exposicion > 0)
);

CREATE TABLE posicion (                                 -- tabla intermedia portafolio <-> instrumento
    id_posicion    INT AUTO_INCREMENT PRIMARY KEY,
    id_portafolio  INT NOT NULL,
    id_instrumento INT NOT NULL,
    cantidad       DECIMAL(14,4) NOT NULL,
    precio_compra  DECIMAL(14,4) NOT NULL,
    fecha_compra   DATE NOT NULL,
    CONSTRAINT fk_pos_port FOREIGN KEY (id_portafolio)  REFERENCES portafolio (id_portafolio),
    CONSTRAINT fk_pos_inst FOREIGN KEY (id_instrumento) REFERENCES instrumento (id_instrumento),
    CONSTRAINT ck_pos_cant   CHECK (cantidad > 0),
    CONSTRAINT ck_pos_precio CHECK (precio_compra > 0)
);
