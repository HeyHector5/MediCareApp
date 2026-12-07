import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/notification_providers.dart';
import '../push_registration.dart';
import '../widgets/notification_card.dart';

const _writeTimeout = Duration(seconds: 10);

enum _Group {
  today('Hoy'),
  thisWeek('Esta semana'),
  earlier('Anteriores');

  const _Group(this.label);

  final String label;

  static _Group of(DateTime date, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (!date.isBefore(today)) return _Group.today;
    // The week starts on Monday (DateTime.weekday: 1 = Monday).
    final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    if (!date.isBefore(weekStart)) return _Group.thisWeek;
    return _Group.earlier;
  }
}

/// "Notificaciones", for patients and doctors. Internal screen: back arrow
/// and no bottom menu.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _markingAll = false;
  bool _registering = false;

  Future<void> _enablePush() async {
    setState(() => _registering = true);
    try {
      final enabled = await registerAppointmentAlerts(ask: true);
      if (mounted) showAppSnackBar(context, enabled
          ? 'Avisos activados en este dispositivo.'
          : 'Comprueba el permiso de notificaciones de este dispositivo.');
    } on StateError catch (error) {
      if (mounted) showAppSnackBar(context, error.message);
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'No pudimos activar los avisos. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  Future<void> _markAllAsRead() async {
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead().timeout(_writeTimeout);
      if (mounted) showAppSnackBar(context, 'Marcamos tus notificaciones como leídas.');
    } on TimeoutException {
      // Firestore keeps the writes queued offline and sends them on reconnect.
      if (mounted) {
        showAppSnackBar(
          context,
          'Marcamos tus notificaciones. Se actualizarán cuando vuelvas a tener conexión.',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'No pudimos marcar tus notificaciones. Revisa tu internet e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _open(AppNotification notification) async {
    if (!notification.read) {
      // Firestore updates the list locally right away. If the write fails,
      // the only effect is that the dot comes back, so it isn't reported.
      ref.read(notificationRepositoryProvider).markAsRead(notification.id).ignore();
    }

    final appointmentId = notification.appointmentId;
    if (appointmentId == null || appointmentId.isEmpty) return;

    // Doctors get notifications too, and their appointment detail is another route.
    final AppUser? user;
    try {
      user = await ref.read(currentUserProvider.future);
    } catch (_) {
      if (mounted) showAppSnackBar(context, 'No pudimos cargar tu perfil. Inténtalo de nuevo.');
      return;
    }
    if (!mounted || user == null || ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.pushNamed(
      context,
      user.isDoctor ? AppRoutes.doctorAppointmentDetail : AppRoutes.consultationDetail,
      arguments: appointmentId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final hasUnread = notificationsAsync.value?.any((n) => !n.read) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          IconButton(
            tooltip: 'Activar avisos en este dispositivo',
            icon: const Icon(Icons.notifications_rounded),
            onPressed: _registering ? null : _enablePush,
          ),
          IconButton(
            tooltip: 'Marcar todas como leídas',
            icon: const Icon(Icons.done_all_rounded),
            onPressed: hasUnread && !_markingAll ? _markAllAsRead : null,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: notificationsAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(notificationsProvider)),
          data: (notifications) {
            if (notifications.isEmpty) {
              return const EmptyState(
                icon: Icons.notifications_rounded,
                title: 'No tienes notificaciones',
                message: 'Aquí verás tus recordatorios y los avisos de tus citas.',
              );
            }
            return _GroupedList(notifications: notifications, onTap: _open);
          },
        ),
      ),
    );
  }
}

class _GroupedList extends StatelessWidget {
  const _GroupedList({required this.notifications, required this.onTap});

  /// Already sorted newest first.
  final List<AppNotification> notifications;
  final ValueChanged<AppNotification> onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final children = <Widget>[];
    _Group? currentGroup;

    for (final notification in notifications) {
      // Without createdAt yet (server time pending) it was just created: today.
      final group = _Group.of(notification.createdAt ?? now, now);
      if (group != currentGroup) {
        if (currentGroup != null) children.add(const SizedBox(height: AppSpacing.lg));
        children
          ..add(Semantics(header: true, child: Text(group.label, style: textTheme.titleLarge)))
          ..add(const SizedBox(height: AppSpacing.sm));
        currentGroup = group;
      } else {
        children.add(const SizedBox(height: AppSpacing.md));
      }
      children.add(
        NotificationCard(
          notification: notification,
          showTimeOnly: group == _Group.today,
          onTap: () => onTap(notification),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      children: children,
    );
  }
}
