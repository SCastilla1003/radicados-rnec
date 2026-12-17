# Plan 1 — Núcleo del programa de correspondencia: plan de implementación

> **Para agentes:** SUB-SKILL REQUERIDA: usar superpowers:subagent-driven-development o superpowers:executing-plans para implementar este plan tarea por tarea. Los pasos usan casillas (`- [ ]`) para el seguimiento.

**Objetivo:** un programa Flutter para Windows en el que el Secretario inicia sesión, radica solicitudes con su PDF, las ve en una bandeja con semáforo, agrega notas a la bitácora y cierra el caso con entrega en físico, todo sobre MySQL.

**Arquitectura:** Flutter de escritorio conectado directamente a MySQL 8.4. Hay tres capas en `app/lib`:
- `dominio/`: reglas puras sin base de datos (días hábiles, semáforo, radicados, modelos);
- `datos/` y `repositorios/`: SQL;
- `servicios/` (casos de uso con transacciones) y `ui/` (pantallas con `provider`).

Las reglas de inmutabilidad se aplican dos veces: en los servicios y en triggers de MySQL.

**Tecnología:** Flutter 3.50 / Dart 3.14 (Windows), MySQL 8.4 LTS, `mysql_client_plus` (librería alternativa: `mysql_dart`), `provider`, `pdfrx`, `file_selector`, `bcrypt`, `crypto`, `intl`.

**Diseño:** `docs/diseno/2026-12-16-control-correspondencia-diseno.md`. Quien ejecute debe leer el diseño y este plan.

## Hoja de ruta de la fase 1

El diseño cubre cuatro partes que se pueden probar por separado. Cada una tiene su propio plan, que se escribe cuando termine el anterior:

1. **Este plan: el núcleo.** Radicar, bandeja, detalle con bitácora y cierre con entrega en físico.
2. **Impresión y correo.**
   - Rótulo y constancia, y rótulo del radicado de salida.
   - Configuración SMTP con correo de prueba.
   - Acuse automático con reenvío.
   - Cierre por correo.
   - Plantillas de los correos.
3. **Administración.**
   - Usuarios y tipos de solicitud.
   - Días no hábiles y configuración.
   - Corregir datos y reabrir casos, usando `@permitir_cambio_cerrado` y reiniciándola siempre en la misma conexión.
   - Registro de actividad.
   - Versión mínima del programa.
4. **Instalador Inno Setup con MySQL incluido.**
   - Credenciales protegidas con DPAPI, que reemplazan el `conexion.json` en texto plano de este plan.
   - Usuario de MySQL con permisos limitados. Las migraciones necesitan crear triggers, así que las debe ejecutar `root` o un usuario con el privilegio `TRIGGER`; esto se define en ese plan.
   - Copias de seguridad.
   - Actualización y desinstalación.

## Restricciones globales

- Solo Windows 10/11 de 64 bits. Flutter 3.50.x y Dart 3.14.x.
- MySQL 8.4 LTS, InnoDB, `utf8mb4` con `utf8mb4_0900_ai_ci`.
- Formato de radicados: `RAD-AAAA-NNNN` y `SAL-AAAA-NNNN`, con un consecutivo por año y por tipo y mínimo 4 dígitos (`RAD-2026-12345` es válido).
- PDF: extensión `.pdf` (sin distinguir mayúsculas), tamaño máximo de 10 485 760 bytes y contenido que empieza por `%PDF-`.
- Plazo: N días hábiles contados desde el día hábil siguiente a la radicación. No son hábiles los sábados, los domingos, los festivos de Colombia y los registros de `dias_no_habiles`.
- Semáforo de casos no cerrados: rojo si la fecha de hoy es posterior a la fecha límite; amarillo si quedan 2 días hábiles o menos (incluye "vence hoy"); verde en otro caso. Los casos cerrados van en gris. El color siempre va acompañado de una etiqueta de texto.
- Las fechas y horas de registro las da MySQL (`NOW()`), no el reloj del PC.
- Los textos de la interfaz van en español de Colombia. Fechas en formato `dd/MM/yyyy` y horas en `h:mm a`, con locale `es_CO`.
- Roles: `SECRETARIO` y `ADMIN`. En este plan los dos pueden radicar, ver y cerrar.
- `seguimientos`, `actividad` y `documentos` solo admiten inserción. Una solicitud `CERRADO` no se modifica. Ninguna solicitud se borra.
- Contraseñas con `bcrypt`. Tras 5 intentos fallidos, la cuenta queda bloqueada 15 minutos.
- Las consultas de la bandeja nunca leen `documentos.contenido`.
- No depende de internet.
- Las pruebas de integración se ejecutan en serie: `flutter test --concurrency=1 test/integracion`. Usan `app/test/conexion_test.json`, que no se sube a Git.
- Los commits van a nombre de Santiago Castilla, sin línea de coautor.

## Puntos a vigilar en la revisión

