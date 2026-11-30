-- =========================================================
-- INSERCION DE DATOS DE PRUEBA
-- PROYECTO: LogiTrack-DB
-- =========================================================

-- Requisito: haber ejecutado antes 01_tablas.sql.
-- Se ejecuta como dba, conectado a logitrack_db.
-- Opciones de psql: ver 00_crear_bd.sql
--
-- Vacia las tablas con TRUNCATE ... RESTART IDENTITY e inserta
-- datos ficticios. Se puede repetir mientras no se haya ejecutado
-- 05_programacion.sql: despues, los triggers duplicarian el
-- historial. En ese caso, empezar de nuevo desde 00_crear_bd.sql.
--
-- FORMA 1. En el propio servidor (Linux), en la carpeta de los scripts:
--   psql -h localhost -U dba -d logitrack_db -f 02_datos.sql
--
-- FORMA 2. Desde un PC con Windows, por el tunel SSH (localhost:5433),
-- en la carpeta de los scripts:
--   psql -h localhost -p 5433 -U dba -d logitrack_db -f 02_datos.sql
--
-- FORMA 3. Desde la herramienta PSQL de pgAdmin, conectada como dba
-- a logitrack_db (forma usada en este proyecto, apartado 6.7):
--   \cd 'C:/Users/beno1/Desktop/PROYECTO FINAL DB/SCRIPTS'
--   \i 02_datos.sql


-- =========================================================
-- LIMPIEZA DE DATOS
-- =========================================================
-- Se detiene en el primer error.
\set ON_ERROR_STOP on

TRUNCATE TABLE
    logitrack.incidencias,
    logitrack.ruta_envios,
    logitrack.posiciones_gps,
    logitrack.puntos_recorrido,
    logitrack.rutas,
    logitrack.historial_estados,
    logitrack.paquetes,
    logitrack.envios,
    logitrack.tarifas,
    logitrack.tipos_servicio,
    logitrack.vehiculos,
    logitrack.repartidores,
    logitrack.clientes
RESTART IDENTITY;


-- =========================================================
-- TIPOS DE SERVICIO
-- =========================================================

INSERT INTO logitrack.tipos_servicio
(codigo, nombre, plazo_horas, activo)
VALUES
('URG', 'Urgente', 24, true),
('EST', 'Estandar', 48, true),
('ECO', 'Economico', 72, true),
('PRG', 'Programado', 120, true),
('NOC', 'Nocturno', 12, false);


-- =========================================================
-- TARIFAS
-- =========================================================

INSERT INTO logitrack.tarifas
(tipo_servicio_id, peso_desde_kg, peso_hasta_kg, precio)
VALUES
(1, '0.00', '2.00', '6.90'),
(1, '2.00', '5.00', '8.50'),
(1, '5.00', '10.00', '11.90'),
(1, '10.00', '30.00', '16.50'),
(2, '0.00', '2.00', '4.50'),
(2, '2.00', '5.00', '5.90'),
(2, '5.00', '10.00', '7.90'),
(2, '10.00', '30.00', '11.50'),
(3, '0.00', '2.00', '3.50'),
(3, '2.00', '5.00', '4.50'),
(3, '5.00', '10.00', '6.20'),
(3, '10.00', '30.00', '9.50'),
(4, '0.00', '30.00', '9.90');


-- =========================================================
-- CLIENTES
-- =========================================================

