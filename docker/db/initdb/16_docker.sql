-- =========================================================
-- 16_docker.sql
-- LogiTrack-DB version Docker: lo que necesita la demo publica
-- y no existia en UBUCLI.
-- Se ejecuta una sola vez, en el primer arranque (arranque.sh),
-- como dba, conectado a logitrack_db, despues del 15.
-- Partes: A rol de consulta, B usuario de consulta, C bucle de la simulacion.
-- =========================================================

\set ON_ERROR_STOP on

-- =========================================================
-- A. ROL DE CONSULTA: solo lectura de las vistas del panel
-- =========================================================

-- Rol de grupo, sin login (mismo patron que rol_operador)
CREATE ROLE rol_consulta NOLOGIN;

-- Los permisos sobre las vistas los da su propietario
SET ROLE rol_propietario;

GRANT CONNECT ON DATABASE logitrack_db TO rol_consulta;
GRANT USAGE ON SCHEMA logitrack TO rol_consulta;

-- Las mismas 12 vistas que rol_operador (9 del 14 y 3 del 15).
-- Sin INSERT en clientes ni EXECUTE de registrar_envio_panel.
GRANT SELECT ON logitrack.v_panel_indicadores,
                logitrack.v_panel_servicios,
                logitrack.v_panel_ultimos_envios,
                logitrack.v_panel_rutas,
                logitrack.v_panel_recorrido,
                logitrack.v_panel_posiciones,
                logitrack.v_panel_servicios_activos,
                logitrack.v_seguimiento_envios,
                logitrack.v_hoja_ruta,
                logitrack.v_panel_justificante,
                logitrack.v_panel_etiquetas,
                logitrack.v_panel_clientes
TO rol_consulta;

RESET ROLE;

-- =========================================================
-- B. USUARIO DE CONSULTA: acceso de solo lectura a la demo
-- =========================================================

-- Usuario con login en rol_consulta, creado como dba.
-- Sin contrasena aqui: la pone claves_usuarios.sql desde
-- el .env (CONSULTA1_PASSWORD), igual que operador1.
-- Como mucho 3 conexiones a la vez.

CREATE ROLE consulta1 LOGIN CONNECTION LIMIT 3 IN ROLE rol_consulta;

-- =========================================================
-- C. BUCLE DE LA SIMULACION (rutas 8 y 9)
-- =========================================================
-- En cada vuelta (cada 15 s, simulador del paso 8):
-- 1. Cierra la ruta que ha recorrido todos sus puntos
--    (como cerrar_simulacion.sql).
-- 2. Reinicia la ruta que lleva 2 minutos o mas finalizada
--    (como reiniciar_simulacion.sql).
-- 3. Avanza la simulacion con avanzar_simulacion() (script 05).
-- SECURITY DEFINER: se ejecuta como su propietario
-- (rol_propietario); quien la llama solo necesita EXECUTE.

SET ROLE rol_propietario;

CREATE OR REPLACE FUNCTION logitrack.ciclo_simulacion()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = logitrack, pg_temp
AS $$
DECLARE
    v_insertadas INTEGER;
BEGIN
    -- 1. Cerrar: en curso y con todos sus puntos recorridos
    UPDATE logitrack.rutas r
    SET estado_ruta = 'finalizada',
        hora_llegada = (SELECT MAX(pg.fecha_hora)::TIME(0)
                        FROM logitrack.posiciones_gps pg
                        WHERE pg.ruta_id = r.ruta_id)
    WHERE r.ruta_id IN (8, 9)
      AND r.estado_ruta = 'en_curso'
      AND (SELECT COUNT(*) FROM logitrack.posiciones_gps pg
           WHERE pg.ruta_id = r.ruta_id)
        = (SELECT COUNT(*) FROM logitrack.puntos_recorrido pr
           WHERE pr.ruta_id = r.ruta_id);

    -- 2. Reiniciar: finalizada hace 2 minutos o mas
    --    y solo antes de las 22:30, para que ninguna ruta cruce la medianoche
    DELETE FROM logitrack.posiciones_gps pg
    WHERE pg.ruta_id IN (SELECT r.ruta_id
                         FROM logitrack.rutas r
                         WHERE r.ruta_id IN (8, 9)
                           AND r.estado_ruta = 'finalizada'
                           AND r.fecha + r.hora_llegada + INTERVAL '2 minutes' <= LOCALTIMESTAMP
                           AND LOCALTIME < TIME '22:30');

    UPDATE logitrack.rutas r
    SET estado_ruta = 'en_curso',
        fecha = CURRENT_DATE,
        hora_salida = LOCALTIME(0),
        hora_llegada = NULL
    WHERE r.ruta_id IN (8, 9)
      AND r.estado_ruta = 'finalizada'
      AND r.fecha + r.hora_llegada + INTERVAL '2 minutes' <= LOCALTIMESTAMP
      AND LOCALTIME < TIME '22:30';

    -- 3. Avanzar un punto las rutas en curso
    SELECT logitrack.avanzar_simulacion() INTO v_insertadas;

    RETURN v_insertadas;
END;
$$;

-- Por defecto cualquiera puede ejecutar una funcion nueva:
-- se quita a todos y se da solo al rol del simulador.
REVOKE ALL ON FUNCTION logitrack.ciclo_simulacion() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION logitrack.ciclo_simulacion() TO rol_simulacion;

RESET ROLE;