1. **Nombres y asuntos con tildes, ñ o emojis** (`Peña Núñez 😀`): se guardan y se leen idénticos. Prueba en la Tarea 6.
2. **Un archivo `.pdf` que no es PDF, o un archivo de 0 bytes**: se rechaza con un mensaje claro y no se radica nada. Prueba en la Tarea 3 (validación) y en la Tarea 6.
3. **Un fallo a mitad de la radicación** (por ejemplo, un tipo de solicitud inexistente): no queda un caso a medias ni se gasta el consecutivo. Prueba en la Tarea 6.
4. **El primer radicado de un año nuevo**: arranca en `0001` sin tocar el año anterior. Prueba en la Tarea 4.
5. **Búsquedas con `%`, `_`, `\` o comillas**: se buscan literalmente y no rompen la consulta. Prueba en la Tarea 7.

---

### Tarea 0: Preparar el equipo (la hace el usuario, con guía)

**Archivos:** `.gitignore` (raíz)

- [ ] **Paso 1:** abrir el Visual Studio Installer, modificar Visual Studio Community 2022 y marcar la carga de trabajo **"Desarrollo para el escritorio con C++"**, con *C++ CMake tools for Windows* y *Windows 10/11 SDK*.
  Verificar: `flutter doctor` muestra `[√] Visual Studio`.
- [ ] **Paso 2:** instalar **MySQL 8.4 LTS Community** (MySQL Installer, solo "Server only"), con el puerto 3306 y una contraseña de `root` que el usuario guarda.
  Verificar: `mysql -u root -p -e "SELECT VERSION();"` muestra `8.4.x`.
- [ ] **Paso 3:** crear el usuario de desarrollo con permisos para crear y borrar bases de datos de prueba:
  ```sql
  CREATE USER 'corr_dev'@'localhost' IDENTIFIED BY '<contraseña elegida>';
  GRANT ALL PRIVILEGES ON *.* TO 'corr_dev'@'localhost';
  SET PERSIST log_bin_trust_function_creators = 1;
  ```
- [ ] **Paso 4:** en la raíz `APP RNEC`, ejecutar `git init` y crear un `.gitignore` con:
  ```
  app/test/conexion_test.json
  conexion.json
  ```
- [ ] **Paso 5:** hacer commit de `docs/` y `.gitignore`: `git add -- docs .gitignore` y `git commit -m "Diseño y plan 1"`.

### Tarea 1: Proyecto Flutter y conexión a MySQL (incluye la prueba de la librería)

**Archivos:**
- Crear: `app/` (con `flutter create --platforms=windows --org co.gov.registraduria --project-name correspondencia app`)
- Crear: `app/lib/datos/conexion.dart`, `app/lib/datos/base_datos.dart`
- Crear: `app/test/integracion/apoyo_bd.dart`, `app/test/integracion/conexion_test.dart`, `app/test/conexion_test.json.ejemplo`

**Interfaces:**
- Produce:
  - `class ConfigConexion { final String host; final int puerto; final String usuario; final String contrasena; final String baseDatos; factory ConfigConexion.desdeJson(Map<String, dynamic> j); static Future<ConfigConexion> desdeArchivo(String ruta); }`
    - Claves del JSON: `host`, `puerto`, `usuario`, `contrasena`, `baseDatos`.
  - `const rutaConexionPorDefecto = r'C:\ProgramData\CorrespondenciaRNEC\conexion.json'`. La variable de entorno `CORR_CONEXION` la reemplaza.
  - `abstract class Ejecutor { Future<List<Map<String, dynamic>>> consultar(String sql, [Map<String, dynamic>? p]); Future<int> ejecutar(String sql, [Map<String, dynamic>? p]); }`
    - Los parámetros con nombre van como `:nombre`. `ejecutar` devuelve las filas afectadas.
    - Las columnas `BLOB` se leen como `Uint8List`, las `DATETIME` y `DATE` como `DateTime` y las `INT` como `int`.
  - `class BaseDatos implements Ejecutor { static Future<BaseDatos> abrir(ConfigConexion c, {int maxConexiones = 5}); Future<T> transaccion<T>(Future<T> Function(Ejecutor tx) fn); Future<void> cerrar(); }`
    - `transaccion` usa una sola conexión. Si `fn` lanza una excepción, hace rollback y la vuelve a lanzar.
  - En las pruebas: `Future<BaseDatos> abrirBdLimpia()`. Lee `test/conexion_test.json`, ejecuta `DROP DATABASE IF EXISTS` y `CREATE DATABASE` sobre la base indicada (por convención `correspondencia_test`) y devuelve la conexión.

- [ ] **Paso 1:** crear el proyecto y agregar las dependencias:
  ```
  flutter pub add mysql_client_plus provider pdfrx file_selector bcrypt crypto intl
  ```
- [ ] **Paso 2:** escribir `conexion_test.dart` con tres pruebas que fallan:
  ```dart
  test('ida y vuelta de 10 MB binarios', () async {
    final bd = await abrirBdLimpia();
    await bd.ejecutar('CREATE TABLE p (id INT PRIMARY KEY, datos LONGBLOB)');
    final datos = Uint8List.fromList(List.generate(10 * 1024 * 1024, (i) => i % 256));
    await bd.ejecutar('INSERT INTO p VALUES (:id, :datos)', {'id': 1, 'datos': datos});
    final filas = await bd.consultar('SELECT datos FROM p WHERE id = 1');
    expect(filas.single['datos'], datos);
  });
  test('texto utf8mb4 intacto', () async { /* guardar y leer 'Peña Núñez 😀' en VARCHAR → igual */ });
  test('transacción con error no deja cambios', () async {
    // dentro de transaccion: INSERT y luego throw StateError → expect(throwsStateError); COUNT(*) == 0
  });
  ```
- [ ] **Paso 3:** ejecutar `flutter test test/integracion/conexion_test.dart`. Resultado esperado: FALLA porque `abrirBdLimpia` no existe.
- [ ] **Paso 4:** implementar `ConfigConexion`, `Ejecutor` y `BaseDatos` sobre `MySQLConnectionPool` de `mysql_client_plus`.
  - Para los parámetros binarios usar sentencias preparadas (`prepare`/`execute`). Para los demás, `execute` con parámetros.
  - Convertir los tipos al leer según el tipo de columna.
  - **Si la ida y vuelta de 10 MB o la autenticación `caching_sha2_password` fallan con `mysql_client_plus`, cambiar a `mysql_dart` y dejar anotado el motivo en el mensaje del commit.**
- [ ] **Paso 5:** ejecutar las pruebas del Paso 3. Resultado esperado: las 3 PASAN.
- [ ] **Paso 6:** ajustar `windows/runner/main.cpp` con un tamaño inicial de `1280 x 800` y el título `"Control de Correspondencia"`.
- [ ] **Paso 7:** commit: `git commit -m "Proyecto Flutter y conexión a MySQL"`.

### Tarea 2: Esquema, migraciones y triggers de inmutabilidad

**Archivos:**
- Crear: `app/lib/datos/sql/m001_esquema_inicial.dart` (una constante `String` con el SQL)
- Crear: `app/lib/datos/migraciones.dart`
- Crear: `app/test/integracion/migraciones_test.dart`
- Modificar: `app/test/integracion/apoyo_bd.dart`, para agregar `bdDePruebaMigrada()`

**Interfaces:**
- Consume: `BaseDatos` y `Ejecutor` (Tarea 1).
- Produce:
  - `Future<int> aplicarMigraciones(BaseDatos bd)`. Devuelve la versión del esquema después de aplicar.
    - Las sentencias de cada migración están separadas por una línea `-- @@` y se ejecutan una por una (los triggers no admiten `DELIMITER`).
    - La versión se guarda en `configuracion('version_esquema')`. Si la tabla no existe, la versión es 0.
  - `Future<BaseDatos> bdDePruebaMigrada()`, que llama a `abrirBdLimpia()` y luego a `aplicarMigraciones`.

- [ ] **Paso 1:** escribir las pruebas (`migraciones_test.dart`):
  - `aplicarMigraciones` devuelve `1`. Si se ejecuta una segunda vez, devuelve `1` sin errores.
  - `SELECT nombre, plazo_dias_habiles FROM tipos_solicitud ORDER BY id` es exactamente: Petición general 15, Petición de documentos o información 10, Consulta 30, Queja 15, Reclamo 15, Sugerencia 15, Denuncia 15, Otro 15.
  - Con un usuario, una solicitud `EN_TRAMITE` y un seguimiento insertados directamente:
    - `UPDATE seguimientos ...` y `DELETE FROM seguimientos ...` lanzan un error con el texto `La bitácora no se puede modificar`;
    - lo mismo pasa con `documentos` (`Los documentos no se pueden modificar`) y con `actividad`;
    - `DELETE FROM solicitudes` lanza el error `Las solicitudes no se pueden borrar`;
    - tras `UPDATE solicitudes SET estado='CERRADO'`, otro `UPDATE` lanza el error `El caso está cerrado y no se puede modificar`;
    - el mismo `UPDATE`, ejecutado en una transacción después de `SET @permitir_cambio_cerrado = 1`, sí se aplica;
    - un `INSERT` de un seguimiento con `accion='NOTA'` sobre la solicitud cerrada lanza el error `El caso está cerrado`.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/migraciones_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** escribir `m001_esquema_inicial.dart` con las tablas de la sección 8 del diseño, usando estos tipos:
  - `usuarios`:
    - `usuario` es `VARCHAR(40) UNIQUE` y `hash_contrasena` es `VARCHAR(100)`;
    - `rol ENUM('SECRETARIO','ADMIN')`;
    - `intentos_fallidos INT DEFAULT 0` y `bloqueado_hasta DATETIME NULL`.
  - `tipos_solicitud`: `nombre` es `VARCHAR(80) UNIQUE`.
  - `dias_no_habiles`: `fecha DATE PRIMARY KEY`.
  - `consecutivos`: `anio SMALLINT` y `tipo ENUM('RAD','SAL')`, con `ultimo INT` y `PRIMARY KEY(anio, tipo)`.
  - `solicitudes`:
    - `radicado_entrada VARCHAR(20) UNIQUE NOT NULL` y `radicado_salida VARCHAR(20) UNIQUE NULL`;
    - `remitente_nombre VARCHAR(150)` y `asunto VARCHAR(500)`;
    - `medio_ingreso ENUM('FISICO','CORREO','WEB','PRESENCIAL')`;
    - `estado ENUM('EN_TRAMITE','CERRADO') DEFAULT 'EN_TRAMITE'`;
    - `medio_entrega ENUM('CORREO','FISICO') NULL`;
    - `fecha_limite DATE`;
    - `folios INT NULL` y `anexos VARCHAR(255) NULL`;
    - índices `(estado, fecha_limite)` y `(fecha_ingreso)`.
  - `documentos`:
    - `clase ENUM('ENTRADA','RESPUESTA','RECIBIDO_FISICO')`;
    - `sha256 CHAR(64)`, `contenido LONGBLOB NOT NULL` y `version INT DEFAULT 1`.
  - `seguimientos`:
    - `accion ENUM('RADICACION','ENVIO_ACUSE','NOTA','CORRECCION','ENVIO_CORREO','CIERRE','REAPERTURA')`;
    - `comentario TEXT` e índice `(solicitud_id, fecha_hora)`.
  - `actividad`: `usuario_id NULL`, `evento VARCHAR(40)`, `detalle VARCHAR(500)` y `equipo VARCHAR(100)`.
  - `configuracion`: `clave VARCHAR(60) PRIMARY KEY` y `valor TEXT`.
  - Las fechas de registro usan `DEFAULT CURRENT_TIMESTAMP`. Todas las claves foráneas son explícitas.
  - Triggers: todos usan `SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '<texto del Paso 1>'`. Son `BEFORE UPDATE` y `BEFORE DELETE` en `seguimientos`, `actividad` y `documentos`; `BEFORE DELETE` en `solicitudes`; y además:
    ```sql
    -- solicitudes BEFORE UPDATE
    IF OLD.estado = 'CERRADO' AND COALESCE(@permitir_cambio_cerrado, 0) <> 1 THEN SIGNAL ... ; END IF;
    -- seguimientos BEFORE INSERT
    IF NEW.accion = 'NOTA' AND (SELECT estado FROM solicitudes WHERE id = NEW.solicitud_id) = 'CERRADO' THEN SIGNAL ... ; END IF;
    ```
  - Datos iniciales: los 8 tipos del Paso 1 y `configuracion('version_esquema','1')`.
- [ ] **Paso 4:** implementar `aplicarMigraciones`.
- [ ] **Paso 5:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 6:** commit: `git commit -m "Esquema inicial, migraciones y triggers de inmutabilidad"`.

### Tarea 3: Dominio puro: días hábiles, semáforo, radicados, modelos y validación de PDF

**Archivos:**
- Crear en `app/lib/dominio/`: `dias_habiles.dart`, `semaforo.dart`, `radicado.dart`, `modelos.dart`, `validacion_pdf.dart`
- Crear en `app/test/dominio/`: `dias_habiles_test.dart`, `semaforo_test.dart`, `radicado_test.dart`, `validacion_pdf_test.dart`

**Interfaces:**
- Produce:
  - `DateTime domingoDePascua(int anio)` (algoritmo gregoriano anónimo).
  - `Set<DateTime> festivosColombia(int anio)`: fechas a medianoche, hora local.
  - `class CalendarioHabil { CalendarioHabil({Set<DateTime> diasNoHabilesExtra = const {}}); bool esHabil(DateTime d); DateTime sumarDiasHabiles(DateTime desde, int n); int diasHabilesRestantes(DateTime hoy, DateTime limite); }`
    - Trabaja con fechas sin hora.
    - `sumarDiasHabiles` empieza a contar en el día siguiente a `desde`.
    - `diasHabilesRestantes` cuenta los días hábiles `d` con `hoy < d <= limite`. Devuelve `-1` si `hoy > limite`.
  - `enum ColorSemaforo { verde, amarillo, rojo, gris }` con `String get etiqueta`: `A tiempo`, `Por vencer`, `Vencido`, `Cerrado`.
  - `ColorSemaforo calcularSemaforo({required DateTime hoy, required DateTime fechaLimite, required bool cerrado, required CalendarioHabil calendario})`.
  - `String formatearRadicado(String prefijo, int anio, int numero)`.
  - `String? validarPdf(String nombreArchivo, Uint8List bytes)`. Devuelve `null` si es válido o el mensaje de error.
  - `modelos.dart`:
    - Enums con `String get bd` y `static X desdeBd(String)`:
      - `Rol {secretario, admin}`
      - `EstadoSolicitud {enTramite, cerrado}`
      - `MedioIngreso {fisico, correo, web, presencial}`, con `etiqueta`: Físico, Correo, Web, Presencial
      - `MedioEntrega {correo, fisico}`
      - `ClaseDocumento {entrada, respuesta, recibidoFisico}`
      - `AccionSeguimiento {radicacion, envioAcuse, nota, correccion, envioCorreo, cierre, reapertura}`
    - Clases inmutables:
      - `Usuario {int id; String nombre; String usuario; Rol rol; bool activo}`
      - `TipoSolicitud {int id; String nombre; int plazoDiasHabiles}`
      - `Solicitud`: todos los campos de `solicitudes` más `String tipoNombre`
      - `ResumenSolicitud {int id; String radicadoEntrada; DateTime fechaIngreso; String remitenteNombre; String asunto; String tipoNombre; DateTime fechaLimite; EstadoSolicitud estado; String? radicadoSalida}`
      - `DocumentoInfo {int id; ClaseDocumento clase; String nombreArchivo; int tamanoBytes; String sha256; int version; DateTime subidoEn}`
      - `Seguimiento {int id; AccionSeguimiento accion; String comentario; String usuarioNombre; DateTime fechaHora}`
    - `class ErrorValidacion implements Exception { final String mensaje; }`

- [ ] **Paso 1:** escribir las pruebas:
  ```dart
  DateTime d(int a, int m, int x) => DateTime(a, m, x);
  test('Pascua', () { expect(domingoDePascua(2026), d(2026,4,5)); expect(domingoDePascua(2027), d(2027,3,28)); });
  test('festivos 2026', () => expect(festivosColombia(2026), {
    d(2026,1,1), d(2026,1,12), d(2026,3,23), d(2026,4,2), d(2026,4,3), d(2026,5,1),
    d(2026,5,18), d(2026,6,8), d(2026,6,15), d(2026,6,29), d(2026,7,20), d(2026,8,7),
    d(2026,8,17), d(2026,10,12), d(2026,11,2), d(2026,11,16), d(2026,12,8), d(2026,12,25)}));
  test('15 hábiles desde 17/12/2026 10:30 cruzan Navidad, Año Nuevo y Reyes',
    () => expect(CalendarioHabil().sumarDiasHabiles(DateTime(2026,12,17,10,30), 15), d(2027,1,12)));
  test('radicado en sábado festivo', () => expect(CalendarioHabil().sumarDiasHabiles(d(2026,8,15), 1), d(2026,8,18)));
  test('día no hábil extra', () => expect(
    CalendarioHabil(diasNoHabilesExtra: {d(2026,12,18)}).sumarDiasHabiles(d(2026,12,17), 1), d(2026,12,21)));
  test('restantes', () { final c = CalendarioHabil(); final l = d(2027,1,12);
    expect(c.diasHabilesRestantes(d(2027,1,6), l), 3); expect(c.diasHabilesRestantes(d(2027,1,7), l), 2);
    expect(c.diasHabilesRestantes(d(2027,1,12), l), 0); expect(c.diasHabilesRestantes(d(2027,1,13), l), -1); });
  // semaforo_test.dart, con límite 12/01/2027:
  // hoy 06/01 → verde; 07/01 → amarillo; 12/01 17:59 → amarillo; 13/01 → rojo; 13/01 con cerrado → gris
  // radicado_test.dart:
  // ('RAD',2026,1) → 'RAD-2026-0001'; ('SAL',2027,42) → 'SAL-2027-0042'; ('RAD',2026,12345) → 'RAD-2026-12345'
  // validacion_pdf_test.dart (pdf = '%PDF-1.7\n' + 100 espacios):
  // ('solicitud.PDF', pdf) → null; ('foto.jpg', pdf) → 'El archivo debe ser PDF.';
  // ('falso.pdf', 'hola') → 'El archivo no es un PDF válido.'; ('vacio.pdf', 0 bytes) → 'El archivo no es un PDF válido.';
  // 10 485 761 bytes que empiezan por %PDF- → 'El PDF supera 10 MB.'; 10 485 760 bytes → null
  ```
- [ ] **Paso 2:** ejecutar `flutter test test/dominio`. Resultado esperado: FALLA porque no existe el código.
- [ ] **Paso 3:** implementar los cinco archivos.
  - Para las fechas que se trasladan al lunes (Ley Emiliani): si la fecha no cae en lunes, se mueve al lunes siguiente. Esto aplica a 6 ene, 19 mar, 29 jun, 15 ago, 12 oct, 1 nov y 11 nov, y a Pascua +43, +64 y +71.
  - Jueves Santo (Pascua −3) y Viernes Santo (Pascua −2) no se trasladan.
- [ ] **Paso 4:** ejecutar `flutter test test/dominio`. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Dominio: días hábiles, semáforo, radicados, modelos y validación de PDF"`.