INSERT INTO logitrack.clientes
(nif, nombre, tipo_cliente, telefono, email, direccion, codigo_postal, ciudad)
VALUES
('B66123456', 'TiendaNet SL', 'empresa', '931234567', 'pedidos@tiendanet.es', 'Carrer de la Riera Blanca 120', '08903', 'Hospitalet de Llobregat'),
('B66987652', 'ModaExpress SL', 'empresa', '932345678', 'logistica@modaexpress.es', 'Avinguda del Carrilet 45', '08907', 'Hospitalet de Llobregat'),
('B66451238', 'ElectroHogar Online SL', 'empresa', '933456789', 'envios@electrohogar.es', 'Carrer de Can Tries 8', '08902', 'Hospitalet de Llobregat'),
('A08345126', 'Libreria Central SA', 'empresa', '934567890', 'tienda@libreriacentral.es', 'Rambla de Just Oliveras 15', '08901', 'Hospitalet de Llobregat'),
('B66234980', 'Deportes Llobregat SL', 'empresa', '935678901', 'web@deportesllobregat.es', 'Avinguda de Cornella 77', '08940', 'Cornella de Llobregat'),
('B66782343', 'Farmacia Online Prat SL', 'empresa', '936789012', 'pedidos@farmaprat.es', 'Carrer de Ferran Puig 30', '08820', 'El Prat de Llobregat'),
('B66567819', 'Cosmetica Natural SL', 'empresa', '937890123', 'info@cosmeticanatural.es', 'Carrer de Laureano Miro 102', '08950', 'Esplugues de Llobregat'),
('B66345901', 'Juguetes Mar SL', 'empresa', '938901234', 'ventas@juguetesmar.es', 'Carrer de Sants 210', '08028', 'Barcelona'),
('B66871237', 'Informatica Rapida SL', 'empresa', '939012345', 'soporte@informaticarapida.es', 'Gran Via de les Corts Catalanes 860', '08018', 'Barcelona'),
('B66129875', 'Vinos del Penedes SL', 'empresa', '931122334', 'pedidos@vinospenedes.es', 'Carrer de Mallorca 340', '08037', 'Barcelona'),
('B66432105', 'Mascotas Felices SL', 'empresa', '932233445', 'hola@mascotasfelices.es', 'Carrer del Doctor Martinez Ferrando 12', '08904', 'Hospitalet de Llobregat'),
('B66654328', 'Papeleria Escolar SL', 'empresa', '933344556', NULL, 'Carrer de Pau Casals 5', '08905', 'Hospitalet de Llobregat'),
('45871236J', 'Ana Lopez Garcia', 'particular', '612345678', 'ana.lopez@correo.es', 'Carrer de Llobregat 33', '08904', 'Hospitalet de Llobregat'),
('38920417R', 'Pere Roca Vidal', 'particular', '623456789', NULL, 'Carrer de Sant Isidor 14', '08940', 'Cornella de Llobregat'),
('47123589Q', 'Laia Ferrer Soler', 'particular', '634567890', 'laia.ferrer@correo.es', 'Avinguda d Isabel la Catolica 50', '08901', 'Hospitalet de Llobregat'),
('X1234567L', 'Mohamed El Amrani', 'particular', '645678901', 'mohamed.amrani@correo.es', 'Carrer de Collblanc 88', '08904', 'Hospitalet de Llobregat'),
('52348716A', 'Carlos Martin Ruiz', 'particular', '656789012', NULL, 'Carrer de Joan XXIII 21', '08906', 'Hospitalet de Llobregat'),
('Y2345678Z', 'Elena Popescu', 'particular', '667890123', 'elena.popescu@correo.es', 'Carrer de Tarragona 140', '08015', 'Barcelona'),
('39876543V', 'Marc Sole Pujol', 'particular', '678901234', 'marc.sole@correo.es', 'Carrer de la Merce 7', '08820', 'El Prat de Llobregat'),
('46781234Q', 'Sara Gil Moreno', 'particular', '689012345', NULL, 'Carrer de Montserrat 19', '08950', 'Esplugues de Llobregat');


-- =========================================================
-- REPARTIDORES
-- =========================================================

