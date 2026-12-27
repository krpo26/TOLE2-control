# Relevamiento TUC

App Flutter offline-first (SQLite) para relevar TUC: **combustible, kilometraje y novedades**,
con **administrador** y **usuarios**. Misma arquitectura que Parque Automotor
(models / services / providers / screens / widgets, estado con Provider, SQLite local,
contraseñas con PBKDF2, sesión en almacenamiento seguro, build en Codemagic).

## Cómo se usa

1. **Primer uso:** se crea el usuario ADMINISTRADOR. Hace falta el **código de administrador**; sin él nadie puede
   crear ni ingresar como administrador (en el login se tilda *Ingreso como administrador* y se escribe el código).
   Seguridad: contraseñas con PBKDF2, el código se guarda solo como hash, y tras 5 intentos fallidos el ingreso
   se bloquea un tiempo creciente (1, 2, 4… hasta 60 min).
2. El admin entra a menú ⋮ → **Usuarios y permisos** y crea usuarios. Por cada uno tilda, por separado,
   qué puede **cargar** (datos nuevos) y qué puede **modificar** (datos ya cargados) en: **TUC**, **Combustible**,
   **Kilometraje**, **Novedades**. Sin nada tildado el usuario solo ve. **Solo el admin crea usuarios y
   contraseñas y los modifica**; los usuarios no pueden cambiar su contraseña. También puede deshabilitarlo. Borrar datos es solo del admin.
3. Arriba de la pantalla (**Relevando: TUC …**) se completa **nombre de quien releva** y **dónde se
   releva el TUC**. Esos datos se proponen en cada carga (y se pueden cambiar en cada una).
4. Una **solapa por TUC**: `TUC 6185 MARCA`. El botón ⊕ agrega más TUC (número + marca).
5. Dentro de cada TUC, cuatro pestañas:
   - **Relevo (ingreso / egreso):** *Hacerme cargo del TUC* pide **a quién se releva**, el **km de inicio**
     y el **combustible aproximado de inicio** (nivel Reserva/¼/½/¾/Lleno y/o litros). Mientras estás
     a cargo de un TUC solo podés cargar combustible, kilometraje y novedades de **ese** TUC; los demás
     los ves pero no se pueden modificar. *Dejar TUC (egreso)* (km y combustible finales opcionales) libera
     el bloqueo para ver, controlar o hacerte cargo de otro. Al hacerte cargo de otro TUC, el anterior se
     **deja automáticamente** (también hay un botón *Dejar TUC* arriba de la pantalla). Si alguien ya estaba a
     cargo de ese TUC en este celular, se cierra su relevo. El administrador no tiene el bloqueo y puede
     cerrar un relevo abierto. Queda el historial de relevos.
   - **Base:** control de los TUC que están **en base** (un TUC está en base cuando nadie se hizo cargo de él). Se carga
     **kilometraje**, **aceite** (Máximo / Medio / Regular / Mínimo), **combustible** (Lleno / 3/4 / Medio / 1/4 / Mínimo) y una
     **novedad** opcional. Las novedades quedan registradas y la app marca **SE REPITE** (con cuántos controles) cuando una
     novedad igual o parecida ya figuraba, y arriba lista las que se repiten. Si el TUC está fuera de base solo se ve el historial.
     Permiso propio en *Usuarios y permisos*: «Control en base».
   - **Combustible:** una sola pestaña para combustible y kilometraje. Cada carga lleva **cantidad de litros**,
     **kilómetros** y **estación de servicio**, más fecha y hora, y queda **a nombre de quien se hizo cargo del TUC**
     (no se escribe). Arriba muestra el combustible y los km de inicio, litros del mes, total cargado, último
     kilometraje y recorrido; cada carga indica los km recorridos desde la anterior y avisa si el km es menor.
   - **Cupo:** suma lo cargado de combustible a ese TUC **día por día** (con acumulado), lo compara con el **tope mensual**
     que define el administrador (ej. 900 L; para un TUC o para todos) y muestra cuánto queda, el promedio por día y la
     proyección del mes. **Se renueva solo el día 1 de cada mes** y se pueden ver los meses anteriores. Al cargar combustible,
     si se supera el tope la app avisa (pide confirmar, no bloquea).
   - **Novedades:** al cargar solo se escribe el detalle (fecha, quien releva y dónde se completan solos) y se ve
     la lista de novedades ya registradas. Al escribir se **compara en vivo** con lo ya cargado de ese TUC
     (sin importar mayúsculas, tildes ni puntuación): si ya existe uno igual o muy parecido muestra
     **REPETIDO** y **no deja guardar**. Las novedades viejas ya marcadas como VIEJAS siguen en el listado.
6. **Respaldo y exportación (solo admin):** menú ⋮ → *Respaldo y exportación*. El admin elige la cuenta de
   Google Drive donde se guarda el respaldo (carpeta privada, la ve solo esa cuenta). Mientras el admin
   abre la app, se sube solo cada 15 minutos; también hay *Respaldar ahora* y *Restaurar desde Drive*.
   Además: exportar **planilla (Excel/CSV)**, exportar el **respaldo como archivo** y restaurar desde archivo.
   Configuración de Google (una sola vez): ver `DRIVE.md`.
7. **Logos (solo admin):** menú ⋮ → *Logos de la app*: elegir el **logo de inicio** (login) y la **imagen de la
   interfaz** (barra superior) desde la galería, o volver al original. Van incluidos en el respaldo de Drive.