### Tarea 4: Consecutivos sin repetición

**Archivos:**
- Crear: `app/lib/repositorios/consecutivos_repo.dart`
- Crear: `app/test/integracion/consecutivos_test.dart`

**Interfaces:**
- Consume: `Ejecutor`, `bdDePruebaMigrada()`.
- Produce: `Future<int> siguienteConsecutivo(Ejecutor tx, String tipo, int anio)`. Se llama siempre dentro de una transacción. `tipo` es `'RAD'` o `'SAL'`.

- [ ] **Paso 1:** escribir las pruebas:
  - Llamadas en secuencia: `RAD 2026` da 1 y luego 2; `SAL 2026` da 1; `RAD 2027` da 1. Esta última es el punto 4 de la revisión.
  - 20 transacciones simultáneas de `RAD 2026` (con `Future.wait`) dan exactamente `{1..20}`.
  - Una transacción que toma un número y luego lanza una excepción no lo gasta: la siguiente llamada da 1.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/consecutivos_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar con una sola sentencia atómica y luego leer el valor en la misma conexión:
  ```sql
  INSERT INTO consecutivos (anio, tipo, ultimo) VALUES (:anio, :tipo, LAST_INSERT_ID(1))
  ON DUPLICATE KEY UPDATE ultimo = LAST_INSERT_ID(ultimo + 1);
  SELECT LAST_INSERT_ID() AS n;
  ```
