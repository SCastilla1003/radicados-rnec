# Control de Correspondencia y Solicitudes — Documento de diseño

Fecha: 2026-12-16 · Estado: aprobado por el usuario (2026-12-17)

## 1. Qué es y para qué

Un programa de escritorio para Windows con el que el **Secretario** de una oficina de la Registraduría lleva el control de las solicitudes que llegan (PQRSD y demás correspondencia). El programa cubre el ciclo completo:

**radicar → gestionar con bitácora → responder → cerrar**

Cada etapa queda respaldada por su PDF y por un registro con fecha y hora.

El objetivo es que nada se pierda ni se venza sin que se note:
- cada solicitud tiene un número único;
- su plazo se cuenta en días hábiles;
- un semáforo muestra qué urge;
- el historial no se puede alterar.

Debe verse limpio, con los colores institucionales, y permitir cerrar un caso en pocos clics.

### Quién lo usa

| Rol | Quién | Qué puede hacer |
|---|---|---|
| **Secretario** | La persona que maneja la correspondencia. Pueden existir varias cuentas, por ejemplo para un reemplazo en vacaciones; cada persona usa la suya. | Radicar, ver los PDF, escribir notas en la bitácora, responder y cerrar. No accede a la configuración. |
| **Admin** | El dueño del proyecto (soporte y verificación). | Todo lo del Secretario, más: gestionar usuarios, tipos de solicitud y plazos, días no hábiles y la configuración de correo y respaldos; corregir datos de un caso y reabrir un caso cerrado, siempre con un motivo obligatorio que queda en la bitácora; consultar el registro de actividad. |

Nadie más ve las solicitudes. El Secretario **responde él mismo**: no hay asignación ni reasignación a otros funcionarios o áreas.

## 2. Objetivos, no-objetivos y anti-objetivos

**Objetivos (fase 1)**
- Radicado de entrada único y automático (`RAD-AAAA-NNNN`), con fecha y hora del sistema.
- Impresión del rótulo de radicación (para pegar en el documento físico) y de la constancia para el ciudadano.
- Acuse de radicación automático por correo al ciudadano, si dejó correo.
- PDF de entrada obligatorio y visible dentro del programa.
- Fecha límite calculada en días hábiles de Colombia según el tipo de solicitud.
- Semáforo y aviso al abrir el programa ("3 por vencer · 1 vencida").
- Bitácora con fecha y hora, que solo admite agregar registros (no se edita ni se borra).
- Respuesta con radicado de salida único (`SAL-AAAA-NNNN`) vinculado al de entrada, con su PDF obligatorio.
- Envío opcional de la respuesta al correo del ciudadano desde el correo institucional, o la marca "Entregado en físico" con el PDF de recibido.
- Caso cerrado y bloqueado; solo el Admin puede reabrirlo, con motivo.
- Buscador y filtros.
- Instalación de un solo paso con Inno Setup, MySQL incluido.
- Copia de seguridad automática diaria.

**No-objetivos (quedan para una fase 2)**
- Portal de consulta para el ciudadano.
- Firma electrónica o digital.
- OCR y búsqueda dentro del texto de los PDF.
- Tablero de estadísticas.
- Asignación a otras áreas o funcionarios.
- Uso por internet o en la nube.

**Anti-objetivos (fallaría aunque funcione)**
- Pantallas saturadas o flujos largos para tareas diarias.
- Cualquier forma de alterar el historial de un caso sin dejar traza.
- Que dependa de internet para trabajar. Solo el envío de correos la necesita.
- Perder información porque el PC se dañó y no había copia.

## 3. Restricciones

- **Ejecución local.** Todo corre en la red de la oficina, sin nube. Las solicitudes contienen datos personales de ciudadanos (Ley 1581 de 2012) y son documentos de archivo (Ley 594 de 2000).
- **Tecnología elegida por el usuario.** Programa en **Flutter (Windows)**, base de datos **MySQL** e instalador **Inno Setup**.
- **Un solo instalador (opción B).** El instalador trae MySQL adentro, lo configura como servicio de Windows, crea la base de datos e instala el programa.
- **PDF.** Solo se acepta `.pdf`, de 10 MB como máximo por archivo.
- **Plataforma.** Windows 10/11 de 64 bits.

## 4. Enfoques considerados

**Plataforma**

