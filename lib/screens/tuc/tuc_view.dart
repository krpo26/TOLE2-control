import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../widgets/common.dart';
import 'base_tab.dart';
import 'fuel_tab.dart';
import 'handover_tab.dart';
import 'novelties_tab.dart';
import 'quota_tab.dart';
import 'stations_tab.dart';
import 'tuc_form_dialog.dart';

/// Contenido de la solapa de un TUC: pestañas Relevo (ingreso / egreso),
/// Combustible (litros, kilómetros y estación) y Novedades.
class TucView extends StatefulWidget {
  final Tuc tuc;
  const TucView({super.key, required this.tuc});

  @override
  State<TucView> createState() => _TucViewState();
}

class _TucViewState extends State<TucView> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TucProvider>().loadTuc(widget.tuc.id);
    });
  }

  Future<void> _deleteTuc() async {
    final ok = await confirmDialog(
      context,
      title: 'Eliminar ${widget.tuc.label}',
      message: 'Se van a borrar también TODAS sus cargas de combustible, '
          'kilometrajes y novedades. Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar todo',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context.read<TucProvider>().deleteTuc(widget.tuc, actor: actor);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final auth = context.watch<AuthProvider>();
    final tp = context.watch<TucProvider>();
    final tuc = widget.tuc;
    final mine = tp.myOpenHandover(auth.username);
    final locked =
        tp.isLockedFor(tuc.id, username: auth.username, isAdmin: auth.isAdmin);
    final inCharge = mine != null && mine.tucId == tuc.id;

    return DefaultTabController(
      length: 6,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(tuc.label,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (auth.can(kPermTucsEdit))
                  IconButton(
                    tooltip: 'Editar TUC',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showTucFormDialog(context, existing: tuc),
                  ),
                if (auth.isAdmin)
                  IconButton(
                    tooltip: 'Eliminar TUC',
                    icon: Icon(Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error),
                    onPressed: _deleteTuc,
                  ),
              ],
            ),
          ),
          if (locked)
            _ChargeBanner(
              color: Theme.of(context).colorScheme.error,
              icon: Icons.lock_outline,
              text: 'Estás a cargo de ${tp.labelOfTuc(mine!.tucId)}. Podés ver '
                  'este TUC. Para cargar datos acá hacete cargo de este TUC '
                  '(pestaña Relevo) y se deja el otro automáticamente.',
            )
          else if (inCharge)
            _ChargeBanner(
              color: Colors.green.shade700,
              icon: Icons.check_circle_outline,
              text: 'Estás a cargo de este TUC.',
            ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelStyle: TextStyle(fontSize: 12),
            unselectedLabelStyle: TextStyle(fontSize: 12),
            labelPadding: EdgeInsets.symmetric(horizontal: 12),
            tabs: [
              Tab(icon: Icon(Icons.swap_horiz), text: 'Relevo'),
              Tab(icon: Icon(Icons.warehouse_outlined), text: 'Base'),
              Tab(icon: Icon(Icons.local_gas_station), text: 'Combustible'),
              Tab(icon: Icon(Icons.stacked_bar_chart), text: 'Cupo'),
              Tab(icon: Icon(Icons.notes), text: 'Novedades'),
              Tab(icon: Icon(Icons.place_outlined), text: 'Estaciones'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                HandoverTab(tuc: tuc),
                BaseTab(tuc: tuc),
                FuelTab(tuc: tuc),
                QuotaTab(tuc: tuc),
                NoveltiesTab(tuc: tuc),
                const StationsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChargeBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const _ChargeBanner(
      {required this.color, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