INSERT INTO logitrack.repartidores
(dni, nombre, apellidos, telefono, email, fecha_alta, activo)
VALUES
('45678912S', 'Jordi', 'Puig Serra', '611223344', 'jordi.puig@logitrack.es', '2024-03-01', true),
('38456721P', 'Marta', 'Soler Vives', '622334455', 'marta.soler@logitrack.es', '2024-03-01', true),
('Z3456789D', 'Andrei', 'Ionescu', '633445566', NULL, '2024-09-15', true),
('47895632H', 'Nuria', 'Camps Ribas', '644556677', 'nuria.camps@logitrack.es', '2025-01-10', true),
('51234876F', 'David', 'Ortega Lara', '655667788', NULL, '2025-06-02', true),
('39512487M', 'Pau', 'Ferrer Mas', '666778899', 'pau.ferrer@logitrack.es', '2024-03-01', false);


-- =========================================================
-- VEHICULOS
-- =========================================================

INSERT INTO logitrack.vehiculos
(matricula, tipo_vehiculo, marca_modelo, carga_maxima_kg, activo)
VALUES
('1234LKM', 'furgoneta', 'Renault Kangoo E-Tech', '650.00', true),
('5678MNB', 'furgoneta', 'Citroen Berlingo', '800.00', true),
('2468KTV', 'furgoneta', 'Ford Transit Connect', '900.00', true),
('1357LBC', 'moto', 'Honda PCX 125', '40.00', true),
('9753MPR', 'moto', 'Yamaha NMAX 125', '40.00', true),
('4321JHG', 'bicicleta', 'Bicicleta de carga electrica', '120.00', true),
('8642HFD', 'furgoneta', 'Peugeot Partner', '750.00', false);


-- =========================================================
-- ENVIOS
-- =========================================================

