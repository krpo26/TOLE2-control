/// Permisos de edición que el ADMINISTRADOR le da a cada usuario.
/// Un usuario sin ningún permiso solo puede VER la información.
/// Con un permiso tildado puede CARGAR y MODIFICAR esa área.
/// Borrar y administrar usuarios es solo del administrador.
class PermissionDef {
  final String key;
  final String label;
  final String description;

  const PermissionDef(this.key, this.label, this.description);
}

const String kPermTucs = 'perm_tucs';
const String kPermFuel = 'perm_fuel';
const String kPermMileage = 'perm_mileage';
const String kPermNotes = 'perm_notes';

const List<PermissionDef> kPermissionDefs = [
  PermissionDef(kPermTucs, 'TUC',
      'Agregar TUC nuevos y editar el número y la marca de los existentes.'),
  PermissionDef(kPermFuel, 'Combustible',
      'Cargar y modificar las cargas de combustible (cantidad de litros).'),
  PermissionDef(kPermMileage, 'Kilometraje',
      'Cargar y modificar los registros de kilometraje.'),
  PermissionDef(kPermNotes, 'Novedades y observaciones',
      'Agregar novedades y modificar los detalles u observaciones.'),
];
