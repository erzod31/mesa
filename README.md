# Mesa 2.1.0 (código 50) · Recetario personal

Mesa es ahora un **recetario personal**: solo tus recetas, con tus fotos, tu
lista de compra, tu menú semanal y tus temporizadores. Ya no incluye catálogos
ni enlaces a recetas externas; todo el contenido lo creas o lo guardas tú.

## Qué incluye

- Recetas propias con título, ingredientes, pasos, raciones, tiempo, etiquetas,
  notas, valoración, favoritas y búsqueda por título, ingredientes y notas.
- **Fotos locales** desde archivo o cámara. Se comprimen y se guardan dentro de
  la propia receta, así que viajan con la sincronización, la exportación y la
  copia de seguridad. Puedes elegir la portada y quitar fotos.
- Organización por categorías y colecciones, renombrado y papelera.
- **Cocina paso a paso**: ingredientes marcables, progreso guardado y
  temporizadores con pausa y +1 minuto. Android pide permiso al programarlos;
  Windows avisa mientras Mesa está abierta.
- **Lista de compra** manual y desde recetas, con marcas de comprado
  sincronizadas, y **menú semanal** de comida y cena con envío a la compra.
- **Ideas de recetas**: guarda enlaces externos con título, notas, estado
  (idea, probada o descartada), categorías y etiquetas; se abren en el
  navegador, se buscan y filtran, y se sincronizan con la familia.
- **OCR** para digitalizar recetas en papel: cámara, archivo o Compartir en
  Android. La lectura la hace Indra OCR en el ordenador de Mesa; la imagen no
  se sube a ningún servicio de terceros y no se guarda. Texto atribuido y
  revisable antes de usarlo. [Detalles](docs/OCR-INDRA.md).
- **Equivalencias prácticas** de medidas: g, ml y °C con redondeo y aviso de
  aproximación. Activa «Medidas originales» para ver lo guardado.
- Sincronización familiar privada con Tailscale, invitaciones de un uso,
  perfiles editor/lector, conflictos revisables e historial de 25 versiones.
- Exportación e importación JSON, papelera y copias del servidor (diaria y
  manual) con restauración validada.
- **Actualización desde la app** en Windows y Android: versión instalada,
  búsqueda, descarga verificada e instalador de su sistema, conservando datos.
  Los feeds candidatos no se publican sin autorización expresa.
  [Flujo y límites](docs/IN-APP-UPDATES.md).

Las preferencias, favoritos, borradores, temporizadores y progreso de cocina
pertenecen a cada dispositivo. Las recetas, categorías, colecciones, el menú y
la compra se comparten con la familia emparejada.

## Instalador Windows por usuario

Toda entrega incluye un instalador Windows. El paquete vigente se identifica en
`dist/windows-installer.json`; incluye la app, el servidor, sus bibliotecas de
ejecución e Indra OCR, y no exige Python ni herramientas de desarrollo.
Instala en `%LOCALAPPDATA%\Programs\Mesa`; actualizar o desinstalar no borra
las recetas de `%LOCALAPPDATA%\Mesa\server`. [Uso y compilación](docs/WINDOWS-INSTALLER.md).
El perfil aislado (`--isolated-profile`) permite comprobar el arranque sin usar
recetas, credenciales ni notificaciones del perfil normal.

## Empezar

1. Abre **Iniciar-Mesa.cmd** (o el acceso directo instalado). Inicia el
   servidor local y conecta el escritorio.
2. Crea una receta: solo el nombre es obligatorio. Los borradores se guardan
   mientras escribes.
3. Añade fotos propias desde el editor y revisa las cantidades.
4. En **Mi espacio** puedes exportar, importar archivos de Mesa, ver la
   papelera, crear copias del servidor y actualizar la app.