INSERT INTO logitrack.envios
(codigo_seguimiento, cliente_id, tipo_servicio_id, destinatario_nombre, destinatario_telefono, destinatario_direccion, destinatario_codigo_postal, destinatario_ciudad, estado, fecha_registro, fecha_entrega, importe, observaciones)
VALUES
('08905A00001', 1, 1, 'Joan Marti', '612000101', 'Carrer de Rosello 12', '08029', 'Barcelona', 'entregado', '2026-11-08 16:10:00', '2026-11-09 10:30:00', '11.90', NULL),
('08905A00002', 1, 2, 'Rosa Vidal', '612000102', 'Avinguda de Josep Tarradellas 40', '08029', 'Barcelona', 'entregado', '2026-11-08 16:25:00', '2026-11-09 11:10:00', '4.50', NULL),
('08905A00003', 2, 2, 'Miguel Sanz', '612000103', 'Carrer de Girona 7', '08940', 'Cornella de Llobregat', 'devuelto', '2026-11-08 17:05:00', NULL, '7.90', NULL),
('08905A00004', 3, 1, 'Lucia Torres', '612000104', 'Carrer de Blas Fernandez Pinto 3', '08906', 'Hospitalet de Llobregat', 'entregado', '2026-11-08 17:40:00', '2026-11-09 12:40:00', '16.50', 'Llamar antes de subir'),
('08905A00005', 4, 3, 'Oriol Pages', '612000105', 'Carrer de Badal 55', '08014', 'Barcelona', 'entregado', '2026-11-08 18:15:00', '2026-11-09 10:15:00', '3.50', NULL),
('08905A00006', 5, 2, 'Carmen Diaz', '612000106', 'Carrer de Pujos 18', '08904', 'Hospitalet de Llobregat', 'entregado', '2026-11-08 19:00:00', '2026-11-09 12:20:00', '7.90', NULL),
('08905A00007', 6, 1, 'Hugo Navarro', '612000107', 'Avinguda del Remolar 9', '08820', 'El Prat de Llobregat', 'entregado', '2026-11-09 15:50:00', '2026-11-10 10:00:00', '6.90', 'Entregar en mano'),
('08905A00008', 7, 2, 'Irene Castro', '612000108', 'Carrer de Laureano Miro 300', '08950', 'Esplugues de Llobregat', 'incidencia', '2026-11-09 16:30:00', NULL, '4.50', NULL),
('08905A00009', 8, 3, 'Victor Prats', '612000109', 'Carrer de Sant Pius X 22', '08901', 'Hospitalet de Llobregat', 'entregado', '2026-11-09 17:10:00', '2026-11-11 11:40:00', '6.20', NULL),
('08905A00010', 9, 1, 'Alba Roig', '612000110', 'Carrer de la Creu Coberta 70', '08014', 'Barcelona', 'entregado', '2026-11-09 18:00:00', '2026-11-10 12:05:00', '8.50', NULL),
('08905A00011', 10, 2, 'Sergio Leon', '612000111', 'Carrer d Enric Prat de la Riba 140', '08901', 'Hospitalet de Llobregat', 'entregado', '2026-11-10 11:45:00', '2026-11-10 16:10:00', '11.50', 'Fragil: botellas'),
('08905A00012', 11, 3, 'Noelia Rey', '612000112', 'Carrer de Sant Feliu 4', '08940', 'Cornella de Llobregat', 'entregado', '2026-11-10 12:30:00', '2026-11-10 17:00:00', '9.50', NULL),
('08905A00013', 13, 2, 'Joan Marti', '612000101', 'Carrer de Rosello 12', '08029', 'Barcelona', 'entregado', '2026-11-10 16:05:00', '2026-11-11 10:00:00', '4.50', NULL),
('08905A00014', 14, 3, 'Lucia Torres', '612000104', 'Carrer de Blas Fernandez Pinto 3', '08906', 'Hospitalet de Llobregat', 'incidencia', '2026-11-10 16:40:00', NULL, '4.50', NULL),
('08905A00015', 1, 1, 'Oriol Pages', '612000105', 'Carrer de Badal 55', '08014', 'Barcelona', 'entregado', '2026-11-10 17:20:00', '2026-11-11 12:10:00', '8.50', NULL),
('08905A00016', 2, 2, 'Carmen Diaz', '612000106', 'Carrer de Pujos 18', '08904', 'Hospitalet de Llobregat', 'en_reparto', '2026-11-11 11:10:00', NULL, '5.90', NULL),
('08905A00017', 3, 2, 'Hugo Navarro', '612000107', 'Avinguda del Remolar 9', '08820', 'El Prat de Llobregat', 'en_reparto', '2026-11-11 12:00:00', NULL, '7.90', NULL),
('08905A00018', 15, 4, 'Irene Castro', '612000108', 'Carrer de Laureano Miro 300', '08950', 'Esplugues de Llobregat', 'registrado', '2026-11-11 16:30:00', NULL, '9.90', 'Entregar el 15/11'),
('08905A00019', 5, 1, 'Victor Prats', '612000109', 'Carrer de Sant Pius X 22', '08901', 'Hospitalet de Llobregat', 'en_reparto', '2026-11-12 08:40:00', NULL, '6.90', NULL),
('08905A00020', 12, 3, 'Alba Roig', '612000110', 'Carrer de la Creu Coberta 70', '08014', 'Barcelona', 'en_reparto', '2026-11-12 08:50:00', NULL, '9.50', NULL),
('08905A00021', 16, 2, 'Sergio Leon', '612000111', 'Carrer d Enric Prat de la Riba 140', '08901', 'Hospitalet de Llobregat', 'registrado', '2026-11-12 10:00:00', NULL, '4.50', NULL),
('08905A00022', 9, 1, 'Noelia Rey', '612000112', 'Carrer de Sant Feliu 4', '08940', 'Cornella de Llobregat', 'registrado', '2026-11-12 10:30:00', NULL, '6.90', NULL),
('08905A00023', 17, 3, 'Rosa Vidal', '612000102', 'Avinguda de Josep Tarradellas 40', '08029', 'Barcelona', 'registrado', '2026-11-12 11:20:00', NULL, '4.50', NULL),
('08905A00024', 6, 2, 'Miguel Sanz', '612000103', 'Carrer de Girona 7', '08940', 'Cornella de Llobregat', 'registrado', '2026-11-12 12:10:00', NULL, '4.50', NULL),
('08905A00025', 18, 2, 'Lucia Torres', '612000104', 'Carrer de Blas Fernandez Pinto 3', '08906', 'Hospitalet de Llobregat', 'registrado', '2026-11-12 12:45:00', NULL, '5.90', NULL);


