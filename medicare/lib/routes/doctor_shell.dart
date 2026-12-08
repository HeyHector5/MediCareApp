import 'package:flutter/material.dart';

import '../features/doctor_agenda/screens/doctor_agenda_screen.dart';
import '../features/chat/screens/conversations_screen.dart';
import '../features/chat/widgets/unread_messages_icon.dart';
import '../features/medics/screens/patients_screen.dart';
import '../features/profiles/screens/doctor_profile_screen.dart';
import 'app_routes.dart';

/// Contenedor del médico con el menú inferior:
/// Agenda, Pacientes, Mensajes, Perfil (en ese orden, según el branding.md)
///
/// Cuando alguien termine su pestaña, ELVIS cambia el PlaceholderScreen por la pantalla real
class DoctorShell extends StatefulWidget {
  const DoctorShell({super.key});

  @override
  State<DoctorShell> createState() => _DoctorShellState();
}

class _DoctorShellState extends State<DoctorShell> {
  int _index = 0;

 static const _tabs = <Widget>[
  DoctorAgendaScreen(),
  PatientsScreen(),
  ConversationsScreen(),
  DoctorProfileScreen(),
];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      floatingActionButton: _index == 0
          ? FloatingActionButton(
              tooltip: 'Notificaciones',
              onPressed: () => Navigator.pushNamed(context, AppRoutes.notifications),
              child: const Icon(Icons.notifications_rounded),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_month_rounded), label: 'Agenda'),
          NavigationDestination(icon: Icon(Icons.group_rounded), label: 'Pacientes'),
          NavigationDestination(icon: UnreadMessagesIcon(), label: 'Mensajes'),
          NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Perfil'),
        ],
      ),
    );
  }
}