| Enfoque | Compromiso | Decisión |
|---|---|---|
| Aplicación web (Django + PostgreSQL) | Facilita el portal ciudadano, pero no es instalable con Inno Setup. | Descartado por el usuario: quiere un programa instalable. |
| Escritorio con Python + PySide6 o C# WPF | Opciones sólidas, pero cuesta más lograr una interfaz moderna. | Descartado. |
| **Escritorio con Flutter + MySQL local** | Interfaz moderna y fácil de adaptar a los colores institucionales. Los festivos se calculan con código propio. | **Elegido por el usuario.** |
| Nube gratis (Supabase) | No requiere servidor, pero pone datos de ciudadanos en una cuenta personal fuera del país y con límites. | Descartado por el usuario: prefiere local. |

**Base de datos:** se consideró PostgreSQL. El usuario eligió **MySQL**. Para Flutter existen librerías activas (`mysql_client_plus`, `mysql_dart`).

**Instalación**
- **A. MySQL a mano + instalador solo del programa.** Más simple de mantener. No elegida.
- **B. Todo en un instalador.** Instalación de un paso; instalador de unos 300 MB, con más puntos de falla y actualizaciones que exigen más cuidado. **Elegida por el usuario.**

**Almacenamiento de los PDF:** se guardan **dentro de MySQL**, en una tabla aparte. Ventajas frente a una carpeta compartida:
- nadie puede borrarlos ni cambiarlos desde el Explorador de Windows;
- una sola copia de seguridad cubre todo.

## 5. Arquitectura

```
PC DEL SECRETARIO (instalación "completa")
├─ Programa Flutter (Correspondencia.exe)
├─ MySQL 8.4 LTS como servicio de Windows (escucha solo en este PC por defecto)
│   └─ Base de datos: casos, bitácora, usuarios, PDF, configuración
└─ Tarea programada diaria: copia de seguridad (mysqldump) a la carpeta configurada

PC DEL ADMIN (opcional, instalación "solo programa")
└─ Programa Flutter → se conecta por la red al MySQL del PC del Secretario
```

- El programa se conecta directamente a MySQL. No hay un servidor intermedio, porque son uno o dos usuarios en una red interna.
- El Admin también puede trabajar en el mismo PC del Secretario con su propia cuenta.

## 6. Pantallas

1. **Inicio de sesión.** Usuario y contraseña del programa.
2. **Bandeja (inicio)**
   - Columnas: semáforo, N.º de radicado, fecha de ingreso, remitente, asunto, tipo, fecha límite y estado.
   - Filtros rápidos: Todos | En trámite | Por vencer | Vencidos | Cerrados.
   - Una barra de búsqueda (radicado, remitente o palabra del asunto) y búsqueda avanzada por rango de fechas, tipo y estado.
   - Aviso arriba: "N por vencer · M vencidas".
   - Botón destacado: **+ Nueva radicación**.
3. **Radicar**
   - Automático: número de radicado y fecha y hora, que se asignan al guardar.
   - Campos:
     - remitente: nombre (obligatorio), correo y teléfono;
     - medio de ingreso: Físico, Correo, Web o Presencial;
     - tipo de solicitud;
     - asunto;
     - folios (número de hojas) y anexos (descripción breve), opcionales.
   - La fecha límite se muestra calculada según el tipo; el Secretario puede ajustar el plazo en días hábiles.
   - Adjuntar el PDF es obligatorio y tiene vista previa.
   - Al guardar, el programa ofrece **Imprimir rótulo** y **Imprimir constancia** (ver sección 7, Impresión). Los dos se pueden reimprimir después desde el detalle del caso.
4. **Detalle del caso**
   - Datos del caso y semáforo.
   - Visor del PDF de entrada (también se puede abrir o guardar una copia).
   - Línea de tiempo de la bitácora y un cuadro para agregar notas.
   - Botón **Responder y cerrar**.
5. **Responder y cerrar**
   - Se sube el PDF de respuesta (obligatorio).
   - Se elige la forma de entrega:
     - **Correo:** se envía el PDF al correo del remitente desde el correo institucional;
     - **Físico:** se adjunta el PDF de la firma de recibido.
   - Al confirmar: se genera `SAL-AAAA-NNNN`, el caso queda **Cerrado** con fecha y hora de cierre y se bloquea.
