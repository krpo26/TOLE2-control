import 'package:flutter/material.dart';

import '../../models/permissions.dart';
import '../../models/user_account.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import 'user_form_screen.dart';

/// Lista de usuarios. Solo para el administrador.
class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  List<UserAccount>? _users;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await AuthService.instance.listUsers();
    if (mounted) setState(() => _users = list);
  }

  Future<void> _open([UserAccount? user]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => UserFormScreen(user: user)),
    );
    if (changed == true) _load();
  }

  String _summary(UserAccount u) {
    if (!u.active) return 'Deshabilitado';
    if (u.permissions.isEmpty) return 'Solo puede ver';
    final labels = kPermissionDefs
        .where((p) => u.permissions.contains(p.key))
        .map((p) => p.label)
        .join(', ');
    return 'Puede modificar: $labels';
  }

  @override
  Widget build(BuildContext context) {
    final users = _users;
    return Scaffold(
      appBar: AppBar(title: const Text('Usuarios y permisos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Nuevo usuario'),
      ),
      body: users == null
          ? const Center(child: CircularProgressIndicator())
          : users.isEmpty
              ? const EmptyState(
                  icon: Icons.group_outlined,
                  message: 'Todavía no creaste usuarios. Tocá "Nuevo usuario".')
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final u = users[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: u.active
                            ? null
                            : Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: Icon(u.active
                            ? Icons.person
                            : Icons.person_off_outlined),
                      ),
                      title: Text(u.username),
                      subtitle: Text(_summary(u)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(u),
                    );
                  },
                ),
    );
  }
}
