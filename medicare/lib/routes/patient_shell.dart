import 'package:flutter/material.dart';

import '../features/appointments/screens/my_appointments_screen.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/widgets/app_card.dart';
import '../features/chat/screens/conversations_screen.dart';
import '../features/chat/widgets/unread_messages_icon.dart';
import '../features/profiles/screens/patient_profile_screen.dart';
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
  MyAppointmentsScreen(),
  ConversationsScreen(),
  PatientProfileScreen(),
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
          NavigationDestination(icon: UnreadMessagesIcon(), label: 'Mensajes'),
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
      appBar: AppBar(title: const Text('Inicio'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const _HomeLink(
              icon: Icons.history_rounded,
              title: 'Historial de consultas',
              subtitle: 'Consulta tus citas completadas y canceladas.',
              route: AppRoutes.history,
            ),
            const SizedBox(height: AppSpacing.md),
            const _HomeLink(
              icon: Icons.notifications_rounded,
              title: 'Notificaciones',
              subtitle: 'Revisa los avisos de tus citas.',
              route: AppRoutes.notifications,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeLink extends StatelessWidget {
  const _HomeLink({required this.icon, required this.title, required this.subtitle, required this.route});

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: () => Navigator.pushNamed(context, route),
      child: Row(children: [
        Icon(icon, color: AppColors.primary),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, style: text.bodyMedium?.copyWith(color: AppColors.textSecondary)),
        ])),
        const SizedBox(width: AppSpacing.sm),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      ]),
    );
  }
}
