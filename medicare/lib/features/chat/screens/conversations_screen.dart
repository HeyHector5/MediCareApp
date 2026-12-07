import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/chat_providers.dart';
import '../widgets/conversation_tile.dart';

/// "Mensajes" tab, for patients and doctors. Lives inside the bottom menu.
class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);
    final isDoctor = ref.watch(currentUserProvider).value?.isDoctor ?? false;
    final conversationsAsync = ref.watch(conversationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mensajes'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: conversationsAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(conversationsProvider)),
          data: (conversations) {
            if (uid == null) {
              return ErrorState(
                title: 'No encontramos tu sesión',
                message: 'Inicia sesión de nuevo para ver tus mensajes.',
                onRetry: () => ref.invalidate(conversationsProvider),
              );
            }
            if (conversations.isEmpty) {
              return EmptyState(
                icon: Icons.chat_bubble_rounded,
                title: 'No tienes conversaciones',
                message: isDoctor
                    ? 'Tus pacientes podrán escribirte desde sus citas.'
                    : 'Podrás escribirle a tu médico después de reservar una cita.',
              );
            }
            return _ConversationList(
              conversations: conversations,
              uid: uid,
              isDoctor: isDoctor,
            );
          },
        ),
      ),
    );
  }
}

class _ConversationList extends StatelessWidget {
  const _ConversationList({
    required this.conversations,
    required this.uid,
    required this.isDoctor,
  });

  final List<Conversation> conversations;
  final String uid;
  final bool isDoctor;

  @override
  Widget build(BuildContext context) {
    final footer = isDoctor
        ? 'Solo tus pacientes con citas pueden escribirte.'
        : 'Solo puedes escribirles a médicos con los que tienes o tuviste una cita.';

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      // One extra item for the footer text.
      itemCount: conversations.length + 1,
      separatorBuilder: (_, index) => SizedBox(
        height: index == conversations.length - 1 ? AppSpacing.lg : AppSpacing.md,
      ),
      itemBuilder: (context, index) {
        if (index == conversations.length) {
          return Text(
            footer,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          );
        }
        final conversation = conversations[index];
        return ConversationTile(
          conversation: conversation,
          uid: uid,
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.chat,
            arguments: conversation.id,
          ),
        );
      },
    );
  }
}
