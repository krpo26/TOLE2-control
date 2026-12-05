# Relevamiento TUC

App Flutter offline-first (SQLite) para relevar TUC: **combustible, kilometraje y novedades**,
con **administrador** y **usuarios**. Misma arquitectura que Parque Automotor
(models / services / providers / screens / widgets, estado con Provider, SQLite local,
contraseñas con PBKDF2, sesión en almacenamiento seguro, build en Codemagic).

## Cómo se usa

1. **Primer uso:** se crea el usuario ADMINISTRADOR.
2. El admin entra a menú ⋮ → **Usuarios y permisos** y crea usuarios. Por cada uno tilda qué puede
   cargar y modificar: **TUC**, **Combustible**, **Kilometraje**, **Novedades**. Sin nada tildado el
   usuario solo ve. También puede deshabilitarlo. Borrar datos es solo del admin.
3. Arriba de la pantalla (**Relevando: TUC …**) se completa **nombre de quien releva** y **dónde se
   releva el TUC**. Esos datos se proponen en cada carga (y se pueden cambiar en cada una).
4. Una **solapa por TUC**: `TUC 6185 MARCA`. El botón ⊕ agrega más TUC (número + marca).
5. Dentro de cada TUC, tres pestañas:
   - **Combustible:** cantidad cargada (litros), fecha/hora, quién releva, dónde. Totales del mes y general.
   - **Kilometraje:** km, fecha/hora, quién releva, dónde. Muestra la diferencia con el registro
     anterior y avisa si el km es menor al último.
   - **Novedades:** detalle u observación. Al escribir muestra en vivo si es **NUEVO** (no estaba
     registrado en ese TUC) o **VIEJO** (ya existía uno igual o muy parecido; se guarda igual como
     repetición y queda enlazado a la primera vez). Filtros Todas / Nuevas / Viejas.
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
  models/      user_account, permissions, tuc, fuel_log, mileage_log, novelty (+ NoveltyMatcher), audit_log
  services/    database_helper (SQLite), auth_service, password_hasher, audit_service, backup/drive,
               notification_service, notification_sound_service, background_service, screenshot_protection_service, logo_store
  providers/   auth_provider, tuc_provider, survey_provider
  screens/     auth_gate, home_screen, auth/, tuc/ (fuel, mileage, novelties), admin/
  widgets/     formularios en hoja inferior, encabezado del relevamiento, componentes comunes
```

## Compilar

Igual que Parque Automotor: subir a GitHub y compilar en Codemagic con `codemagic.yaml`
(workflow `android-apk`, grupo de variables `keystore_credentials`). Paquete: `com.relevamientotuc.app`.
**Usá una keystore nueva** para esta app (no reutilices la de Parque Automotor).

Local: `flutter pub get && flutter test && flutter run`.

Para subir de versión: editar `version: 1.0.0+N` en `pubspec.yaml`.
