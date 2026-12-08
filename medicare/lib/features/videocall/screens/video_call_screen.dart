import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';

/// Pantalla previa a la videollamada. Recibe el ID de la cita, la lee de Firestore
/// y abre la sala DENTRO de la app (SDK jitsi_meet_flutter_sdk) en JaaS (8x8.vc).
/// La sala y el permiso para entrar (token) los da la Cloud Function videoCallToken.
/// La usan el paciente y el médico (ruta AppRoutes.videoCall, argumento: appointmentId).
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  // Lectura de la cita. Se guarda en una variable para que build() no la repita
  // cada vez que la pantalla se redibuja.
  late Future<Appointment> _appointmentFuture = _loadAppointment();

  Future<Appointment> _loadAppointment() async {
    // Sin ID no hay qué buscar: .doc('') lanzaría un ArgumentError.
    // Devolvemos un error controlado para que se muestre ErrorState.
    if (widget.appointmentId.isEmpty) {
      return Future.error(StateError('Falta el ID de la cita'));
    }
    final doc = await FirebaseFirestore.instance
        .collection(Collections.appointments)
        .doc(widget.appointmentId)
        .get();
    if (!doc.exists) throw StateError('La cita no existe');
    return Appointment.fromFirestore(doc);
  }

  /// El SDK de Jitsi. Una sola instancia por pantalla.
  final _jitsi = JitsiMeet();
  bool _isJoining = false;

  void _retry() {
    setState(() => _appointmentFuture = _loadAppointment());
  }

  Future<void> _joinCall(Appointment appointment) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    // El nombre que verán los demás: el mío según mi rol en esta cita.
    final myName = uid == appointment.doctorId
        ? appointment.doctorName
        : appointment.patientName;

    setState(() => _isJoining = true);
    try {
      // El servidor revisa que la cita sea mía y me da la sala y el token de JaaS.
      final result = await FirebaseFunctions.instanceFor(region: 'us-east1')
          .httpsCallable('videoCallToken')
          .call({'appointmentId': appointment.id});
      final data = Map<String, dynamic>.from(result.data as Map);

      final options = JitsiMeetConferenceOptions(
        serverURL: 'https://8x8.vc',
        // Paciente y médico usan la misma cita -> la misma sala.
        room: data['room'] as String,
        token: data['token'] as String,
        userInfo: JitsiMeetUserInfo(displayName: myName),
        configOverrides: {
          'startWithAudioMuted': false,
          'startWithVideoMuted': false,
          'subject': 'Consulta MediCare',
          'defaultLanguage': 'es',
        },
        featureFlags: {
          // false: al colgar se cierra la llamada y vuelve a esta pantalla.
          FeatureFlags.welcomePageEnabled: false,
          // Sin la pantalla previa de Jitsi: ya mostramos la nuestra.
          FeatureFlags.preJoinPageEnabled: false,
          // No ofrecer invitar a otras personas: la consulta es privada.
          FeatureFlags.inviteEnabled: false,
          FeatureFlags.unsafeRoomWarningEnabled: false,
          // El chat se hace en MediCare, donde queda guardado.
          FeatureFlags.chatEnabled: false,
        },
      );

      // Abre la llamada a pantalla completa encima de la app.
      await _jitsi.join(
        options,
        JitsiMeetEventListener(
          // Ya está en la llamada: quitamos el indicador de carga.
          conferenceJoined: (_) {
            if (mounted) setState(() => _isJoining = false);
          },
          // Colgó o falló la conexión.
          conferenceTerminated: (_, error) {
            if (!mounted) return;
            setState(() => _isJoining = false);
            if (error != null) {
              showAppSnackBar(
                context,
                'La videollamada se cortó. Revisa tu internet e inténtalo de nuevo.',
              );
            }
          },
        ),
      );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _isJoining = false);
      // Solo los errores que escribe videoCallToken traen un mensaje en español,
      // y los marca con details.source. Firebase usa los mismos códigos para
      // los suyos (función sin desplegar = "not-found" con "NOT_FOUND"), que
      // son técnicos: para esos usamos el genérico.
      final details = e.details;
      final message = e.message ?? '';
      final isOwnError =
          details is Map &&
          details['source'] == _tokenErrorSource &&
          message.isNotEmpty;
      showAppSnackBar(context, isOwnError ? message : _joinErrorMessage);
    } catch (_) {
      // Por ejemplo, si el plugin no está compilado (PlatformException).
      if (!mounted) return;
      setState(() => _isJoining = false);
      showAppSnackBar(context, _joinErrorMessage);
    }
  }

  static const _joinErrorMessage =
      'No pudimos abrir la videollamada. Inténtalo de nuevo.';

  /// Marca de los errores de videoCallToken (functions/video-call-token.js).
  static const _tokenErrorSource = 'videoCallToken';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Videollamada')),
      body: SafeArea(
        // FutureBuilder dibuja según el estado de la lectura: cargando, error o listo.
        child: FutureBuilder<Appointment>(
          future: _appointmentFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView();
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return ErrorState(
                message: 'No pudimos cargar la cita. Revisa tu conexión e inténtalo de nuevo.',
                onRetry: _retry,
              );
            }
            return _buildContent(context, snapshot.data!);
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, Appointment appointment) {
    // Casos en que no se puede entrar a la llamada.
    if (!appointment.isVideoCall) {
      return const EmptyState(
        icon: Icons.videocam_off_rounded,
        title: 'Esta cita es presencial',
        message: 'Solo las citas por videollamada tienen sala virtual.',
      );
    }
    if (!appointment.isScheduled) {
      return EmptyState(
        icon: Icons.videocam_off_rounded,
        title: 'Esta cita ya no está activa',
        message: 'La cita está ${appointment.status.label.toLowerCase()}.',
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final isDoctor = uid == appointment.doctorId;
    // Con quién es la llamada: el médico ve al paciente y viceversa.
    final otherName = isDoctor
        ? appointment.patientName
        : appointment.doctorName;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.videocam_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Consulta con $otherName',
                        style: textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                if (!isDoctor && appointment.specialtyName.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    appointment.specialtyName,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (appointment.reason.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Motivo: ${appointment.reason}',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Antes de entrar', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          _Tip(text: 'Busca un lugar tranquilo y con buena luz.'),
          _Tip(text: 'Revisa que tengas buena conexión a internet.'),
          _Tip(
            text:
                'Permite el uso de la cámara y el micrófono cuando te lo pida.',
          ),
          if (!isDoctor)
            _Tip(
              text: 'Si el médico aún no ha entrado, espera unos segundos en la sala.',
            ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Unirse a la videollamada',
            icon: Icons.videocam_rounded,
            isLoading: _isJoining,
            onPressed: () => _joinCall(appointment),
          ),
        ],
      ),
    );
  }
}

/// Una línea de consejo con viñeta.
class _Tip extends StatelessWidget {
  const _Tip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 20,
            color: AppColors.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
