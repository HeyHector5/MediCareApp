import 'package:flutter/material.dart';

import '../core/widgets/placeholder_screen.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/history/screens/consultation_detail_screen.dart';
import '../features/history/screens/history_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../features/appointments/screens/appointment_detail_screen.dart';
import '../features/appointments/screens/book_appointment_screen.dart';
import '../features/appointments/screens/booking_confirmed_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/doctor_agenda/screens/doctor_appointment_detail_screen.dart';
import '../features/doctor_agenda/screens/record_consultation_screen.dart';
import '../features/medics/screens/availability_screen.dart';
import '../features/medics/screens/doctor_detail_screen.dart';
import '../features/medics/screens/doctors_screen.dart';
import '../features/medics/screens/patient_detail_screen.dart';
import '../features/medics/screens/specialties_screen.dart';
import '../features/videocall/screens/video_call_screen.dart';

import 'app_routes.dart';
import 'auth_gate.dart';
import 'doctor_shell.dart';
import 'patient_shell.dart';

/// Traduce cada nombre de ruta a su pantalla.
///
/// Mientras una pantalla no exista, se muestra un PlaceholderScreen con su
/// responsable. Cuando el responsable termine su pantalla, ELVIS cambia el
/// PlaceholderScreen por la pantalla real (una línea).
class AppRouter {
  AppRouter._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final id = settings.arguments is String ? settings.arguments as String : null;

    final Widget page = switch (settings.name) {
      AppRoutes.root => const AuthGate(),

      // Acceso
      AppRoutes.login => const LoginScreen(),
      AppRoutes.register => const RegisterScreen(),
      AppRoutes.forgotPassword => const ForgotPasswordScreen(),
      AppRoutes.specialties => const SpecialtiesScreen(),
      AppRoutes.doctors => DoctorsScreen(specialtyId: id),
      AppRoutes.doctorDetail => DoctorDetailScreen(doctorId: id ?? ''),
      AppRoutes.bookAppointment => BookAppointmentScreen(doctorId: id ?? ''),
      AppRoutes.bookingConfirmed => BookingConfirmedScreen(appointmentId: id ?? ''),
      AppRoutes.appointmentDetail => AppointmentDetailScreen(appointmentId: id ?? ''),
      AppRoutes.videoCall => VideoCallScreen(appointmentId: id ?? ''),
      AppRoutes.doctorAppointmentDetail => DoctorAppointmentDetailScreen(appointmentId: id ?? ''),
      AppRoutes.recordConsultation => RecordConsultationScreen(appointmentId: id ?? ''),
      AppRoutes.availability => const AvailabilityScreen(),
      AppRoutes.patientDetail => PatientDetailScreen(patientId: id ?? ''),


      AppRoutes.history => const HistoryScreen(),
      AppRoutes.consultationDetail => ConsultationDetailScreen.fromArguments(settings.arguments),
      AppRoutes.notifications => const NotificationsScreen(),

      // Compartidas
      AppRoutes.chat => ChatScreen.fromArguments(settings.arguments),
          
      _ => const PlaceholderScreen(title: 'Página no encontrada', owner: 'ELVIS'),
    };

    return MaterialPageRoute(builder: (_) => page, settings: settings);
  }
}