-- =========================================================
-- PAQUETES
-- =========================================================

INSERT INTO logitrack.paquetes
(envio_id, numero_bulto, descripcion, peso_kg, fragil)
VALUES
(1, 1, 'Ropa', '4.50', false),
(1, 2, 'Calzado', '2.00', false),
(2, 1, NULL, '1.20', false),
(3, 1, 'Accesorios', '0.80', false),
(3, 2, NULL, '3.10', false),
(3, 3, NULL, '2.40', false),
(4, 1, 'Microondas', '12.00', true),
(5, 1, 'Libros', '1.50', false),
(6, 1, 'Material deportivo', '6.30', false),
(7, 1, 'Medicamentos', '0.50', true),
(8, 1, 'Perfumes', '1.80', true),
(9, 1, 'Juguetes', '3.60', false),
(9, 2, NULL, '2.20', false),
(10, 1, 'Portatil', '2.70', true),
(11, 1, 'Caja de vino', '9.00', true),
(11, 2, 'Caja de vino', '9.00', true),
(12, 1, 'Pienso', '14.50', false),
(13, 1, NULL, '1.10', false),
(14, 1, 'Ropa de segunda mano', '4.80', false),
(15, 1, 'Ropa', '3.30', false),
(16, 1, NULL, '2.60', false),
(17, 1, 'Televisor 32 pulgadas', '7.50', true),
(18, 1, 'Regalo', '5.50', false),
(19, 1, NULL, '0.90', false),
(20, 1, 'Material escolar', '8.00', false),
(20, 2, 'Material escolar', '6.00', false),
(21, 1, NULL, '2.00', false),
(22, 1, 'Disco duro', '1.40', true),
(23, 1, NULL, '3.90', false),
(24, 1, 'Medicamentos', '1.00', true),
(25, 1, 'Ropa', '4.20', false);


-- =========================================================
-- HISTORIAL DE ESTADOS
-- =========================================================