- [ ] **Paso 4:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Consecutivos atómicos por año y tipo"`.

### Tarea 5: Usuarios e inicio de sesión

**Archivos:**
- Crear: `app/lib/repositorios/usuarios_repo.dart`, `app/lib/repositorios/actividad_repo.dart`
- Crear: `app/lib/servicios/auth_servicio.dart`
- Crear: `app/test/integracion/auth_test.dart`

**Interfaces:**
- Consume: `BaseDatos`, `Usuario`, `Rol`, `ErrorValidacion`.
- Produce:
  - `UsuariosRepo(Ejecutor e)` con:
    - `Future<int> insertar({required String nombre, required String usuario, required String hashContrasena, required Rol rol})`
    - `Future<bool> existeAdmin()`
  - `Future<void> registrarActividad(Ejecutor e, {int? usuarioId, required String evento, String detalle = '', required String equipo})`
  - `sealed class ResultadoLogin`, con `LoginExitoso(Usuario usuario)` y `LoginFallido(String mensaje)`.
  - `AuthServicio(BaseDatos bd)` con:
    - `Future<bool> existeAdmin()`
    - `Future<Usuario> crearAdminInicial({required String nombre, required String usuario, required String contrasena})`
    - `Future<ResultadoLogin> iniciarSesion(String usuario, String contrasena, {required String equipo})`
    - `static String hashear(String contrasena)`
  - Mensajes exactos:
    - `Usuario o contraseña incorrectos.`
    - `Cuenta bloqueada por 15 minutos por intentos fallidos.`
    - `La contraseña debe tener al menos 8 caracteres.`
    - `Ya existe un administrador.`

