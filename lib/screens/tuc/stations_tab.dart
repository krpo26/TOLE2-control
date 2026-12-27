import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/stations.dart';

/// Colores de cada marca (solo para el círculo de la lista).
Color _brandColor(String brand) {
  switch (brand) {
    case 'Shell':
      return const Color(0xFFE8A200);
    case 'YPF':
      return const Color(0xFF1F4FA3);
    case 'Axion':
      return const Color(0xFF8E2A8B);
    case 'Refinor':
      return const Color(0xFF5BA22A);
    case 'Puma':
      return const Color(0xFFC8102E);
    case 'Gulf':
      return const Color(0xFFE8731A);
    case 'Dapsa':
      return const Color(0xFFD7263D);
    default:
      return const Color(0xFFE53935); // Edenred
  }
}

Future<void> _open(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir Google Maps.')));
  }
}

/// Google Maps con la ruta desde donde está el chofer (GPS del celular)
/// hasta la estación.
Uri directionsUri(Station s) =>
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': s.mapsQuery,
      'travelmode': 'driving',
    });

/// Google Maps mostrando la estación en el mapa.
Uri placeUri(Station s) => Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': s.mapsQuery,
    });

/// Google Maps buscando estaciones de servicio alrededor del GPS.
Uri nearMeUri([String query = 'estación de servicio']) =>
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });

/// Abre la lista para elegir una estación (se usa en la carga de combustible).
Future<Station?> pickStation(BuildContext context) {
  return showModalBottomSheet<Station>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.85,
      child: Column(
        children: [
          Text('Elegí la estación',
              style: Theme.of(ctx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Expanded(
              child: StationList(onSelect: (s) => Navigator.pop(ctx, s))),
        ],
      ),
    ),
  );
}

/// Pestaña ESTACIONES: red de estaciones Edenred con la ruta en Google
/// Maps desde la ubicación (GPS) del chofer.
class StationsTab extends StatelessWidget {
  const StationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.transparent,
      body: StationList(),
    );
  }
}

/// Lista de estaciones con buscador y filtro por marca. Con [onSelect] sirve
/// para elegir una; sin él, cada estación tiene el botón "Cómo llegar".
class StationList extends StatefulWidget {
  final ValueChanged<Station>? onSelect;
  const StationList({super.key, this.onSelect});

  @override
  State<StationList> createState() => _StationListState();
}

class _StationListState extends State<StationList> {
  final _search = TextEditingController();
  String? _brand; // null = todas

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final picking = widget.onSelect != null;
    final q = _search.text.trim().toLowerCase();
    final list = [
      for (final s in kStations)
        if ((_brand == null || s.brandLabel == _brand) &&
            (q.isEmpty || s.searchText.contains(q)))
          s,
    ];
    final scheme = Theme.of(context).colorScheme;

    final children = <Widget>[
      if (!picking) ...[
        FilledButton.icon(
          onPressed: () => _open(context, nearMeUri()),
          icon: const Icon(Icons.my_location),
          label: const Text('Estaciones cerca de mí (Google Maps)'),
        ),
        const SizedBox(height: 6),
        Text(
          'Google Maps usa el GPS del celular como punto de partida. '
          'Necesita internet.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
      ],
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          isDense: true,
          prefixIcon: const Icon(Icons.search),
          hintText: 'Buscar por dirección, localidad o marca',
          suffixIcon: q.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(_search.clear)),
        ),
      ),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: const Text('Todas'),
                selected: _brand == null,
                onSelected: (_) => setState(() => _brand = null),
              ),
            ),
            for (final b in stationBrands())
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(b),
                  selected: _brand == b,
                  onSelected: (sel) => setState(() => _brand = sel ? b : null),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      if (list.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: Text('No hay estaciones con ese filtro.')),
        ),
    ];

    String? lastDept;
    for (final s in list) {
      if (s.department != lastDept) {
        lastDept = s.department;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 2),
          child: Text(s.department.toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.primary, fontWeight: FontWeight.bold)),
        ));
      }
      children.add(_StationTile(station: s, onSelect: widget.onSelect));
    }

    if (!picking) {
      children.add(const SizedBox(height: 16));
      children.add(_ContactCard());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: children,
    );
  }
}

class _StationTile extends StatelessWidget {
  final Station station;
  final ValueChanged<Station>? onSelect;
  const _StationTile({required this.station, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final s = station;
    final label = s.brand.isEmpty ? 'E' : s.brand.characters.first;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      child: ListTile(
        onTap: onSelect != null
            ? () => onSelect!(s)
            : () => _open(context, placeUri(s)),
        leading: CircleAvatar(
          backgroundColor: _brandColor(s.brand),
          foregroundColor: Colors.white,
          child: Text(label,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        title: Text(s.address,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${s.brandLabel} · ${s.department}'),
        trailing: onSelect != null
            ? const Icon(Icons.check_circle_outline)
            : IconButton.filledTonal(
                tooltip: 'Cómo llegar',
                icon: const Icon(Icons.directions),
                onPressed: () => _open(context, directionsUri(s)),
              ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Combustible Edenred',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Consultas: $kEdenredPhone · $kEdenredEmail'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _open(
                  context, Uri(scheme: 'tel', path: '08109994691')),
              icon: const Icon(Icons.call),
              label: const Text('Llamar'),
            ),
          ],
        ),
      ),
    );
  }
}
