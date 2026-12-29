import 'dart:async';

import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/chat/presentation/chat_screen.dart';
import 'package:allo_service_pro/features/chat/presentation/widgets/chat_closed_notice.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_profile_store.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/subscription_store.dart';
import 'package:allo_service_pro/features/requests/application/open_orders_store.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/open_orders_section.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/order_photos_strip.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/header_actions.dart';
import 'package:allo_service_pro/shared/widgets/empty_state_widget.dart';
import 'package:allo_service_pro/shared/widgets/pull_to_refresh.dart';
import 'package:allo_service_pro/shared/widgets/status_badge.dart';

class ProDashboardScreen extends StatelessWidget {
  const ProDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: RequestStore.requests,
          builder: (context, all, _) {
            final pending =
                all.where((r) => r.status == RequestStatus.pending).length;
            final accepted =
                all.where((r) => r.status == RequestStatus.accepted).length;

            return ValueListenableBuilder<bool>(
              valueListenable: ProProfileStore.isAvailable,
              builder: (context, available, _) {
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder<UserModel?>(
                              valueListenable: UserStore.user,
                              builder: (_, user, __) {
                                // Real session name — never an e-mail or a
                                // placeholder: empty resolves to a nameless
                                // greeting, exactly like the profile page.
                                final raw = user?.name.trim() ?? '';
                                final name =
                                    raw.isNotEmpty ? raw.split(' ').first : '';
                                return Text(
                                  name.isNotEmpty
                                      ? tr(
                                          context,
                                          fr: 'Bonjour $name 👋',
                                          ar: 'مرحبا $name 👋',
                                        )
                                      : tr(
                                          context,
                                          fr: 'Bonjour 👋',
                                          ar: 'مرحبا 👋',
                                        ),
                                  style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800),
                                );
                              },
                            ),
                          ),
                          const LanguageButton(),
                          const NotificationBell(),
                        ],
                      ),
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: available
                                  ? AppColors.success
                                  : AppColors.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            available
                                ? tr(context, fr: 'Disponible', ar: 'متاح')
                                : tr(context,
                                    fr: 'Indisponible', ar: 'غير متاح'),
                            style: TextStyle(
                              color: available
                                  ? AppColors.success
                                  : AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            value: available,
                            activeThumbColor: AppColors.success,
                            // PERSISTENT TOGGLE: the notifier is flipped inside
                            // `setAvailability` (same frame as before) and the
                            // choice is then mirrored to the `pro_availability`
                            // row — queued automatically when the device is
                            // offline. Unawaited on purpose: the UI must never
                            // block on the network, the store settles it.
                            onChanged: (v) =>
                                unawaited(ProProfileStore.setAvailability(v)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _StatRow(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder(
                              valueListenable: OpenOrdersStore.offers,
                              builder: (context, offers, _) => _StatCard(
                                label: tr(context,
                                    fr: 'Nouvelles demandes',
                                    ar: 'طلبات جديدة'),
                                value: '${pending + offers.length}',
                                color: AppColors.secondary,
                                icon: Icons.inbox_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              label: tr(context, fr: 'Acceptées', ar: 'مقبولة'),
                              value: '$accepted',
                              color: AppColors.primary,
                              icon: Icons.check_circle_outline_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _StatRow(
                        children: [
                          Expanded(
                            child: ValueListenableBuilder<int>(
                              valueListenable:
                                  ProProfileStore.completedServices,
                              builder: (_, v, __) => _StatCard(
                                label: tr(context,
                                    fr: 'Services terminés',
                                    ar: 'خدمات مكتملة'),
                                value: '$v',
                                color: AppColors.success,
                                icon: Icons.done_all_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ValueListenableBuilder<double>(
                              valueListenable: ProProfileStore.rating,
                              builder: (_, v, __) => _StatCard(
                                label: tr(context, fr: 'Note', ar: 'التقييم'),
                                value: v > 0 ? v.toStringAsFixed(1) : '–',
                                color: AppColors.secondary,
                                icon: Icons.star_rounded,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      ValueListenableBuilder<bool>(
                        valueListenable: SubscriptionStore.isPaidSubscriber,
                        builder: (_, isPaid, ____) =>
                            ValueListenableBuilder<int>(
                          valueListenable: ProProfileStore.tokens,
                          builder: (_, tokens, ___) {
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: AppColors.accentGradient,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isPaid
                                        ? Icons.all_inclusive_rounded
                                        : Icons.monetization_on_rounded,
                                    color: Colors.white,
                                    size: 36,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tr(context, fr: 'Tokens', ar: 'توكن'),
                                          style: const TextStyle(
                                              color: Colors.white70),
                                        ),
                                        Text(
                                          isPaid
                                              ? tr(context,
                                                  fr: 'Illimité',
                                                  ar: 'غير محدود')
                                              : tr(context,
                                                  fr: '$tokens Tokens',
                                                  ar: '$tokens توكن'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Two stat cards of equal height, whatever the length of their labels.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: .04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w800, color: color)),
          Text(label,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}

class ProRequestsScreen extends StatefulWidget {
  const ProRequestsScreen({super.key});

  @override
  State<ProRequestsScreen> createState() => _ProRequestsScreenState();
}

class _ProRequestsScreenState extends State<ProRequestsScreen> {
  final _processingIds = <String>{};

  /// The single next step of a running job.
  static ({RequestStatus next, String fr, String ar, IconData icon})? _nextStep(
          RequestStatus status) =>
      switch (status) {
        RequestStatus.accepted => (
            next: RequestStatus.enRoute,
            fr: 'Je suis en route',
            ar: 'أنا في الطريق',
            icon: Icons.directions_car_rounded,
          ),
        RequestStatus.enRoute => (
            next: RequestStatus.arrived,
            fr: 'Je suis arrivé',
            ar: 'وصلت',
            icon: Icons.where_to_vote_rounded,
          ),
        RequestStatus.arrived => (
            next: RequestStatus.inProgress,
            fr: 'Commencer le service',
            ar: 'بدء الخدمة',
            icon: Icons.construction_rounded,
          ),
        RequestStatus.inProgress => (
            next: RequestStatus.completed,
            fr: 'Terminer le service',
            ar: 'إنهاء الخدمة',
            icon: Icons.task_alt_rounded,
          ),
        _ => null,
      };

  /// What needs an answer first, then the running jobs, then the history.
  static int _rank(RequestStatus status) => status == RequestStatus.pending
      ? 0
      : _nextStep(status) != null
          ? 1
          : 2;

  Future<void> _advance(ServiceRequest r, RequestStatus next) async {
    if (next == RequestStatus.completed) {
      // Final: the order can never be reopened.
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(dialogContext,
              fr: 'Service terminé ?', ar: 'هل انتهت الخدمة؟')),
          content: Text(tr(dialogContext,
              fr: 'Le client pourra laisser un avis. Vous ne pourrez plus modifier cette demande.',
              ar: 'سيتمكن العميل من ترك تقييم. لن تتمكن من تعديل هذا الطلب.')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(tr(dialogContext, fr: 'Pas encore', ar: 'ليس بعد')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(tr(dialogContext, fr: 'Terminer', ar: 'إنهاء')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    if (!_processingIds.add(r.id)) return;
    setState(() {});
    final ok = await RequestStore.updateStatus(r.id, next);
    if (!mounted) return;
    setState(() => _processingIds.remove(r.id));
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,
            fr: 'La mise à jour a échoué. Réessayez.',
            ar: 'فشل التحديث. حاول مجددًا.')),
        backgroundColor: AppColors.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(tr(context, fr: 'Demandes', ar: 'الطلبات'),
            style: const TextStyle(color: AppColors.textPrimary)),
      ),
      body: ListenableBuilder(
        listenable:
            Listenable.merge([RequestStore.requests, OpenOrdersStore.offers]),
        builder: (context, _) {
          final all = RequestStore.requests.value;
          if (all.isEmpty && OpenOrdersStore.offers.value.isEmpty) {
            return PullToRefresh(
              fill: true,
              child: EmptyStateWidget(
                icon: Icons.inbox_rounded,
                title: tr(context, fr: 'Aucune demande', ar: 'لا طلبات'),
                message: tr(context,
                    fr: 'Restez disponible : les nouvelles demandes arrivent ici.',
                    ar: 'ابقَ متاحًا: ستصل الطلبات الجديدة هنا.'),
              ),
            );
          }

          final ordered = [...all]..sort((a, b) {
              final byRank = _rank(a.status).compareTo(_rank(b.status));
              return byRank != 0 ? byRank : b.createdAt.compareTo(a.createdAt);
            });
          return PullToRefresh(
              child: ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: ordered.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) return const OpenOrdersSection();
              final r = ordered[i - 1];
              final step = _nextStep(r.status);
              final service =
                  tr(context, fr: r.serviceTitleFr, ar: r.serviceTitleAr);

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(service,
                              style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17)),
                        ),
                        StatusBadge(status: r.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (r.customerName.trim().isNotEmpty)
                      _InfoLine(Icons.person_rounded, r.customerName),
                    _InfoLine(
                        Icons.location_on_rounded, ownDirection(r.address)),
                    _InfoLine(
                      Icons.calendar_month_rounded,
                      '${_two(r.dateTime.day)}/${_two(r.dateTime.month)}/${r.dateTime.year}'
                      ' • ${_two(r.dateTime.hour)}:${_two(r.dateTime.minute)}',
                    ),
                    if (r.message.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(r.message,
                          style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontStyle: FontStyle.italic)),
                    ],
                    if (r.photoPaths.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      OrderPhotosStrip(
                        key: ValueKey('photos_${r.id}'),
                        requestId: r.id,
                        paths: r.photoPaths,
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (r.status == RequestStatus.pending)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _processingIds.contains(r.id)
                                  ? null
                                  : () async {
                                      if (!_processingIds.add(r.id)) return;
                                      setState(() {});
                                      final ok =
                                          await RequestStore.updateStatus(
                                        r.id,
                                        RequestStatus.refused,
                                      );
                                      if (!ok && context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(tr(context,
                                                fr: 'La mise à jour a échoué — réessayez.',
                                                ar: 'فشل التحديث — حاول مجددًا.')),
                                            backgroundColor: AppColors.error,
                                          ),
                                        );
                                      }
                                      if (mounted) {
                                        setState(
                                            () => _processingIds.remove(r.id));
                                      }
                                    },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                minimumSize: const Size(0, 56),
                              ),
                              child:
                                  Text(tr(context, fr: 'Refuser', ar: 'رفض')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _processingIds.contains(r.id)
                                  ? null
                                  : () async {
                                      if (!_processingIds.add(r.id)) return;
                                      setState(() {});
                                      // Paid subscribers confirm freely; trial
                                      // accounts need at least 10 tokens.
                                      final canConfirm = SubscriptionStore
                                              .isPaidSubscriber.value ||
                                          ProProfileStore.tokens.value >= 10;
                                      if (canConfirm) {
                                        final ok =
                                            await RequestStore.updateStatus(
                                          r.id,
                                          RequestStatus.accepted,
                                        );
                                        if (!ok && context.mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(tr(context,
                                                  fr: 'La confirmation a échoué — réessayez.',
                                                  ar: 'فشل التأكيد — حاول مجددًا.')),
                                              backgroundColor: AppColors.error,
                                            ),
                                          );
                                        }
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(tr(context,
                                                fr: 'Tokens insuffisants (10 requis)',
                                                ar: 'رصيد التوكن غير كافٍ (10 مطلوب)')),
                                            backgroundColor: AppColors.error,
                                          ),
                                        );
                                      }
                                      if (mounted) {
                                        setState(
                                            () => _processingIds.remove(r.id));
                                      }
                                    },
                              child:
                                  Text(tr(context, fr: 'Accepter', ar: 'قبول')),
                            ),
                          ),
                        ],
                      ),
                    if (step != null)
                      ElevatedButton.icon(
                        onPressed: _processingIds.contains(r.id)
                            ? null
                            : () => _advance(r, step.next),
                        icon: Icon(step.icon, size: 20),
                        label: Text(tr(context, fr: step.fr, ar: step.ar)),
                      ),
                    ChatClosedNotice(requestId: r.id),
                    if (RequestStore.isChatAllowed(r.id))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                        requestId: r.id, isCustomer: false)),
                              );
                            },
                            icon: const Icon(Icons.chat_rounded),
                            label: Text(tr(context, fr: 'Chat', ar: 'محادثة')),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ));
        },
      ),
    );
  }
}

String _two(int v) => v.toString().padLeft(2, '0');

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.slate400),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: const TextStyle(color: AppColors.textSecondary)),
            ),
          ],
        ),
      );
}
