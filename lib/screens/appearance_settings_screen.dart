import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/theme_provider.dart';

/// Apariencia: tema (claro / oscuro), color, fuente y tamaño de letra.
/// Se guarda en este celular.
class AppearanceSettingsScreen extends StatelessWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.watch<ThemeProvider>();
    final titleStyle = Theme.of(context)
        .textTheme
        .titleSmall
        ?.copyWith(fontWeight: FontWeight.bold);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tema y letra'),
        actions: [
          TextButton(
            onPressed: () => context.read<ThemeProvider>().reset(),
            child: const Text('Restablecer'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tema', style: titleStyle),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.phone_android),
                  label: Text('Sistema')),
              ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Claro')),
              ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Oscuro')),
            ],
            selected: {t.mode},
            onSelectionChanged: (s) =>
                context.read<ThemeProvider>().setMode(s.first),
          ),
          const SizedBox(height: 24),
          Text('Color', style: titleStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < kThemeColors.length; i++)
                Semantics(
                  label: kThemeColors[i].name,
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => context.read<ThemeProvider>().setColor(i),
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: kThemeColors[i].color,
                      child: t.colorIndex == i
                          ? const Icon(Icons.check, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(kThemeColors[t.colorIndex].name,
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          Text('Fuente (tipo de letra)', style: titleStyle),
          const SizedBox(height: 4),
          for (var i = 0; i < kThemeFonts.length; i++)
            RadioListTile<int>(
              contentPadding: EdgeInsets.zero,
              value: i,
              groupValue: t.fontIndex,
              onChanged: (v) => context.read<ThemeProvider>().setFont(i),
              title: Text(kThemeFonts[i].name,
                  style: TextStyle(fontFamily: kThemeFonts[i].family)),
              subtitle: Text('Relevamiento de TUC 0123456789',
                  style: TextStyle(fontFamily: kThemeFonts[i].family)),
            ),
          const SizedBox(height: 16),
          Text('Tamaño de letra', style: titleStyle),
          Row(
            children: [
              const Text('A', style: TextStyle(fontSize: 14)),
              Expanded(
                child: Slider(
                  min: 0.85,
                  max: 1.4,
                  divisions: 11,
                  value: t.scale,
                  label: '${(t.scale * 100).round()}%',
                  onChanged: (v) => context.read<ThemeProvider>().setScale(v),
                ),
              ),
              const Text('A', style: TextStyle(fontSize: 26)),
            ],
          ),
        ],
      ),
    );
  }
}