6. **Administración** (solo Admin)
   - Usuarios: crear, desactivar y restablecer contraseñas.
   - Tipos de solicitud y su plazo.
   - Días no hábiles adicionales.
   - Correo (SMTP).
   - Carpeta de copias de seguridad.
   - Registro de actividad.

En el detalle de un caso, el Admin ve además **Corregir datos** y **Reabrir caso**.

## 7. Reglas del negocio

**Radicados**
- Hay un consecutivo por año y por tipo (RAD y SAL), que se reinicia cada 1 de enero: `RAD-2026-0001`.
- El número tiene mínimo 4 dígitos y crece si pasa de 9999.
- Se asigna dentro de una transacción, con bloqueo de la fila del consecutivo, para que nunca se repita.
- El radicado de salida se genera solo al cerrar.

**Plazos**
- La fecha límite resulta de sumar N días hábiles contados desde el día hábil siguiente a la radicación.
- No son hábiles: los sábados, los domingos, los festivos de Colombia y los días no hábiles que agregue el Admin.
- Festivos de Colombia, calculados por código para cualquier año:
  - **Fijos:** 1 ene, 1 may, 20 jul, 7 ago, 8 dic, 25 dic.
  - **Se trasladan al lunes siguiente (Ley Emiliani):** 6 ene, 19 mar, 29 jun, 15 ago, 12 oct, 1 nov, 11 nov.
  - **Según la Pascua:** Jueves Santo (−3), Viernes Santo (−2) y, ya en lunes, Ascensión (+43), Corpus Christi (+64) y Sagrado Corazón (+71).

**Tipos de solicitud iniciales** (editables por el Admin). Los plazos siguen la Ley 1755 de 2015 y deben confirmarse con la entidad:

| Tipo | Plazo (días hábiles) |
|---|---|
| Petición general | 15 |
| Petición de documentos o información | 10 |
| Consulta | 30 |
| Queja | 15 |
| Reclamo | 15 |
| Sugerencia | 15 |
| Denuncia | 15 |
| Otro | 15 |

**Semáforo** (casos no cerrados)

| Color | Condición |
|---|---|
| Verde | Faltan más de 2 días hábiles |
| Amarillo | Faltan entre 0 y 2 días hábiles (incluye "vence hoy") |
| Rojo | Pasó la fecha límite |

Los casos cerrados se muestran en gris e indican si se cerraron a tiempo o fuera de plazo.

**Estados:** `En trámite` → `Cerrado`. Cuando el Admin reabre un caso, vuelve a `En trámite` y conserva su radicado de salida anterior en la bitácora.

**Inmutabilidad**
- La bitácora solo admite agregar registros. Esto lo garantizan también la base de datos y los permisos del usuario de MySQL del programa, no solo la interfaz.
- Un caso `Cerrado` no se puede modificar. La única excepción es la reapertura o corrección del Admin, que exige motivo y queda en la bitácora.
- Los PDF no se reemplazan ni se borran. Una corrección agrega una nueva versión y conserva la anterior.

**Registro automático en la bitácora:** radicación, notas, correcciones (qué campo cambió, valor anterior y nuevo), envío de correo (resultado), cierre y reapertura. Cada registro lleva usuario, fecha y hora.

**Registro de actividad:** inicios de sesión exitosos y fallidos, cierres de sesión y cambios de configuración y de usuarios, con el equipo desde donde se hicieron.

**Impresión**
- **Rótulo de radicación:** nombre de la entidad y la oficina, número de radicado, fecha y hora, folios, anexos y un código de barras (Code 128) con el radicado. Se pega en el documento físico.
- **Constancia para el ciudadano:** los mismos datos, más el remitente, el asunto, el tipo y la fecha límite de respuesta.
- Cuando la respuesta se entrega en físico, también se imprime un rótulo del radicado de salida (`SAL-…`).
- Los dos se generan como PDF y se imprimen con el diálogo de impresión de Windows. Así funcionan con cualquier impresora que tenga controlador de Windows: la normal de oficina o una de stickers o etiquetas.
- El Admin configura el tamaño del rótulo (por defecto, 10 × 5 cm) y el de la constancia (por defecto, media carta) y el nombre de la oficina que se imprime.

