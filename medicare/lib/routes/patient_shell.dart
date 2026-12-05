import 'package:flutter/material.dart';

import '../core/widgets/placeholder_screen.dart';
import 'app_routes.dart';

/// Contenedor del paciente con el menú inferior:
/// Inicio, Mis citas, Mensajes, Perfil (en ese orden, según el branding.md)
///
/// Cuando alguien termine su pestaña, ELVIS cambia el PlaceholderScreen por la pantalla real
class PatientShell extends StatefulWidget {
  const PatientShell({super.key});

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  int _index = 0;

  static const _tabs = <Widget>[
    _PatientHome(),
    PlaceholderScreen(title: 'Mis citas', owner: 'CARLA'),
    PlaceholderScreen(title: 'Mensajes', owner: 'HECTOR'),
    PlaceholderScreen(title: 'Mi perfil', owner: 'HECTOR'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.calendar_month_rounded), label: 'Mis citas'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_rounded), label: 'Mensajes'),
          NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Perfil'),
        ],
      ),
    );
  }
}

class _PatientHome extends StatelessWidget {
  const _PatientHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inicio')),
      body: SafeArea(
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: const Text('Historial de consultas'),
              subtitle: const Text('Consulta tus citas completadas y canceladas'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pushNamed(context, AppRoutes.history),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_rounded),
              title: const Text('Notificaciones'),
              subtitle: const Text('Revisa los avisos de tus citas'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pushNamed(context, AppRoutes.notifications),
            ),
          ],
        ),
      ),
    );
  }
}
