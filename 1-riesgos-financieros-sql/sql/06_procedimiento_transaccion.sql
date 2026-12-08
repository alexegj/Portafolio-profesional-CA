-- ============================================================
-- Procedimiento almacenado sp_registrar_posicion (transacción)
-- Proyecto: Sistema de Gestión de Riesgos Financieros
-- Motor: MariaDB 10.x / MySQL 8
-- ============================================================
USE riesgos_financieros;

-- PROCEDIMIENTO CON TRANSACCIÓN: registra una compra solo si no rebasa el límite del portafolio.
-- Si algo falla (límite, portafolio inexistente, CHECK, FK) se hace ROLLBACK y no se guarda nada.
DROP PROCEDURE IF EXISTS sp_registrar_posicion;
DELIMITER //
CREATE PROCEDURE sp_registrar_posicion(
    IN p_portafolio INT, IN p_instrumento INT,
    IN p_cantidad DECIMAL(14,4), IN p_precio DECIMAL(14,4), IN p_fecha DATE)
BEGIN
    DECLARE v_limite DECIMAL(14,2);
    DECLARE v_invertido DECIMAL(14,2);
    DECLARE v_msg VARCHAR(200);

    -- Manejo de errores: ante cualquier error SQL, deshace todo y muestra el motivo
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msg = MESSAGE_TEXT;
        ROLLBACK;
        SELECT CONCAT('ERROR - operación cancelada: ', v_msg) AS resultado;
    END;

    START TRANSACTION;

    -- FOR UPDATE bloquea el portafolio: dos compras simultáneas no pueden rebasar el límite juntas
    SELECT limite_exposicion INTO v_limite
    FROM portafolio WHERE id_portafolio = p_portafolio FOR UPDATE;
    IF v_limite IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El portafolio no existe';
    END IF;

    SELECT COALESCE(SUM(cantidad * precio_compra), 0) INTO v_invertido
    FROM posicion WHERE id_portafolio = p_portafolio;
    IF v_invertido + p_cantidad * p_precio > v_limite THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La compra excede el límite de exposición del portafolio';
    END IF;

    INSERT INTO posicion (id_portafolio, id_instrumento, cantidad, precio_compra, fecha_compra)
    VALUES (p_portafolio, p_instrumento, p_cantidad, p_precio, p_fecha);

    COMMIT;
    SELECT CONCAT('OK - posición registrada. Uso del límite: ',
                  ROUND((v_invertido + p_cantidad * p_precio) * 100 / v_limite, 2), '%') AS resultado;
END //
DELIMITER ;
