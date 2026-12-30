import 'package:flutter/material.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = ThemeScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        maxWidth: 720,
        children: [
          const SectionTitle('Appearance'),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('Auto')),
              ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light')),
              ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark')),
            ],
            selected: {theme.value},
            onSelectionChanged: (choice) => theme.value = choice.first,
          ),
          const SectionTitle('Account'),
          Card(
            child: ListTile(
              leading: Avatar(state.doctorName),
              title: Text(state.doctorName),
              subtitle: Text([
                if (state.specialty.isNotEmpty) state.specialty,
                state.isDemo ? 'Demo, nothing is saved' : state.email ?? '',
              ].join('\n')),
            ),
          ),
          const SectionTitle('Sample data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dataset_outlined),
                  title: const Text('Load sample patients'),
                  subtitle: const Text('Ten made-up pregnancies, codes DEMO-…'),
                  enabled: !state.hasSampleData,
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    if (await tryChange(context, state.loadSampleData)) {
                      messenger.showSnackBar(const SnackBar(
                          content: Text('Sample patients loaded')));
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Remove sample patients'),
                  subtitle: const Text('Deletes every patient coded DEMO-…'),
                  enabled: state.hasSampleData,
                  onTap: () async {
                    final sure = await confirm(context,
                        title: 'Remove sample patients?',
                        message: 'Every patient whose code starts with DEMO- '
                            'is deleted, with their visits and appointments.',
                        action: 'Remove');
                    if (sure && context.mounted) {
                      await tryChange(context, state.removeSampleData);
                    }
                  },
                ),
              ],
            ),
          ),
          const SectionTitle('About'),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Antenatal Watch 1.0.0'),
              subtitle: Text('Records antenatal visits and shows warning signs '
                  'and risk factors for stillbirth. It does not predict or '
                  'detect stillbirth.\n\n$disclaimer'),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: state.signOut,
            icon: const Icon(Icons.logout),
            label: Text(state.isDemo ? 'Leave demo' : 'Sign out'),
          ),
        ],
      ),
    );
  }
}