- [ ] **Paso 1:** escribir las pruebas:
  - `crearAdminInicial` funciona una vez. La segunda vez lanza `ErrorValidacion('Ya existe un administrador.')`. Con una contraseña de 7 caracteres lanza el error de longitud.
  - El hash guardado es distinto de la contraseña y empieza por `$2`.
  - Un inicio de sesión correcto devuelve `LoginExitoso` con `rol == Rol.admin`, actualiza `ultimo_ingreso` y deja `intentos_fallidos = 0`.
  - Una contraseña incorrecta o un usuario inexistente devuelven `LoginFallido('Usuario o contraseña incorrectos.')`. Un usuario con `activo = 0` y contraseña correcta devuelve el mismo mensaje.
  - Después de 5 intentos fallidos, el sexto intento con la contraseña **correcta** devuelve el mensaje de cuenta bloqueada. Tras `UPDATE usuarios SET bloqueado_hasta = NOW() - INTERVAL 1 MINUTE`, el inicio de sesión correcto funciona y los intentos vuelven a 0.
  - `actividad` registra `LOGIN` en los éxitos y `LOGIN_FALLIDO` en los fallos, siempre con `equipo`.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/auth_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar. Usar `bcrypt` con costo 10. Al llegar al quinto fallo, poner `bloqueado_hasta = NOW() + INTERVAL 15 MINUTE`. La comparación de tiempos se hace con `NOW()` de MySQL.
- [ ] **Paso 4:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Usuarios, inicio de sesión y bloqueo por intentos"`.

### Tarea 6: Radicación

**Archivos:**
- Crear: `app/lib/repositorios/tipos_repo.dart`, `app/lib/repositorios/calendario_repo.dart`
- Crear: `app/lib/servicios/radicacion_servicio.dart`
- Crear: `app/test/integracion/radicacion_test.dart`

**Interfaces:**
- Consume: `siguienteConsecutivo`, `formatearRadicado`, `CalendarioHabil`, `validarPdf`, los modelos y `UsuariosRepo.insertar` (para crear el usuario de prueba).
- Produce:
  - `Future<List<TipoSolicitud>> tiposActivos(Ejecutor e)`
  - `Future<CalendarioHabil> cargarCalendario(Ejecutor e)`, que lee `dias_no_habiles`.
  - `class DatosRadicacion { String remitenteNombre; String? remitenteCorreo; String? remitenteTelefono; MedioIngreso medioIngreso; int tipoSolicitudId; String asunto; int plazoDiasHabiles; int? folios; String? anexos; String nombreArchivoPdf; Uint8List bytesPdf; }`
  - `RadicacionServicio(BaseDatos bd)` con `Future<Solicitud> radicar(DatosRadicacion d, Usuario quien)`.
  - `String? validarDatosRadicacion(DatosRadicacion d)`. Devuelve el primer error, en este orden:
    1. `Escriba el nombre del remitente.`
    2. `El correo no es válido.`
    3. `Escriba el asunto.`
    4. `El plazo debe estar entre 1 y 90 días hábiles.`
    5. `Los folios deben ser 1 o más.`
    6. El error de `validarPdf`.