**Correo**
- El destinatario es el correo que dejó el remitente, sea Gmail, Outlook o cualquier otro. Eso no cambia nada en el programa.
- El programa no puede enviar correos por sí solo: los proveedores como Gmail y Outlook rechazan o mandan a spam lo que no sale de un servidor de correo reconocido. Por eso necesita una cuenta. Debe ser **una cuenta de la oficina, no de una persona**; idealmente un buzón institucional del tipo `correspondencia.oficina@…`, que TI puede crear. El Secretario nunca ve la contraseña de esa cuenta.
- Lo que importa es la **cuenta de la oficina que envía**. Se configura por SMTP (servidor, puerto, usuario y contraseña) en Administración, con un botón **Enviar correo de prueba**.
  - Gmail funciona con una contraseña de aplicación.
  - Outlook / Microsoft 365 funciona si la entidad tiene habilitado el envío SMTP autenticado (SMTP AUTH). Si TI lo tiene bloqueado, hará falta conectarse por Microsoft Graph, pero eso queda fuera de la fase 1.
- **Acuse de radicación:** al guardar una radicación con correo del remitente, el programa envía automáticamente un correo con el número de radicado, la fecha y hora y la fecha estimada de respuesta, y adjunta la constancia en PDF. Si el envío falla, **la radicación sí queda guardada**. Se registra el fallo en la bitácora, se avisa al Secretario y el detalle del caso muestra el botón **Reenviar acuse**.
- El Admin puede editar el texto del acuse y el de la respuesta. Son plantillas con campos que se llenan solos: nombre, radicado, fechas y asunto.
- Si falla el envío de la respuesta, el caso **no** se cierra. Se muestra el error y el Secretario puede reintentar o cambiar a "Entregado en físico".
- Sin internet, todo lo demás funciona.

**Contraseñas:** se guardan con hash (bcrypt o Argon2). Tras 5 intentos fallidos, la cuenta se bloquea 15 minutos.

## 8. Datos (MySQL 8.4 LTS, InnoDB, utf8mb4)

| Tabla | Campos principales |
|---|---|
| `usuarios` | id, nombre, usuario (único), hash_contrasena, rol (SECRETARIO / ADMIN), activo, creado_en, ultimo_ingreso, intentos_fallidos, bloqueado_hasta |
| `tipos_solicitud` | id, nombre, plazo_dias_habiles, activo |
| `dias_no_habiles` | fecha, descripcion (adicionales a los festivos calculados) |
| `consecutivos` | anio, tipo (RAD / SAL), ultimo — PK (anio, tipo) |
| `solicitudes` | id, radicado_entrada (único), fecha_ingreso, remitente_nombre, remitente_correo, remitente_telefono, medio_ingreso, folios, anexos, tipo_solicitud_id, asunto, plazo_dias_habiles, fecha_limite, estado, radicado_salida (único, nulo), medio_entrega (CORREO / FISICO, nulo), fecha_cierre, creado_por, cerrado_por |
| `documentos` | id, solicitud_id, clase (ENTRADA / RESPUESTA / RECIBIDO_FISICO), nombre_archivo, tamano_bytes, sha256, contenido (LONGBLOB), version, subido_por, subido_en |
| `seguimientos` | id, solicitud_id, usuario_id, accion (RADICACION / ENVIO_ACUSE / NOTA / CORRECCION / ENVIO_CORREO / CIERRE / REAPERTURA), comentario, fecha_hora — solo inserción |
| `actividad` | id, usuario_id (nulo si el inicio de sesión falla), evento, detalle, equipo, fecha_hora — solo inserción |
| `configuracion` | clave, valor (SMTP, plantillas de correo de acuse y de respuesta, nombre de la oficina, tamaños del rótulo y la constancia, carpeta de respaldo, días de retención, versión mínima del programa, versión del esquema) |

Las consultas de la bandeja **nunca** leen la columna `contenido`. Los PDF se cargan solo al abrirlos.

## 9. Instalador (Inno Setup, opción B)

**Contenido del instalador**
- El programa Flutter compilado en Release.
- MySQL 8.4 LTS Community Server (ZIP sin instalador).
- Microsoft Visual C++ Redistributable 2015–2022 x64, necesario para MySQL y Flutter.
- Script SQL del esquema.

**Tipos de instalación**
1. **Completa (PC del Secretario)**: MySQL más el programa.
2. **Solo programa (otro PC)**: pide la IP del PC del Secretario.