INSERT INTO logitrack.historial_estados
(envio_id, estado_anterior, estado_nuevo, fecha_hora)
VALUES
(1, NULL, 'registrado', '2026-11-08 16:10:00'),
(1, 'registrado', 'en_reparto', '2026-11-09 09:00:00'),
(1, 'en_reparto', 'entregado', '2026-11-09 10:30:00'),
(2, NULL, 'registrado', '2026-11-08 16:25:00'),
(2, 'registrado', 'en_reparto', '2026-11-09 09:00:00'),
(2, 'en_reparto', 'entregado', '2026-11-09 11:10:00'),
(3, NULL, 'registrado', '2026-11-08 17:05:00'),
(3, 'registrado', 'en_reparto', '2026-11-09 09:15:00'),
(3, 'en_reparto', 'incidencia', '2026-11-09 11:20:00'),
(3, 'incidencia', 'en_reparto', '2026-11-10 15:00:00'),
(3, 'en_reparto', 'incidencia', '2026-11-10 17:30:00'),
(3, 'incidencia', 'en_reparto', '2026-11-11 15:30:00'),
(3, 'en_reparto', 'devuelto', '2026-11-11 17:20:00'),
(4, NULL, 'registrado', '2026-11-08 17:40:00'),
(4, 'registrado', 'en_reparto', '2026-11-09 09:00:00'),
(4, 'en_reparto', 'entregado', '2026-11-09 12:40:00'),
(5, NULL, 'registrado', '2026-11-08 18:15:00'),
(5, 'registrado', 'en_reparto', '2026-11-09 09:15:00'),
(5, 'en_reparto', 'entregado', '2026-11-09 10:15:00'),
(6, NULL, 'registrado', '2026-11-08 19:00:00'),
(6, 'registrado', 'en_reparto', '2026-11-09 09:15:00'),
(6, 'en_reparto', 'entregado', '2026-11-09 12:20:00'),
(7, NULL, 'registrado', '2026-11-09 15:50:00'),
(7, 'registrado', 'en_reparto', '2026-11-10 09:00:00'),
(7, 'en_reparto', 'entregado', '2026-11-10 10:00:00'),
(8, NULL, 'registrado', '2026-11-09 16:30:00'),
(8, 'registrado', 'en_reparto', '2026-11-10 09:30:00'),
(8, 'en_reparto', 'incidencia', '2026-11-10 10:15:00'),
(9, NULL, 'registrado', '2026-11-09 17:10:00'),
(9, 'registrado', 'en_reparto', '2026-11-10 09:30:00'),
(9, 'en_reparto', 'incidencia', '2026-11-10 11:05:00'),
(9, 'incidencia', 'en_reparto', '2026-11-11 09:05:00'),
(9, 'en_reparto', 'entregado', '2026-11-11 11:40:00'),
(10, NULL, 'registrado', '2026-11-09 18:00:00'),
(10, 'registrado', 'en_reparto', '2026-11-10 09:00:00'),
(10, 'en_reparto', 'entregado', '2026-11-10 12:05:00'),
(11, NULL, 'registrado', '2026-11-10 11:45:00'),
(11, 'registrado', 'en_reparto', '2026-11-10 15:00:00'),
(11, 'en_reparto', 'entregado', '2026-11-10 16:10:00'),
(12, NULL, 'registrado', '2026-11-10 12:30:00'),
(12, 'registrado', 'en_reparto', '2026-11-10 15:00:00'),
(12, 'en_reparto', 'entregado', '2026-11-10 17:00:00'),
(13, NULL, 'registrado', '2026-11-10 16:05:00'),
(13, 'registrado', 'en_reparto', '2026-11-11 09:05:00'),
(13, 'en_reparto', 'entregado', '2026-11-11 10:00:00'),
(14, NULL, 'registrado', '2026-11-10 16:40:00'),
(14, 'registrado', 'en_reparto', '2026-11-11 09:05:00'),
(14, 'en_reparto', 'incidencia', '2026-11-11 11:30:00'),
(15, NULL, 'registrado', '2026-11-10 17:20:00'),
(15, 'registrado', 'en_reparto', '2026-11-11 09:05:00'),
(15, 'en_reparto', 'entregado', '2026-11-11 12:10:00'),
(16, NULL, 'registrado', '2026-11-11 11:10:00'),
(16, 'registrado', 'en_reparto', '2026-11-12 09:00:00'),
(17, NULL, 'registrado', '2026-11-11 12:00:00'),
(17, 'registrado', 'en_reparto', '2026-11-12 09:00:00'),
(18, NULL, 'registrado', '2026-11-11 16:30:00'),
(19, NULL, 'registrado', '2026-11-12 08:40:00'),
(19, 'registrado', 'en_reparto', '2026-11-12 09:00:00'),
(20, NULL, 'registrado', '2026-11-12 08:50:00'),
(20, 'registrado', 'en_reparto', '2026-11-12 09:20:00'),
(21, NULL, 'registrado', '2026-11-12 10:00:00'),
(22, NULL, 'registrado', '2026-11-12 10:30:00'),
(23, NULL, 'registrado', '2026-11-12 11:20:00'),
(24, NULL, 'registrado', '2026-11-12 12:10:00'),
(25, NULL, 'registrado', '2026-11-12 12:45:00');


-- =========================================================
-- RUTAS
-- =========================================================

