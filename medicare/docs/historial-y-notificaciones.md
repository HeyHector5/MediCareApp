# Historial y notificaciones · Robinson

Desde Inicio el paciente abre sus consultas completadas y canceladas, combina los filtros de fecha, médico y especialidad y consulta el diagnóstico, las notas y las recomendaciones. La bandeja permite ver la cita relacionada y marcar avisos como leídos. La campana permite activar la recepción en el dispositivo.

## Integración con el equipo

El módulo de reservas guarda `patientId`, `doctorId`, `status` y `startAt` (Timestamp) en `appointments`. Al cancelar indica quién lo hizo en `cancelledBy`. Las funciones de Firebase generan los siguientes avisos.

| Evento | Paciente | Médico asignado |
| --- | --- | --- |
| Reserva | Confirmación | Nueva cita en la agenda |
| Cancelación por el paciente | Confirmación de cancelación | Aviso de cancelación |
| Cancelación por el médico | Aviso de cancelación | — |
| Cita programada en los próximos 30 minutos | Recordatorio de cita | Recordatorio de agenda |

Cada minuto se revisan las citas próximas. Cada destinatario recibe su propia copia en `users/{uid}/notifications` y puede marcarla como leída. El médico abre la bandeja desde la campana de Agenda. El mensaje que aparece fuera de la aplicación es genérico.

## Activación en Firebase

Desde `medicare`, ejecutar `flutter pub get` y `npm --prefix functions install`. El responsable del proyecto Firebase despliega las funciones, las reglas y los índices con `firebase deploy --only firestore:rules,firestore:indexes,functions:appointment-notifications`. Las funciones programadas requieren facturación habilitada.

Para Chrome, usar HTTPS o localhost y la clave pública de Web Push del proyecto con `flutter run -d chrome --dart-define=FCM_WEB_VAPID_KEY=CLAVE_PUBLICA`. En iOS, configurar APNs en Firebase y firmar con un perfil que permita Push Notifications. En Android, usar un dispositivo con Google Play Services.

## Verificación

Ejecutar `node --test functions/test/appointment-notices.test.js` y `flutter test`. Para probar la entrega real, iniciar sesión como paciente y médico en dos dispositivos o perfiles de navegador y activar los avisos en ambos. Reservar una cita para dentro de diez minutos y comprobar la reserva y el recordatorio en ambas bandejas y con la app en segundo plano. Cancelar como paciente y comprobar el aviso en ambas cuentas. Una cita cancelada antes de la ventana de 30 minutos debe quedar sin recordatorio.