**Pasos de la instalación completa**
1. Instalar el VC++ Redistributable si falta.
2. Extraer MySQL en `{commonpf}\CorrespondenciaRNEC\mysql`. Los datos van en `{commonappdata}\CorrespondenciaRNEC\datos`.
3. Escribir `my.ini` con: puerto 3306, `bind-address=127.0.0.1` (salvo la opción de acceso remoto), utf8mb4 y `max_allowed_packet` de al menos 32M.
4. Ejecutar `mysqld --initialize`, registrar el servicio de Windows `CorrespondenciaMySQL` (inicio automático) e iniciarlo.
5. Generar una contraseña aleatoria para `root` y otra para el usuario del programa, que solo recibe los permisos que necesita: sin `DROP`, y sin `UPDATE` ni `DELETE` sobre `seguimientos` y `actividad`.
6. Crear la base de datos y las tablas, y cargar los tipos de solicitud iniciales.
7. Crear la tarea programada diaria de copia de seguridad.
8. Casilla opcional **"Permitir conexión desde otro PC (Admin)"**: cambia `bind-address` y abre el puerto 3306 en el firewall solo para la red local.
9. Al final, mostrar **una vez** la contraseña de `root` para que el Admin la guarde, con la opción de guardarla en un archivo que el Admin elija.

**Credenciales**
- Las credenciales de MySQL que usa el programa se guardan cifradas con DPAPI de Windows (ámbito del equipo). Nunca van en texto plano.

**Primer arranque**
- Si no existe ningún usuario Admin, el programa pide crear la contraseña del Admin.
- Luego, el Admin crea las cuentas de Secretario.

**Actualizaciones**
- El mismo instalador detecta una instalación existente y la actualiza.
- **Nunca** reinicializa ni borra la carpeta de datos.
- Los cambios de esquema los aplica el programa al arrancar, con migraciones numeradas y la versión registrada en `configuracion`.
- Si la versión del programa es menor que la mínima registrada, el programa avisa y no deja trabajar.

**Desinstalación**
- Quita el programa.
- Los datos solo se borran si el usuario lo confirma explícitamente. Por defecto se conservan.

**Copias de seguridad**
- `mysqldump` diario (incluye los PDF), comprimido, en la carpeta configurada (otro disco, USB o carpeta de red).
- Se conservan las últimas 30 copias.
- El Admin puede lanzar una copia manual y restaurar desde una copia siguiendo una guía documentada.

**Licencia:** MySQL Community es GPL. El uso interno en la entidad no constituye distribución a terceros. Si algún día el programa se entrega fuera de la entidad, hay que revisar la licencia.

## 10. Lo que queda a criterio del constructor

- La librería MySQL para Dart. Las candidatas son `mysql_client_plus` y `mysql_dart`; se elige tras una prueba de conexión con MySQL 8.4 y `caching_sha2_password`.
- Las librerías de generación e impresión de PDF (p. ej. `pdf` + `printing`), de visor de PDF (p. ej. `pdfrx`), de selector de archivos, de envío de correo SMTP (p. ej. `mailer`), de hash de contraseñas y de manejo de estado.
- La estructura interna del proyecto Flutter, siguiendo una arquitectura por capas: interfaz, lógica y datos.
- El mecanismo exacto en la base de datos para garantizar la inmutabilidad (triggers, permisos o ambos).
- La paleta de colores exacta: se aplicará la paleta institucional que entregue el usuario. El logo solo se usa con autorización para uso interno.
- El detalle del script de Inno Setup (Pascal Script frente a entradas `[Run]`).

## 11. Decisiones tomadas por el diseñador (pendientes de confirmar por el usuario)

- El semáforo se pone amarillo cuando faltan 2 días hábiles o menos.
- Los plazos iniciales siguen la Ley 1755 de 2015 y la entidad debe confirmarlos.
- El plazo se cuenta desde el día hábil siguiente a la radicación.
- La cuenta se bloquea 15 minutos tras 5 intentos fallidos.
- Se conservan las últimas 30 copias de seguridad.
- Si una corrección cambia un PDF, la versión anterior se conserva.
- Si el correo de respuesta falla, el caso no se cierra. Si falla el acuse, la radicación sí se guarda y se puede reenviar.
- El acuse lleva la constancia en PDF adjunta.
- Los PDF se guardan en MySQL, no en una carpeta.
- Se permiten varias cuentas de Secretario.
- Los campos "folios" y "anexos" son opcionales.
- El rótulo lleva código de barras.
- El rótulo y la constancia se imprimen por el diálogo de Windows, con tamaño configurable.