- [ ] **Paso 1:** escribir las pruebas:
  - Radicar con datos válidos devuelve `radicadoEntrada == 'RAD-<año de NOW()>-0001'` y estado `enTramite`. Además, `fechaLimite == calendario.sumarDiasHabiles(fechaIngreso, plazo)`.
  - El documento `ENTRADA` guardado tiene `sha256` igual al de los bytes y `contenido` idéntico.
  - Hay exactamente 1 seguimiento `RADICACION`, con el comentario `Radicado por <nombre del usuario>`.
  - El remitente `Peña Núñez 😀` y el asunto `Solicitud de copia — registro civil` se leen idénticos (punto 1 de la revisión).
  - Con un PDF falso: `ErrorValidacion('El archivo no es un PDF válido.')` y 0 filas en `solicitudes` (punto 2 de la revisión).
  - Con `tipoSolicitudId: 9999` lanza una excepción. Después hay 0 filas en `solicitudes` y en `documentos`, y la siguiente radicación válida obtiene `...-0001` (punto 3 de la revisión).
  - Con un remitente de solo espacios: `ErrorValidacion('Escriba el nombre del remitente.')`.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/radicacion_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar `radicar`. Primero valida, y luego, dentro de una sola transacción:
  1. `SELECT NOW()`;
  2. `cargarCalendario`;
  3. `siguienteConsecutivo('RAD', año)`;
  4. INSERT en `solicitudes` (con los textos sin espacios al inicio ni al final);
  5. INSERT en `documentos` (`ENTRADA`, `version` 1, `sha256` de `package:crypto`);
  6. INSERT en `seguimientos`.

  La expresión regular del correo es `^[^@\s]+@[^@\s]+\.[^@\s]+$`.
- [ ] **Paso 4:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Servicio de radicación transaccional"`.

### Tarea 7: Bandeja, detalle y notas

**Archivos:**
- Crear: `app/lib/repositorios/solicitudes_repo.dart`
- Crear: `app/lib/servicios/bandeja_servicio.dart`
- Crear: `app/test/integracion/bandeja_test.dart`

**Interfaces:**
- Consume: `RadicacionServicio.radicar` (para preparar las pruebas), `calcularSemaforo` y `cargarCalendario`.
- Produce:
  - `class FiltroBandeja { String? texto; DateTime? desde; DateTime? hasta; int? tipoId; }`
  - `enum FiltroRapido { todos, enTramite, porVencer, vencidos, cerrados }`
  - `class ItemBandeja { ResumenSolicitud resumen; ColorSemaforo semaforo; }`
  - `class Bandeja { List<ItemBandeja> items; int porVencer; int vencidas; }`
    - `porVencer` y `vencidas` cuentan siempre sobre todos los casos en trámite, sin importar el filtro.
  - `SolicitudesRepo(Ejecutor e)` con:
    - `Future<List<ResumenSolicitud>> listar(FiltroBandeja f)`: no selecciona `contenido`. Ordena primero los casos en trámite por `fecha_limite` ascendente y después los cerrados por `fecha_cierre` descendente.
    - `Future<Solicitud> obtener(int id)`
    - `Future<List<Seguimiento>> seguimientos(int solicitudId)`: ordenados por `fecha_hora` y luego `id`.
    - `Future<List<DocumentoInfo>> documentos(int solicitudId)`
    - `Future<Uint8List> contenidoDocumento(int documentoId)`
  - `BandejaServicio(BaseDatos bd)` con:
    - `Future<Bandeja> cargar(FiltroRapido rapido, FiltroBandeja f, {DateTime? hoy})`: si `hoy` es nulo, se usa `NOW()` de MySQL.
    - `Future<void> agregarNota(int solicitudId, String texto, Usuario quien)`, con estos errores:
      - `Escriba la nota.`
      - `La nota no puede superar 2000 caracteres.`
      - `El caso está cerrado.`

- [ ] **Paso 1:** escribir las pruebas. Se preparan 4 radicaciones y luego se fijan sus `fecha_limite` con `UPDATE`, usando `hoy = 07/01/2027` y el mismo calendario de la Tarea 3: A el 06/01 (vencida), B el 12/01 (por vencer), C el 20/01 (a tiempo) y D cerrada directamente con `UPDATE estado='CERRADO', fecha_cierre=NOW()`.
  - `cargar(todos)` devuelve 4 elementos, con `porVencer == 1` y `vencidas == 1`.
  - `porVencer` devuelve `[B]`, `vencidos` devuelve `[A]`, `enTramite` devuelve `[A, B, C]` en ese orden y `cerrados` devuelve `[D]` con semáforo gris.
  - Buscar por texto encuentra coincidencias en el radicado, el remitente y el asunto.
  - Un asunto `Descuento 50% en copias` se encuentra con `50%`. La búsqueda `50_` no lo encuentra. Buscar `'` y `\` devuelve una lista vacía sin error (punto 5 de la revisión).
  - El filtro `desde`/`hasta` usa `fecha_ingreso`, con los dos extremos incluidos.
  - `agregarNota` crea un seguimiento `NOTA`. Con texto vacío, con 2001 caracteres o sobre el caso D, lanza el `ErrorValidacion` correspondiente.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/bandeja_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar.
  - Escapar `\`, `%` y `_` en el texto de búsqueda y usar `LIKE :t ESCAPE '\\'` sobre `radicado_entrada`, `radicado_salida`, `remitente_nombre` y `asunto`.
  - El filtro rápido se aplica en Dart, después de calcular el semáforo.
- [ ] **Paso 4:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Bandeja con semáforo, búsqueda, detalle y notas"`.

### Tarea 8: Responder y cerrar (entrega en físico)

**Archivos:**
- Crear: `app/lib/servicios/cierre_servicio.dart`
- Crear: `app/test/integracion/cierre_test.dart`

**Interfaces:**
- Consume: `siguienteConsecutivo`, `formatearRadicado`, `validarPdf` y `BandejaServicio.agregarNota` (para las pruebas).
- Produce: `CierreServicio(BaseDatos bd)` con `Future<String> cerrarEntregaFisica({required int solicitudId, required String nombrePdfRespuesta, required Uint8List bytesRespuesta, required String nombrePdfRecibido, required Uint8List bytesRecibido, required Usuario quien})`. Devuelve el radicado de salida.
  - Error si el caso ya está cerrado: `El caso ya está cerrado.`
  - El cierre por correo se agrega en el Plan 2.

