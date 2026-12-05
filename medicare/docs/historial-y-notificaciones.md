# Historial y notificaciones · Robinson

Desde Inicio el paciente abre sus consultas completadas y canceladas, combina los filtros de fecha, médico y especialidad y consulta el diagnóstico, las notas y las recomendaciones. La bandeja permite ver la cita relacionada y marcar avisos como leídos. La campana permite activar la recepción en el dispositivo.

## Integración con el equipo

El módulo de reservas guarda `patientId`, `status` y `startAt` (Timestamp) en `appointments`. Las funciones de Firebase generan los avisos a partir de esos cambios. Al reservar se confirma la cita y al cancelar se avisa al paciente. Cada minuto se revisan las citas programadas que comienzan dentro de los próximos 30 minutos. Los avisos se conservan en `users/{uid}/notifications`. El mensaje que aparece fuera de la aplicación es genérico.

## Activación en Firebase

Desde `medicare`, ejecutar `flutter pub get` y `npm --prefix functions install`. El responsable del proyecto Firebase despliega las funciones, las reglas y los índices con `firebase deploy --only firestore:rules,firestore:indexes,functions:appointment-notifications`. Las funciones programadas requieren facturación habilitada.

Para Chrome, usar HTTPS o localhost y la clave pública de Web Push del proyecto con `flutter run -d chrome --dart-define=FCM_WEB_VAPID_KEY=CLAVE_PUBLICA`. En iOS, configurar APNs en Firebase y firmar con un perfil que permita Push Notifications. En Android, usar un dispositivo con Google Play Services.

## Verificación

Ejecutar `node --test functions/test/appointment-notices.test.js` y `flutter test`. Con una cuenta de prueba, activar la campana, reservar una cita para dentro de diez minutos y comprobar confirmación y recordatorio en la bandeja y con la app en segundo plano. Cancelar y comprobar el tercer aviso. Una cita cancelada antes de la ventana de 30 minutos debe quedar sin recordatorio.