8. **Notificaciones (cada celular):** menú ⋮ → *Notificaciones*. Avisos con **sonido y visuales** (barra de
   estado + banner) que llegan **también con la app cerrada** (tarea en segundo plano cada ~15 min):
   novedad registrada (NUEVA/VIEJA), TUC sin kilometraje, TUC sin combustible y novedades VIEJAS repetidas.
   Cada aviso se enciende/apaga, tiene su umbral en días y su frecuencia. Se puede elegir un **audio propio**
   (MP3/M4A/OGG…) como sonido. Solo reciben avisos los celulares con sesión iniciada.
9. **Antiscreenshots:** la app bloquea capturas y grabación de pantalla para todos los usuarios.
10. El admin ve el **Historial de cambios** (quién cargó, modificó o eliminó cada dato).

## Estructura

```
lib/
  models/      user_account, permissions, tuc, handover, fuel_log, mileage_log, novelty (+ NoveltyMatcher), audit_log
  services/    database_helper (SQLite), auth_service, password_hasher, audit_service, backup/drive,
               notification_service, notification_sound_service, background_service, screenshot_protection_service, logo_store
  providers/   auth_provider, tuc_provider, survey_provider
  screens/     auth_gate, home_screen, auth/, tuc/ (fuel, mileage, novelties), admin/
  widgets/     formularios en hoja inferior, encabezado del relevamiento, componentes comunes
```

## Compilar

Igual que Parque Automotor: subir a GitHub y compilar en Codemagic con `codemagic.yaml`
(workflow `android-apk`, grupo de variables `keystore_tuc`). Paquete: `com.relevamientotuc.app`.
**Usá una keystore nueva** para esta app (no reutilices la de Parque Automotor).

Local: `flutter pub get && flutter test && flutter run`.

Para subir de versión: editar `version: 1.0.0+N` en `pubspec.yaml`.

## Nube compartida (Firebase)

Todos los celulares se conectan a la misma nube (proyecto Firebase `relevamiento-tuc`), con el administrador
como único que crea y modifica usuarios, contraseñas y permisos.

1. En Firebase: **Authentication** con *Correo electrónico/contraseña* habilitado y **Firestore** creado.
2. Pegá las reglas de `FIRESTORE_REGLAS.md` en Firestore → Reglas → Publicar.
3. Instalá el APK en el celular del admin: en el primer uso se crea el administrador (con el código) y se
   suben a la nube los datos que ya tuviera guardados. Después el admin crea los usuarios desde
   *Usuarios y permisos* y cada usuario instala el mismo APK e ingresa con su usuario y contraseña.
4. Los datos se guardan primero en el celular (funciona sin señal) y se suben solos cuando hay conexión.
   El ícono de nube de arriba muestra el estado (verde = sincronizado, naranja = pendiente, rojo = problema)
   y al tocarlo fuerza la sincronización.

Notas:
- La **primera vez** que alguien ingresa en un celular hace falta internet (la contraseña la guarda Firebase,
  no el celular). Después puede trabajar sin señal.
- Un celular de usuario que se conecta por primera vez **descarta lo que tuviera cargado localmente** y parte
  de lo que hay en la nube. El del admin, en cambio, lo sube.
- Si el admin cambia la contraseña o el nombre de un usuario, ese usuario tiene que volver a ingresar.
- Después de **restaurar un respaldo**, usar el menú *Subir datos a la nube*.
- Cada usuario puede cargar o modificar solo lo que el admin le habilitó, y eso también lo exige la nube
  (las reglas), no solo la app.

## Tema y letra

Menú ⋮ → **Tema y letra**: tema claro / oscuro / del sistema, color, tipo de letra y tamaño. Se guarda en cada celular.

## Respaldo en Google Drive (admin)

Menú ⋮ → **Respaldo en Google Drive** → *Elegir cuenta de Google Drive*: el admin elige el Drive donde se guarda el
respaldo (carpeta privada). Si todavía no eligió uno, la app se lo ofrece al abrir (y vuelve a preguntar a los 3 días).
Mientras use la app como admin se sube solo cada 15 minutos. Configuración de Google en `DRIVE.md`.

## Estaciones de servicio

Pestaña **Estaciones** (dentro de cada TUC): las 50 estaciones de la red Combustible Edenred en Tucumán (datos de
`lib/data/stations.dart`, tomados del PDF), con buscador y filtro por marca. Cada una tiene el botón **Cómo llegar**: abre
Google Maps con la ruta desde el GPS del chofer. *Estaciones cerca de mí* busca estaciones alrededor del GPS. En la carga de
combustible, el campo *Estación de servicio* tiene un botón para elegirla de esta lista. Para agregar o cambiar estaciones se
edita ese archivo.

## Firma y actualizaciones

La app se firma siempre con la **misma keystore** (grupo `keystore_tuc` de Codemagic) y cada build sube el número de versión
solo (`--build-number` = fecha en segundos). Con eso, **cada APK nuevo se instala encima del anterior sin desinstalar**.

Reglas para que siga siendo así:
- No cambiar la keystore ni el paquete (`com.relevamientotuc.app`). **Guardar una copia de `relevamiento-tuc.jks` y de las
  contraseñas** en un lugar seguro: si se pierde, hay que desinstalar la app de todos los celulares.
- Al cambiar de firma una vez (de la de Parque Automotor a la propia) Android pide desinstalar *esa única vez*.
  Antes de desinstalar, esperar a que el ícono de la nube esté verde (todo subido).
- Cargar el SHA-1 de la firma nueva en Firebase (Configuración del proyecto → Tus apps → Agregar huella digital).
