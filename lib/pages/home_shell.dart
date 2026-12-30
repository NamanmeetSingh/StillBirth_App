import 'package:flutter/material.dart';

import '../data.dart';
import '../rules.dart';
import '../widgets.dart';
import 'appointments_page.dart';
import 'dashboard_page.dart';
import 'patients_page.dart';
import 'reports_page.dart';
import 'settings_page.dart';

const _destinations = [
  (Icons.space_dashboard_outlined, Icons.space_dashboard, 'Home'),
  (Icons.people_outline, Icons.people, 'Patients'),
  (Icons.event_outlined, Icons.event, 'Schedule'),
  (Icons.insert_chart_outlined, Icons.insert_chart, 'Reports'),
  (Icons.settings_outlined, Icons.settings, 'Settings'),
];

/// The signed-in app: a bottom bar on phones, a side rail on wide windows.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  Level? _patientFilter;

  void _open(int tab, {Level? filter}) => setState(() {
        _tab = tab;
        _patientFilter = filter;
      });

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    if (!state.loaded) {
      return Scaffold(
        body: Center(
          child: state.loadError == null
              ? const CircularProgressIndicator()
              : EmptyState(
                  icon: Icons.cloud_off_outlined,
                  message: state.loadError!,
                  actions: [
                    FilledButton(
                        onPressed: state.reload,
                        child: const Text('Try again')),
                    OutlinedButton(
                        onPressed: state.signOut,
                        child: const Text('Sign out')),
                  ],
                ),
        ),
      );
    }

    final page = switch (_tab) {
      1 => PatientsPage(
          key: ValueKey(_patientFilter), initialFilter: _patientFilter),
      2 => const AppointmentsPage(),
      3 => const ReportsPage(),
      4 => const SettingsPage(),
      _ => DashboardPage(
          onShowPatients: (filter) => _open(1, filter: filter),
          onShowSchedule: () => _open(2),
        ),
    };

    final body = Column(
      children: [
        if (state.loadError != null)
          MaterialBanner(
            content: Text(state.loadError!),
            actions: [
              TextButton(onPressed: state.reload, child: const Text('Retry')),
            ],
          ),
        Expanded(child: page),
      ],
    );

    final wide = MediaQuery.sizeOf(context).width >= 800;
    final scaffold = !wide
        ? Scaffold(
            body: body,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _open,
              destinations: [
                for (final (icon, selected, label) in _destinations)
                  NavigationDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: label),
              ],
            ),
          )
        : Scaffold(
            body: Row(
              children: [
                SafeArea(
                  child: NavigationRail(
                    selectedIndex: _tab,
                    onDestinationSelected: _open,
                    labelType: NavigationRailLabelType.all,
                    scrollable: true,
                    destinations: [
                      for (final (icon, selected, label) in _destinations)
                        NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(selected),
                            label: Text(label)),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          );

    // Android's Back returns to Home first, and leaves the app only from there.
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(0);
      },
      child: scaffold,
    );
  }
}