INSERT INTO logitrack.rutas
(fecha, repartidor_id, vehiculo_id, estado_ruta, hora_salida, hora_llegada)
VALUES
('2026-11-09', 1, 1, 'finalizada', '09:00', '14:10'),
('2026-11-09', 2, 2, 'finalizada', '09:15', '13:50'),
('2026-11-10', 1, 1, 'finalizada', '09:00', '14:30'),
('2026-11-10', 3, 4, 'finalizada', '09:30', '13:20'),
('2026-11-10', 4, 3, 'finalizada', '15:00', '19:10'),
('2026-11-11', 2, 2, 'finalizada', '09:05', '14:00'),
('2026-11-11', 5, 6, 'finalizada', '15:30', '18:45'),
('2026-11-12', 1, 1, 'en_curso', '09:00', NULL),
('2026-11-12', 4, 3, 'en_curso', '09:20', NULL),
('2026-11-13', 2, 2, 'planificada', NULL, NULL);


-- =========================================================
-- RUTA_ENVIOS
-- =========================================================

INSERT INTO logitrack.ruta_envios
(ruta_id, envio_id, orden_entrega)
VALUES
(1, 1, 1),
(1, 2, 2),
(1, 4, 3),
(2, 3, 1),
(2, 5, 2),
(2, 6, 3),
(3, 7, 1),
(3, 10, 2),
(4, 8, 1),
(4, 9, 2),
(5, 11, 1),
(5, 12, 2),
(5, 3, 3),
(6, 13, 1),
(6, 14, 2),
(6, 15, 3),
(6, 9, 4),
(7, 3, 1),
(8, 16, 1),
(8, 17, 2),
(8, 19, 3),
(9, 20, 1),
(10, 14, 1);


-- =========================================================
-- INCIDENCIAS
-- =========================================================

INSERT INTO logitrack.incidencias
(envio_id, ruta_id, tipo_incidencia, descripcion, fecha_hora, fecha_resolucion)
VALUES
(3, 2, 'ausente', 'Nadie en el domicilio', '2026-11-09 11:20:00', '2026-11-10 17:30:00'),
(9, 4, 'direccion_erronea', 'Falta el numero de piso', '2026-11-10 11:05:00', '2026-11-11 11:40:00'),
(3, 5, 'ausente', 'Segundo intento sin exito', '2026-11-10 17:30:00', '2026-11-11 17:20:00'),
(3, 7, 'rechazado', 'El destinatario rechaza el paquete', '2026-11-11 17:20:00', '2026-11-11 18:45:00'),
(8, 4, 'deteriorado', 'Caja golpeada durante el reparto', '2026-11-10 10:15:00', NULL),
(14, 6, 'ausente', 'Nadie en el domicilio', '2026-11-11 11:30:00', NULL),
(21, NULL, 'otro', 'Embalaje insuficiente detectado en la recepcion', '2026-11-12 10:20:00', '2026-11-12 10:50:00');



-- =========================================================
-- PUNTOS_RECORRIDO, POSICIONES_GPS Y STAGING
-- No se cargan aqui:
-- - staging_puntos_recorrido: \copy de puntos_recorrido.csv (13.2)
-- - puntos_recorrido: importar_puntos_recorrido, 05_programacion.sql (8.5)
-- - posiciones_gps: simulacion GPS con systemd (8.6.1)
-- =========================================================

/*
-- =========================================================
-- COMPROBACION DE DATOS
-- =========================================================

SELECT * FROM logitrack.tipos_servicio;

SELECT * FROM logitrack.tarifas;

SELECT * FROM logitrack.clientes;

SELECT * FROM logitrack.repartidores;

SELECT * FROM logitrack.vehiculos;

SELECT * FROM logitrack.envios;

SELECT * FROM logitrack.paquetes;

SELECT * FROM logitrack.historial_estados;

SELECT * FROM logitrack.rutas;

SELECT * FROM logitrack.ruta_envios;

SELECT * FROM logitrack.incidencias;


-- =========================================================
-- COMPROBACION DE RESTRICCION
-- DATO INCORRECTO: PESO SUPERIOR A 30 KG
-- DEBE SER RECHAZADO
-- =========================================================

INSERT INTO logitrack.paquetes
(envio_id, numero_bulto, descripcion, peso_kg, fragil)
VALUES
(1, 3, 'Paquete demasiado pesado', 35.00, false);

*/
