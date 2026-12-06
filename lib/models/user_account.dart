/// Rol del usuario dentro de la app.
/// - admin: controla todo (usuarios, permisos, borrado de datos).
/// - user: usuario común; solo ve la información y edita únicamente
///   lo que el admin le habilitó (ver [permissions]).
enum UserRole { admin, user }

extension UserRoleX on UserRole {
  String get value => name;

  String get label => this == UserRole.admin ? 'Administrador' : 'Usuario';

  static UserRole fromValue(String? value) =>
      value == 'admin' ? UserRole.admin : UserRole.user;
}

class UserAccount {
  final String id;
  final String username;
  final String passwordHash;
  final UserRole role;
  final List<String> permissions;
  final bool active;
  final DateTime createdAt;

  UserAccount({
    required this.id,
    required this.username,
    required this.passwordHash,
    required this.role,
    this.permissions = const [],
    this.active = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isAdmin => role == UserRole.admin;

  /// El admin puede todo; el usuario solo lo que se le habilitó. Los
  /// permisos viejos (sin separar en cargar / modificar, ej. perm_fuel)
  /// siguen valiendo para las dos cosas.
  bool can(String permission) {
    if (isAdmin || permissions.contains(permission)) return true;
    final legacy = permission.replaceFirst(RegExp(r'_(add|edit)$'), '');
    return legacy != permission && permissions.contains(legacy);
  }

  UserAccount copyWith({
    String? username,
    String? passwordHash,
    List<String>? permissions,
    bool? active,
  }) {
    return UserAccount(
      id: id,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      role: role,
      permissions: permissions ?? this.permissions,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'username': username,
        'password_hash': passwordHash,
        'role': role.value,
        'permissions': permissions.join(','),
        'active': active ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory UserAccount.fromMap(Map<String, dynamic> map) {
    final raw = map['permissions'];
    return UserAccount(
      id: map['id'] as String,
      username: map['username'] as String,
      passwordHash: map['password_hash'] as String,
      role: UserRoleX.fromValue(map['role'] as String?),
      permissions: (raw is String && raw.isNotEmpty)
          ? raw.split(',').where((e) => e.isNotEmpty).toList()
          : const [],
      active: (map['active'] as int? ?? 1) == 1,
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
