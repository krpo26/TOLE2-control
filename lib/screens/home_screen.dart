import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../models/permissions.dart';
import '../models/tuc.dart';
import '../models/user_account.dart';
import '../providers/auth_provider.dart';
import '../providers/survey_provider.dart';
import '../providers/tuc_provider.dart';
import '../utils/constants.dart';
import '../widgets/common.dart';
import '../widgets/survey_header.dart';
import 'admin/audit_log_screen.dart';
import 'admin/user_management_screen.dart';
import 'auth/change_password_screen.dart';
import 'tuc/tuc_form_dialog.dart';
import 'tuc/tuc_view.dart';

enum _MenuAction { password, users, audit, logout }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TucProvider>().load();
      context.read<SurveyProvider>().load(context.read<AuthProvider>().username);
    });
  }

  Future<void> _onMenu(_MenuAction a) async {
    switch (a) {
      case _MenuAction.password:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
        break;
      case _MenuAction.users:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const UserManagementScreen()));
        break;
      case _MenuAction.audit:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AuditLogScreen()));
        break;
      case _MenuAction.logout:
        final ok = await confirmDialog(context,
            title: 'Cerrar sesión',
            message: '¿Querés cerrar la sesión?',
            confirmLabel: 'Cerrar sesión');
        if (!ok || !mounted) return;
        // Para que el próximo usuario empiece con su propio nombre.
        await context.read<SurveyProvider>().update(surveyor: '');
        if (!mounted) return;
        await context.read<AuthProvider>().logout();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final tp = context.watch<TucProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppTitle),
        actions: [
          PopupMenuButton<_MenuAction>(
            onSelected: _onMenu,
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                    '${user?.username ?? ''} · ${user?.role.label ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              const PopupMenuItem(
                  value: _MenuAction.password,
                  child: ListTile(
                      leading: Icon(Icons.lock_outline),
                      title: Text('Cambiar contraseña'))),
              if (auth.isAdmin) ...const [
                PopupMenuItem(
                    value: _MenuAction.users,
                    child: ListTile(
                        leading: Icon(Icons.manage_accounts_outlined),
                        title: Text('Usuarios y permisos'))),
                PopupMenuItem(
                    value: _MenuAction.audit,
                    child: ListTile(
                        leading: Icon(Icons.history),
                        title: Text('Historial de cambios'))),
              ],
              const PopupMenuItem(
                  value: _MenuAction.logout,
                  child: ListTile(
                      leading: Icon(Icons.logout),
                      title: Text('Cerrar sesión'))),
            ],
          ),
        ],
      ),
      body: !tp.loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SurveyHeader(),
                Expanded(
                  child: tp.tucs.isEmpty
                      ? EmptyState(
                          icon: Icons.directions_bus_outlined,
                          message: auth.can(kPermTucs)
                              ? 'Todavía no hay ningún TUC. Agregá el primero.'
                              : 'Todavía no hay ningún TUC cargado. '
                                  'Pedile al administrador que habilite o '
                                  'cargue uno.',
                          action: auth.can(kPermTucs)
                              ? FilledButton.icon(
                                  onPressed: () => showTucFormDialog(context),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Agregar TUC'),
                                )
                              : null,
                        )
                      : _TucTabs(tucs: tp.tucs),
                ),
              ],
            ),
    );
  }
}

/// Una solapa por TUC ("TUC 6185 MARCA") y el botón para agregar más.
class _TucTabs extends StatefulWidget {
  final List<Tuc> tucs;
  const _TucTabs({required this.tucs});

  @override
  State<_TucTabs> createState() => _TucTabsState();
}

class _TucTabsState extends State<_TucTabs> with TickerProviderStateMixin {
  late TabController _controller;
  List<String> _ids = [];

  @override
  void initState() {
    super.initState();
    _ids = widget.tucs.map((t) => t.id).toList();
    final selected = context.read<TucProvider>().selectedId;
    final idx = _ids.indexOf(selected ?? '');
    _controller = _makeController(idx < 0 ? 0 : idx);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TucProvider>().selectTuc(_ids[_controller.index]);
      }
    });
  }

  TabController _makeController(int initialIndex) {
    final c = TabController(
        length: _ids.length, vsync: this, initialIndex: initialIndex);
    c.addListener(_onTabChanged);
    return c;
  }

  void _onTabChanged() {
    if (_controller.indexIsChanging) return;
    if (_controller.index < _ids.length) {
      context.read<TucProvider>().selectTuc(_ids[_controller.index]);
    }
  }

  @override
  void didUpdateWidget(covariant _TucTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.tucs.map((t) => t.id).toList();
    if (listEquals(ids, _ids)) return;

    final selected = context.read<TucProvider>().selectedId;
    final currentId = _controller.index < _ids.length
        ? _ids[_controller.index]
        : null;
    _controller.removeListener(_onTabChanged);
    _controller.dispose();
    _ids = ids;
    var idx = ids.indexOf(selected ?? currentId ?? '');
    if (idx < 0) idx = 0;
    _controller = _makeController(idx);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TucProvider>().selectTuc(_ids[_controller.index]);
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTabChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = context.watch<AuthProvider>().can(kPermTucs);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TabBar(
                controller: _controller,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final t in widget.tucs) Tab(text: t.label)],
              ),
            ),
            if (canAdd)
              IconButton(
                tooltip: 'Agregar TUC',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => showTucFormDialog(context),
              ),
          ],
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: _controller,
            // Se cambia de TUC tocando la solapa; así el deslizamiento
            // horizontal queda libre para las pestañas de adentro.
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final t in widget.tucs) TucView(key: ValueKey(t.id), tuc: t),
            ],
          ),
        ),
      ],
    );
  }
}
