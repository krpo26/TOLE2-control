import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/permissions.dart';
import '../../models/user_account.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

/// Alta / edición de un usuario: datos de acceso, si está habilitado y
/// qué áreas puede cargar y modificar.
class UserFormScreen extends StatefulWidget {
  final UserAccount? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _userCtrl;
  final _passCtrl = TextEditingController();
  late Set<String> _perms;
  late bool _active;
  bool _saving = false;
  bool _obscure = true;
  String? _error;

  bool get _isNew => widget.user == null;

  @override
  void initState() {
    super.initState();
    _userCtrl = TextEditingController(text: widget.user?.username ?? '');
    _perms = {...?widget.user?.permissions};
    _active = widget.user?.active ?? true;
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final actor = context.read<AuthProvider>().username;
    final perms = kPermissionDefs
        .map((p) => p.key)
        .where(_perms.contains)
        .toList();
    final String? error;
    if (_isNew) {
      error = await AuthService.instance.createUser(
        actor: actor,
        username: _userCtrl.text,
        password: _passCtrl.text,
        permissions: perms,
        active: _active,
      );
    } else {
      error = await AuthService.instance.updateUser(
        widget.user!,
        actor: actor,
        newUsername: _userCtrl.text,
        newPassword: _passCtrl.text,
        permissions: perms,
        active: _active,
      );
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Eliminar usuario',
        message: '¿Eliminar a ${widget.user!.username}? Ya no va a poder '
            'ingresar. Los datos que cargó se conservan.',
        confirmLabel: 'Eliminar',
        destructive: true);
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await AuthService.instance.deleteUser(widget.user!, actor: actor);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(_isNew ? 'Nuevo usuario' : 'Editar usuario')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _userCtrl,
                autocorrect: false,
                decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                    labelText: 'Usuario',
                    prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Mínimo 3 caracteres'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
 border: const OutlineInputBorder(),
                  labelText: _isNew
                      ? 'Contraseña'
                      : 'Contraseña nueva (vacío = no cambiar)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) {
                  final text = v ?? '';
                  if (_isNew && text.length < 6) return 'Mínimo 6 caracteres';
                  if (!_isNew && text.isNotEmpty && text.length < 6) {
                    return 'Mínimo 6 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usuario habilitado'),
                subtitle:
                    const Text('Si lo apagás, no puede ingresar a la app.'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              const Divider(),
              Text('Qué puede cargar y modificar',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'Sin nada tildado, el usuario solo puede ver la información. '
                'Eliminar datos es solo del administrador.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline),
              ),
              for (final p in kPermissionDefs)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(p.label),
                  subtitle: Text(p.description),
                  value: _perms.contains(p.key),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _perms.add(p.key);
                    } else {
                      _perms.remove(p.key);
                    }
                  }),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('Guardar'),
                ),
              ),
              if (!_isNew) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar usuario'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