- [ ] **Paso 1:** escribir las pruebas:
  - Cerrar devuelve `SAL-<año>-0001`. Después, la solicitud queda en `CERRADO`, con `medio_entrega = 'FISICO'`, `fecha_cierre` y `cerrado_por` no nulos y `radicado_salida` igual al devuelto.
  - Se guardan 2 documentos nuevos, uno `RESPUESTA` y otro `RECIBIDO_FISICO`.
  - Hay un seguimiento `CIERRE` con el comentario `Cerrado con radicado de salida SAL-<año>-0001. Entregado en físico.`
  - Cerrar otra vez lanza `ErrorValidacion('El caso ya está cerrado.')`. `agregarNota` sobre ese caso lanza `ErrorValidacion('El caso está cerrado.')`.
  - Con un PDF de respuesta inválido lanza el error de `validarPdf` y el caso sigue `EN_TRAMITE`.
  - Dos cierres simultáneos del mismo caso: uno tiene éxito y el otro lanza `ErrorValidacion`. `consecutivos(SAL, año).ultimo == 1`.
- [ ] **Paso 2:** ejecutar `flutter test --concurrency=1 test/integracion/cierre_test.dart`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar. Primero valida los PDF, y luego, dentro de una transacción:
  1. `SELECT estado ... FOR UPDATE` sobre la solicitud;
  2. si ya está cerrada, lanzar el error;
  3. `SELECT NOW()`;
  4. tomar el consecutivo `SAL`;
  5. hacer los INSERT de los dos documentos;
  6. hacer el UPDATE de la solicitud;
  7. hacer el INSERT del seguimiento.
- [ ] **Paso 4:** ejecutar las pruebas. Resultado esperado: PASAN.
- [ ] **Paso 5:** commit: `git commit -m "Cierre con radicado de salida y entrega en físico"`.

### Tarea 9: Arranque, tema e inicio de sesión (interfaz)

**Archivos:**
- Crear:
  - `app/lib/main.dart` (reemplaza el de ejemplo)
  - `app/lib/app.dart`
  - `app/lib/ui/tema.dart`
  - `app/lib/ui/sesion.dart`
  - `app/lib/ui/formato.dart`
  - `app/lib/ui/pantallas/error_conexion_pantalla.dart`
  - `app/lib/ui/pantallas/crear_admin_pantalla.dart`
  - `app/lib/ui/pantallas/login_pantalla.dart`
  - `app/lib/ui/widgets/semaforo_etiqueta.dart`
- Crear: `app/test/ui/semaforo_etiqueta_test.dart`, `app/test/ui/formato_test.dart`

**Interfaces:**
- Consume: `ConfigConexion`, `BaseDatos`, `aplicarMigraciones`, `AuthServicio` y `ColorSemaforo`.
- Produce:
  - `class Sesion extends ChangeNotifier { Usuario? usuario; void iniciar(Usuario u); void cerrar(); }`
  - `String fmtFecha(DateTime d)` devuelve `dd/MM/yyyy`; `String fmtFechaHora(DateTime d)` devuelve `dd/MM/yyyy h:mm a`, con locale `es_CO`.
  - `ThemeData temaInstitucional()`, con las constantes `ColoresInstitucionales.primario`, `.secundario`, `.fondo` y `.texto`.
    - Valores provisionales: `primario #1F3A68`, `secundario #C8A200`, `fondo #F5F6F8`, `texto #1C1C1C`. Se reemplazan por la paleta oficial que entregue el usuario.
    - Colores del semáforo: verde `#2E7D32`, amarillo `#F9A825`, rojo `#C62828`, gris `#9E9E9E`.
  - `SemaforoEtiqueta(ColorSemaforo c)`: un punto de color con la etiqueta de texto al lado.
  - Los servicios (`BaseDatos`, `AuthServicio`, `RadicacionServicio`, `BandejaServicio`, `CierreServicio`) se entregan con `Provider` en la raíz.

- [ ] **Paso 1:** escribir las pruebas de widget y de formato:
  - `SemaforoEtiqueta(ColorSemaforo.amarillo)` muestra el texto `Por vencer`.
  - `fmtFecha(DateTime(2027,1,12)) == '12/01/2027'`.
  - `fmtFechaHora(DateTime(2026,12,17,10,30))` contiene `17/12/2026` y `10:30`.
- [ ] **Paso 2:** ejecutar `flutter test test/ui`. Resultado esperado: FALLA.
- [ ] **Paso 3:** implementar el arranque, en este orden:
  1. `initializeDateFormatting('es_CO')`;
  2. leer la ruta de `CORR_CONEXION`, o usar `rutaConexionPorDefecto`;
  3. `BaseDatos.abrir`;
  4. `aplicarMigraciones`;
  5. si no existe un admin, ir a `CrearAdminPantalla` (nombre, usuario, contraseña y confirmación); si existe, ir a `LoginPantalla`.

  Cualquier excepción del arranque muestra `ErrorConexionPantalla` con el texto `No se pudo conectar con la base de datos. Verifique que el servicio de MySQL esté iniciado.` y el botón **Reintentar**. El equipo se identifica con `Platform.localHostname`.
- [ ] **Paso 4:** ejecutar `flutter test test/ui`. Resultado esperado: PASAN.
- [ ] **Paso 5:** verificación manual con `flutter run -d windows`:
  - con un `conexion.json` válido, el programa pide crear el admin y luego permite entrar;
  - con MySQL detenido (`net stop MySQL84`), aparece la pantalla de error; **Reintentar** funciona tras `net start MySQL84`.
- [ ] **Paso 6:** commit: `git commit -m "Arranque, tema institucional e inicio de sesión"`.

### Tarea 10: Pantalla Bandeja

**Archivos:**
- Crear: `app/lib/ui/pantallas/bandeja_pantalla.dart`

**Interfaces:**
- Consume: `BandejaServicio.cargar`, `SemaforoEtiqueta`, `fmtFecha`, `Sesion` y `registrarActividad` (Tarea 5, para `LOGOUT`).
- Produce: `BandejaPantalla()`, que es la pantalla de inicio tras iniciar sesión. Navega a `RadicarPantalla` (Tarea 11) y a `DetallePantalla(solicitudId)` (Tarea 12).

