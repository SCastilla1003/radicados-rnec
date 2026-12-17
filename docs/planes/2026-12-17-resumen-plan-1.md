# Resumen del Plan 1 (núcleo): qué quedó hecho y qué revisar

Rama: `plan-1-nucleo` (subida a GitHub). `main` tiene solo los documentos.

## En una frase

El programa ya radica, muestra la bandeja con el semáforo, guarda la bitácora y cierra con radicado de salida y entrega en físico. Todo está probado automáticamente: 82 pruebas en verde contra un MySQL real y `flutter analyze` sin observaciones. **Nadie lo ha abierto todavía en pantalla**: falta un componente de Visual Studio para compilar la versión de Windows.

## Qué hace hoy

- **Primer arranque**: pide crear la cuenta del Administrador.
- **Inicio de sesión**: tras 5 intentos fallidos la cuenta se bloquea 15 minutos. Cada intento queda en el registro de actividad.
- **Bandeja**:
  - Tabla con semáforo (A tiempo / Por vencer / Vencido / Cerrado).
  - Filtros rápidos: En trámite, Por vencer, Vencidos, Cerrados y Todos.
  - Búsqueda por radicado, remitente o asunto, sin importar tildes ni mayúsculas.
  - Filtros por fecha y por tipo.
  - Aviso con el número de casos por vencer y vencidos.
- **Nueva radicación**:
  - Datos del remitente, medio de ingreso, tipo, asunto, plazo, folios, anexos y el PDF.
  - Al elegir el tipo se llena el plazo y se ve la fecha límite.
  - Al guardar se asigna `RAD-2026-0001`, con fecha y hora del servidor.
- **Detalle del caso**:
  - Datos, documentos (Ver y Guardar copia) y bitácora.
  - En la bitácora se pueden agregar notas.
- **Responder y cerrar**:
  - Se adjuntan el PDF de la respuesta y el del recibido firmado, y se confirma el cierre.
  - Se asigna `SAL-2026-0001`.
  - El caso queda bloqueado: MySQL impide modificarlo.

## Lo que NO está todavía (planes siguientes)

- **Plan 2**:
  - Impresión del rótulo y de la constancia.
  - Envío de correos: el acuse automático y la respuesta.
  - Hoy la opción "Correo" del cierre aparece deshabilitada.
- **Plan 3**: pantallas de administración, que incluyen:
  - crear la cuenta del Secretario;
  - días no hábiles;
  - tipos de solicitud;
  - correo de la oficina.

  **Por ahora solo se puede entrar con el Administrador**, y este puede hacer todo lo del Secretario.
- **Plan 4**: instalador con Inno Setup que trae MySQL, guarda la contraseña cifrada y hace respaldos.

## Para probarlo mañana

Los comandos de abajo se ejecutan desde la carpeta del proyecto (la que tiene `app`, `docs` y `.mysql-dev`).

1. **Instalar lo que falta de Visual Studio.** Abre *Visual Studio Installer*, ve a *Modificar* y marca **"Desarrollo para el escritorio con C++"**. Revisa que incluya *MSVC v142 – VS 2019 C++ x64/x86 build tools*. Después, comprueba con:

   ```powershell
   flutter doctor
   ```

2. **Encender el MySQL de desarrollo.** Es portátil y vive en `.mysql-dev`, que Git ignora. No es un servicio de Windows, así que se enciende a mano:

   ```powershell
   Start-Process -WindowStyle Hidden ".\.mysql-dev\mysql-8.4.11-winx64\bin\mysqld.exe" -ArgumentList '--defaults-file=".\.mysql-dev\my.ini"'
   ```

3. **Abrir el programa** apuntando a la base de desarrollo:

   ```powershell
   cd .\app; $env:CORR_CONEXION = (Resolve-Path ..\.mysql-dev\conexion.json).Path; flutter run -d windows
   ```

4. **Recorrido sugerido**, para revisar a ojo lo que las pruebas no ven:
   - Crear el admin y entrar.
   - Radicar dos o tres casos con PDF reales y ver el PDF con **Ver**.
   - Buscar y filtrar.
   - Agregar una nota.
   - Cerrar un caso.
   - Probar **Guardar copia**.
   - Apagar MySQL con el programa abierto y verificar que aparezca "No se pudo conectar…" con **Reintentar**.

5. Si todo se ve bien, compila la versión final:

   ```powershell
   cd .\app; flutter build windows --release
   ```

**Pruebas automáticas.** Necesitan MySQL encendido y se corren una a la vez:

```powershell
cd .\app; flutter test --concurrency=1
```

## Qué no se verificó (sé honesto con esto al revisar)

- El aspecto visual de las pantallas: colores, espacios, cómo se ve a 1280×800.
- El visor de PDF (pdfrx) y los diálogos de Windows para elegir y guardar archivos. Las pruebas los reemplazan por simulaciones.
- `flutter build windows`.

## Decisiones que tomé por mi cuenta

- **MySQL portátil** en vez del instalador con servicio, porque no estabas para instalar. El instalador real es el Plan 4.
- **Commits** a tu nombre, sin línea de coautor, como pediste.
- **Contraseñas**:
  - Máximo 72 caracteres, porque bcrypt no admite más.
  - Al bloquear una cuenta se reinicia su contador de intentos.
- **Textos vacíos.** Correo, teléfono y anexos vacíos se guardan como vacíos de verdad (NULL).
- **Búsqueda** sin importar tildes ni mayúsculas.
- **Largo de los textos.** Cada campo se limita al tamaño de su columna:
  - nombre del remitente: 150;
  - correo: 150;
  - teléfono: 30;
  - asunto: 500;
  - anexos: 255.

  Antes, un texto muy largo daba un error genérico. Lo encontré en la revisión final y lo corregí con pruebas.
- **Bug corregido por las pruebas.** Al elegir el tipo de solicitud seguían visibles errores viejos de "plazo" y "tipo".
- **Formulario de radicación.** El medio de ingreso viene en "Físico" por defecto. Después de radicar se ofrecen **Ver caso** y **Volver a la bandeja**.
- **Correo en el cierre.** La forma de entrega "Correo" se ve pero está deshabilitada ("Disponible próximamente") hasta el Plan 2.
- **Permisos del Admin.** Hoy el Admin puede radicar y cerrar. Si prefieres que solo pueda mirar, se restringe en el Plan 3.

## Detalles menores que dejé anotados (no corregidos)

- Al iniciar sesión hay una pausa de ~0,1 s mientras se verifica la contraseña.
- Si dos personas fallan la contraseña del mismo usuario al mismo instante, podría contarse un intento de menos.
- Si falla la lectura de un PDF al pulsar **Ver**, no aparece mensaje.
- Cuando existan tipos desactivables (Plan 3), un filtro que tenga ese tipo elegido podría fallar.

## Seguridad

- La contraseña de la base de desarrollo solo está en dos archivos, ambos ignorados por Git y que nunca se suben:
  - `app/test/conexion_test.json`
  - `.mysql-dev/conexion.json`
- MySQL de desarrollo escucha solo en este PC (127.0.0.1).