5. Para el móvil, instala el APK familiar de 64 bits sobre la versión anterior
   (sin desinstalar) o usa **Mi espacio → Actualizar Mesa**. Después empareja
   el teléfono con **Familia y conexión → Invitar familiar** y Tailscale activo.

## Copias y recuperación

**Exportar datos** guarda un JSON con recetas, fotos, categorías,
colecciones, menú, compra y propuestas en conflicto, sin credenciales.
Importar crea copias nuevas de los elementos activos y conserva los vínculos.

**Copia del servidor** guarda todo el servidor, incluidos miembros e historial,
en `data/backups`; se hace además una copia diaria mientras está en ejecución.
Las copias permanecen en el mismo disco: guarda alguna fuera del ordenador.

Para restaurar una copia de esta instalación:

1. Exporta el recetario en los dispositivos con cambios pendientes. Cierra
   Mesa en todos ellos.
2. Ejecuta `scripts/stop_server.ps1` desde PowerShell.
3. Ejecuta `.\.venv\Scripts\python.exe -m server.maintenance data/backups/NOMBRE.sqlite`.
4. Abre `Iniciar-Mesa.cmd` y después los clientes. La restauración cambia la
   generación del servidor para que descarguen el estado completo.

El restaurador valida integridad y formato y crea `antes-restaurar-*.sqlite`
antes de sustituir los datos. No borres `data/desktop-connection.json` ni
compartas ese archivo: contiene la credencial de administración. Conserva
también `.tools/signing` de forma privada: su clave permite instalar futuras
actualizaciones Android sobre esta versión.

## Construcción y pruebas

Entorno verificado: Flutter 3.47.7, Dart 3.13.5, Python 3.12, Visual Studio
Build Tools 2022 con C++ y Windows SDK, JDK de Android Studio, Android SDK 36 y
NDK 28.2.13676358. Dependencias Dart en `client/pubspec.lock`; Python en
`requirements-lock.txt`.

```powershell
git clone --depth 1 --branch 3.47.7 https://github.com/flutter/flutter.git .tools/flutter
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-lock.txt
```

El script de firma usa el JDK en `C:/Program Files/Android/Android Studio/jbr`.
Para compilar Windows instala los componentes C++ y ATL de Visual Studio.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1 -Target windows
.\.venv\Scripts\python.exe -m pytest server -q
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/check_client.ps1
```

`build.ps1` obtiene la ruta corta de Windows para evitar el fallo de native
assets con espacios y prepara junctions locales para los plugins si Developer
Mode está desactivado. No cambia la configuración global de Windows.

Para publicar una versión nueva, incrementa el código en `client/pubspec.yaml`,
escribe sus novedades en `client/update_notes.json` y ejecuta
`scripts/build.ps1 -Target android` (o la compilación Windows). Conserva la
clave de firma privada y no borres APK versionados que puedan estar
descargándose.

## Estructura

`client/`: Flutter, SQLite local y fotos dentro de las recetas. `server/`:
FastAPI, SQLite familiar, OCR y pruebas. `scripts/`: preparación, inicio,
compilación y conexión Tailscale. `dist/`: instaladores y APK. `data/`: datos
privados del servidor. `output/`: logs y verificaciones. `.tools/`: SDK y firma
local. No se suben datos, claves ni SDK a Git.

Los cambios locales se guardan con una operación en cola dentro de la misma
transacción. Los envíos ya intentados quedan inmutables, incluso si se pierde
su respuesta. El servidor aplica operaciones con identificador idempotente y
compara la revisión base. Ante edición concurrente, se conserva la propuesta
local y la versión familiar hasta que se elige conservar, duplicar o reemplazar.
Marcar Compra asigna el estado deseado; no alterna a ciegas.

## Límites conocidos

- La prueba en un teléfono Android físico sigue pendiente; la APK ARM64 se
  compila y verifica localmente.
- El OCR necesita el ordenador de Mesa encendido y accesible.
- Las copias del servidor quedan en el mismo disco hasta que las muevas fuera.