- [ ] **Paso 1:** implementar la pantalla:
  - Barra superior con el nombre del usuario y **Cerrar sesión**. Al cerrar sesión se registra el evento `LOGOUT` en `actividad`.
  - Aviso `N por vencer · M vencidas`. Se oculta si los dos valores son 0.
  - Filtros rápidos como `SegmentedButton`: **Todos | En trámite | Por vencer | Vencidos | Cerrados**. Al abrir está seleccionado **En trámite**.
  - Campo de búsqueda, que filtra al presionar Enter o 300 ms después de dejar de escribir.
  - Botón **Filtros** para elegir el rango de fechas y el tipo.
  - Tabla con las columnas: semáforo, N.º radicado, fecha de ingreso, remitente, asunto (una línea con puntos suspensivos), tipo, fecha límite y estado. Un clic en una fila abre el detalle.
  - Botón principal **+ Nueva radicación**.
  - Sin resultados, mostrar `No hay solicitudes con este filtro.` y el botón **Limpiar filtros**.
  - La bandeja se recarga al volver de las otras pantallas.
- [ ] **Paso 2:** verificación manual con `flutter run -d windows`, con datos radicados por las pruebas de las tareas anteriores o radicados a mano después de la Tarea 11. Revisar los filtros, la búsqueda, el aviso y que la fila amarilla diga "Por vencer".
- [ ] **Paso 3:** commit: `git commit -m "Pantalla de bandeja"`.

### Tarea 11: Pantalla Radicar

**Archivos:**
- Crear: `app/lib/ui/pantallas/radicar_pantalla.dart`, `app/lib/ui/widgets/selector_pdf.dart`

**Interfaces:**
- Consume: `tiposActivos`, `cargarCalendario`, `RadicacionServicio.radicar`, `validarDatosRadicacion` y `validarPdf`.
- Produce: `SelectorPdf({required void Function(String nombre, Uint8List bytes) alElegir})`. Usa `file_selector` con un filtro `.pdf`, muestra el nombre y el tamaño del archivo y permite una vista previa. La Tarea 12 lo reutiliza.

- [ ] **Paso 1:** implementar el formulario:
  - Campos con etiqueta visible: Remitente\*, Correo, Teléfono, Medio de ingreso\*, Tipo de solicitud\*, Asunto\*, Plazo (días hábiles)\*, Folios, Anexos, PDF de la solicitud\*.
  - Al elegir el tipo se llena el plazo. Debajo del plazo se muestra `Fecha límite: dd/MM/yyyy`, que se recalcula al cambiar el plazo.
  - Cada campo se valida al salir de él, usando los mensajes de `validarDatosRadicacion`.
  - **Radicar** queda deshabilitado mientras se guarda.
  - Al terminar se muestra el diálogo `Radicado RAD-…` con la fecha y hora y el botón **Ver caso**. La impresión del rótulo se agrega en el Plan 2.
  - Un `ErrorValidacion` se muestra junto al campo o en un aviso. Cualquier otra excepción muestra `No se pudo radicar. Intente de nuevo; si continúa, avise al administrador.`
- [ ] **Paso 2:** verificación manual:
  - radicar un caso con un PDF real y comprobar que aparece en la bandeja;
  - intentar con un `.jpg` renombrado a `.pdf` y comprobar que se rechaza;
  - un remitente con tilde y ñ se guarda bien.
- [ ] **Paso 3:** commit: `git commit -m "Pantalla de radicación"`.

### Tarea 12: Pantallas Detalle y Responder y cerrar

**Archivos:**
- Crear:
  - `app/lib/ui/pantallas/detalle_pantalla.dart`
  - `app/lib/ui/pantallas/cerrar_pantalla.dart`
  - `app/lib/ui/widgets/visor_pdf.dart`
  - `app/lib/ui/widgets/linea_tiempo.dart`

**Interfaces:**
- Consume: los métodos de `SolicitudesRepo`, `BandejaServicio.agregarNota`, `CierreServicio.cerrarEntregaFisica` y `SelectorPdf`.
- Produce: `DetallePantalla(int solicitudId)` y `CerrarPantalla(int solicitudId)`.

- [ ] **Paso 1:** implementar `DetallePantalla`:
  - Encabezado con el radicado, el semáforo, el estado y, si existe, el radicado de salida.
  - Datos del remitente y del caso.
  - Pestañas o lista de documentos. `VisorPdf` usa `PdfViewer.data` de `pdfrx` y carga el contenido solo al seleccionar el documento. El botón **Guardar copia** usa `getSaveLocation`.
  - `LineaTiempo` muestra cada seguimiento con la fecha y hora, el usuario, la acción y el comentario.
  - Cuadro **Agregar nota** y botón **Responder y cerrar**. Los dos se ocultan si el caso está cerrado y en su lugar aparece `Caso cerrado el dd/MM/yyyy h:mm a — no admite cambios.`
- [ ] **Paso 2:** implementar `CerrarPantalla`:
  - `SelectorPdf` para el **PDF de respuesta**\*.
  - Forma de entrega: en este plan solo está activa **Entregado en físico**; **Correo** aparece deshabilitada con la nota `Disponible próximamente`.
  - `SelectorPdf` para el **PDF de recibido firmado**\*.
  - Botón **Cerrar caso**, con la confirmación `Al cerrar, el caso no se podrá modificar. ¿Cerrar el caso RAD-…?`.
  - Al terminar se muestra `Caso cerrado con radicado de salida SAL-…` y se vuelve al detalle.
- [ ] **Paso 3:** verificación manual del ciclo completo:
  1. radicar;
  2. agregar 2 notas;
  3. ver el PDF;
  4. cerrar;
  5. comprobar que el detalle queda bloqueado y que la bitácora muestra Radicación, Nota, Nota y Cierre en orden;
  6. comprobar que en la bandeja el caso aparece en **Cerrados**, en gris.
- [ ] **Paso 4:** commit: `git commit -m "Detalle del caso, visor PDF, bitácora y cierre"`.

### Tarea 13: Verificación final del Plan 1

- [ ] **Paso 1:** ejecutar `flutter test test/dominio test/ui` y `flutter test --concurrency=1 test/integracion`. Resultado esperado: todas las pruebas pasan.
- [ ] **Paso 2:** ejecutar `flutter analyze`. Resultado esperado: `No issues found!`.
- [ ] **Paso 3:** ejecutar `flutter build windows --release`. Resultado esperado: se genera `build\windows\x64\runner\Release\correspondencia.exe`. Abrirlo con `CORR_CONEXION` apuntando al `conexion.json` de desarrollo y repetir el ciclo de la Tarea 12, Paso 3.
- [ ] **Paso 4:** commit si hubo ajustes: `git commit -m "Plan 1 verificado"`.
