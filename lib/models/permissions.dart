/// Permisos que el ADMINISTRADOR le da a cada usuario, separados en dos:
/// - CARGAR: agregar datos nuevos.
/// - MODIFICAR: cambiar datos que ya están cargados.
/// Un usuario sin ningún permiso solo puede VER la información.
/// Borrar y administrar usuarios es solo del administrador.
class PermissionDef {
  final String key;
  final String group;
  final String label;
  final String description;

  const PermissionDef(this.key, this.group, this.label, this.description);
}

const String kPermTucsAdd = 'perm_tucs_add';
const String kPermTucsEdit = 'perm_tucs_edit';
const String kPermFuelAdd = 'perm_fuel_add';
const String kPermFuelEdit = 'perm_fuel_edit';
const String kPermMileageAdd = 'perm_mileage_add';
const String kPermMileageEdit = 'perm_mileage_edit';
const String kPermBaseAdd = 'perm_base_add';
const String kPermBaseEdit = 'perm_base_edit';
const String kPermNotesAdd = 'perm_notes_add';
const String kPermNotesEdit = 'perm_notes_edit';

const List<PermissionDef> kPermissionDefs = [
  PermissionDef(kPermTucsAdd, 'TUC', 'Cargar TUC',
      'Agregar TUC nuevos (número y marca).'),
  PermissionDef(kPermTucsEdit, 'TUC', 'Modificar TUC',
      'Cambiar el número y la marca de los TUC existentes.'),
  PermissionDef(kPermFuelAdd, 'Combustible y kilometraje',
      'Cargar combustible y kilometraje',
      'Registrar cargas nuevas (litros, kilómetros y estación).'),
  PermissionDef(kPermFuelEdit, 'Combustible y kilometraje',
      'Modificar combustible y kilometraje',
      'Corregir cargas ya registradas.'),
  PermissionDef(kPermBaseAdd, 'Control en base', 'Cargar controles en base',
      'Registrar el control de un TUC en base (km, aceite, combustible, novedad).'),
  PermissionDef(kPermBaseEdit, 'Control en base', 'Modificar controles en base',
      'Corregir controles en base ya registrados.'),
  PermissionDef(kPermNotesAdd, 'Novedades y observaciones',
      'Cargar novedades', 'Agregar novedades y observaciones nuevas.'),
  PermissionDef(kPermNotesEdit, 'Novedades y observaciones',
      'Modificar novedades', 'Corregir detalles u observaciones ya cargados.'),
];
