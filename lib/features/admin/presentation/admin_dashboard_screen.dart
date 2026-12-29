import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/models/request_status.dart';
import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/admin/presentation/category_management_screen.dart';
import 'package:allo_service_pro/features/admin/presentation/detailed_statistics_screen.dart';
import 'package:allo_service_pro/features/admin/presentation/uniform_management_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:allo_service_pro/features/admin/domain/pending_pro_model.dart';
import 'package:allo_service_pro/features/admin/domain/pro_badges.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/chat/application/chat_store.dart';
import 'package:allo_service_pro/features/chat/data/chat_settings_repository.dart';
import 'package:allo_service_pro/features/notifications/application/notification_store.dart';
import 'package:allo_service_pro/features/notifications/domain/notification_model.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/professionals/data/professionals_repository.dart';
import 'package:allo_service_pro/features/pro_dashboard/application/pro_profile_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/support/presentation/support_screen.dart'
    show SupportStore, SupportTicket, ChatMsg;
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/localization/app_localizations.dart';
import 'package:allo_service_pro/shared/widgets/app_image.dart';
import 'package:allo_service_pro/shared/widgets/document_image.dart';
import 'package:allo_service_pro/shared/widgets/logout_tile.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// ADMIN DASHBOARD — clean-slate build (5 tabs · KPIs · global search).
/// Tabs: Professionnels · En attente · Tickets · Clients · Paramètres.
/// All state lives in AdminStore/UserStore/SupportStore ValueNotifiers and
/// persists to SharedPreferences.
/// ─────────────────────────────────────────────────────────────────────────────
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  bool _refreshing = false;

  /// Reloads every dossier from the server. Silent in a local-only build.
  Future<void> _refreshPros() async {
    if (_refreshing || !SupabaseAuthService.isConfigured) return;
    setState(() => _refreshing = true);
    await RequestStore.hydrateForAdmin();
    await ChatSettingsRepository.hydrate();
    final synced = await AdminStore.hydrateAllProsForAdmin();
    await AdminStore.hydrateModeration();
    await SupportStore.hydrate();
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (synced == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,
            fr: 'Impossible de charger les professionnels. Réessayez.',
            ar: 'تعذّر تحميل المحترفين. حاول مجددًا.')),
        backgroundColor: AppColors.error,
      ));
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshPros();
    });
    _tabController = TabController(length: 5, vsync: this);
    // Mounted guard: the listener fires on every keystroke (a delayed async
    // event source relative to dispose) — rebuilding a disposed screen
    // throws, so the callback is a strict no-op once unmounted.
    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.slate900,
      appBar: AppBar(
        backgroundColor: AppColors.slate900,
        foregroundColor: Colors.white,
        title: Text(tr(context, fr: 'Administration', ar: 'لوحة الإدارة')),
        actions: [
          IconButton(
            tooltip: tr(context, fr: 'Actualiser', ar: 'تحديث'),
            onPressed: _refreshing ? null : _refreshPros,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        // The figures scroll away with the list: they used to keep half of
        // the screen, whatever the tab.
        child: NestedScrollView(
          headerSliverBuilder: (_, __) => [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  _buildSearchBar(),
                  _buildKpiRows(),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
          body: Column(
            children: [
              _buildTabBar(),
              const SizedBox(height: 4),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _ProsTab(query: _searchController.text.trim()),
                    _PendingTab(query: _searchController.text.trim()),
                    const _TicketsTab(),
                    _ClientsTab(query: _searchController.text.trim()),
                    const _SettingsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Global search bar (above tabs) ────────────────────────────────────────
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText:
              tr(context, fr: 'Nom ou identifiant', ar: 'الاسم أو المعرّف'),
          hintStyle: const TextStyle(color: AppColors.slate400, fontSize: 13),
          prefixIcon:
              const Icon(Icons.search_rounded, color: AppColors.secondary),
          filled: true,
          fillColor: AppColors.slate800,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  // ── KPI rows (live from ValueNotifiers) ───────────────────────────────────
  Widget _buildKpiRows() {
    return ValueListenableBuilder<List<PendingProModel>>(
      valueListenable: AdminStore.pendingPros,
      builder: (_, __, ___) {
        return ValueListenableBuilder<List<ServiceRequest>>(
          valueListenable: RequestStore.requests,
          builder: (_, ___, ____) {
            return ValueListenableBuilder<List<UserModel>>(
              valueListenable: UserStore.registeredClients,
              builder: (_, ___, _____) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: _KpiCard(
                            label: tr(context, fr: 'Clients', ar: 'كليان'),
                            value: '${AdminStore.totalClients}',
                            icon: Icons.people_rounded,
                            color: const Color(0xFF3B82F6),
                          )),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _KpiCard(
                            label: tr(context, fr: 'Pros', ar: 'حرفيون'),
                            value: '${AdminStore.totalProsCount}',
                            icon: Icons.engineering_rounded,
                            color: AppColors.primary,
                          )),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _KpiCard(
                            label: tr(context,
                                fr: 'Acceptés (jour)', ar: 'مقبولة اليوم'),
                            value: '${AdminStore.acceptedOrdersToday}',
                            icon: Icons.check_circle_rounded,
                            color: AppColors.success,
                          )),
                          const SizedBox(width: 8),
                          Expanded(
                              child: _KpiCard(
                            label: tr(context,
                                fr: 'Refusés (jour)', ar: 'مرفوضة اليوم'),
                            value: '${AdminStore.refusedOrdersToday}',
                            icon: Icons.cancel_rounded,
                            color: AppColors.error,
                          )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _KpiCard(
                              label: tr(context,
                                  fr: 'Commandes acceptées',
                                  ar: 'الطلبات المقبولة (الكل)'),
                              value: '${AdminStore.acceptedOrdersAllTime}',
                              icon: Icons.receipt_long_rounded,
                              color: AppColors.secondary,
                              large: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _KpiCard(
                              label:
                                  tr(context, fr: 'Recettes', ar: 'المداخيل'),
                              value: '${AdminStore.cashRevenueTnd} DT',
                              icon: Icons.savings_rounded,
                              color: const Color(0xFFB8860B),
                              large: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ── Tab bar (scrollable — never overflows) ────────────────────────────────
  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.slate800,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        labelPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        indicator: BoxDecoration(
          color: AppColors.secondary,
          borderRadius: BorderRadius.circular(12),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.textSecondary,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        dividerColor: Colors.transparent,
        tabs: [
          Tab(text: tr(context, fr: 'Professionnels', ar: 'الحرفيون')),
          Tab(text: tr(context, fr: 'En attente', ar: 'قيد الانتظار')),
          Tab(text: tr(context, fr: 'Tickets', ar: 'التذاكر')),
          Tab(text: tr(context, fr: 'Clients', ar: 'العملاء')),
          Tab(text: tr(context, fr: 'Paramètres', ar: 'الإعدادات')),
        ],
      ),
    );
  }
}

/// Compact KPI tile used in both metric rows.
class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.large = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: large ? 16 : 10, vertical: large ? 14 : 10),
      decoration: BoxDecoration(
        color: AppColors.slate800,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: large ? 22 : 16),
          const SizedBox(height: 4),
          FittedBox(
              child: Text(
            value,
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: large ? 20 : 15),
          )),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.slate400, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _ProsTab extends StatelessWidget {
  const _ProsTab({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<PendingProModel>>(
      valueListenable: AdminStore.pendingPros,
      builder: (_, list, __) {
        final q = query.toLowerCase();
        final pros = list
            .where((p) =>
                p.status == 'approved' &&
                (q.isEmpty ||
                    p.name.toLowerCase().contains(q) ||
                    (p.proCode ?? '').toLowerCase().contains(q)))
            .toList();
        if (pros.isEmpty) {
          return _EmptyView(
            icon: Icons.engineering_rounded,
            message:
                tr(context, fr: 'Aucun professionnel', ar: 'لا يوجد حرفيون'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: pros.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _ProManageCard(pro: pros[i]),
        );
      },
    );
  }
}

class _ProManageCard extends StatelessWidget {
  const _ProManageCard({required this.pro});

  final PendingProModel pro;

  void _snack(BuildContext context, String fr, String ar) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, fr: fr, ar: ar))));
  }

  static String _dateLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// Shows a dialog to activate a subscription for the selected professional.
  /// Reads the current `paid_until` status and allows the admin to pick a
  /// new expiration date (default: 30 days from now), then calls
  /// `admin_set_subscription` RPC.
  Future<void> _showSubscriptionDialog(
      BuildContext context, String proId) async {
    // Get current pro data to show status
    final pro = AdminStore.pendingPros.value.firstWhere(
      (p) => p.id == proId,
      orElse: () => PendingProModel(
        id: proId,
        name: '',
        phone: '',
        professionFr: '',
        professionAr: '',
        submittedAt: '',
        status: '',
        tokens: 0,
        isPaid: false,
        paidUntilMs: null,
      ),
    );

    // The calendar refuses a start in the past: an expired subscription
    // starts over at 30 days, like a new one.
    final end = DateTime.fromMillisecondsSinceEpoch(pro.paidUntilMs ?? 0);
    final initialDate = end.isAfter(DateTime.now())
        ? end
        : DateTime.now().add(const Duration(days: 30));

    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.slate900,
        title: Text(
            tr(context, fr: 'Gérer l\'abonnement', ar: 'إدارة الاشتراك'),
            style: const TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Show current status
            if (pro.paidUntilMs != null)
              Text(
                tr(context,
                    fr: 'Actif jusqu\'au ${_dateLabel(pro.paidUntilMs!)}',
                    ar: 'نشط حتى ${_dateLabel(pro.paidUntilMs!)}'),
                style: const TextStyle(color: AppColors.success, fontSize: 12),
              ),
            const SizedBox(height: 12),
            // Date picker trigger text
            TextButton(
              onPressed: () async {
                final pickedDate = await showDatePicker(
                  context: context,
                  initialDate: initialDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (pickedDate == null) return;
                // Valid through the END of the chosen day.
                final ok = await AdminStore.setSubscriptionUntil(
                  proId,
                  DateTime(pickedDate.year, pickedDate.month, pickedDate.day,
                      23, 59, 59),
                );
                if (!context.mounted) return;
                if (!ok) {
                  _snack(context, 'Échec : abonnement non modifié. Réessayez.',
                      'فشل: لم يتغيّر الاشتراك. حاول مجددًا.');
                  return;
                }
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                _snack(context, 'Abonnement activé', 'تم تفعيل الاشتراك');
              },
              child: Text(
                tr(context, fr: 'Choisir la date de fin', ar: 'تحديد التاريخ'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDocument(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.slate900,
        // RESPONSIVE DIALOG (CodeRabbit): same short-viewport guard as the
        // shared proof viewer — the dialog is capped to 85% of the screen
        // height / 92% width, the document box takes at most ~55% of that
        // (clamped to 200–480px) and the whole content scrolls, so the
        // previous FIXED 320px box can never overflow a compact phone.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxDialogH = MediaQuery.sizeOf(context).height * 0.85;
            final maxDialogW = MediaQuery.sizeOf(context).width * 0.92;
            final viewerH = (maxDialogH * 0.55).clamp(200.0, 480.0).toDouble();
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: maxDialogH,
                maxWidth: maxDialogW,
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                          tr(context,
                              fr: 'Pièce d\'identité', ar: 'وثيقة الهوية'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      Container(
                        height: viewerH,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: (pro.docImage == null)
                            ? Center(
                                child: Text(
                                    tr(context,
                                        fr: 'Aucune preuve fournie',
                                        ar: 'لا توجد وثيقة'),
                                    style: const TextStyle(
                                        color: AppColors.textSecondary)))
                            // Bounded + clipped + contain: the full document
                            // must stay readable while the box can never
                            // overflow the dialog.
                            : InteractiveViewer(
                                maxScale: 4,
                                child: AppImage(
                                  pro.docImage!,
                                  fit: BoxFit.contain,
                                  borderRadius: BorderRadius.circular(12),
                                  errorIcon: Icons.broken_image_rounded,
                                  placeholderColor: Colors.transparent,
                                ),
                              ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(tr(context, fr: 'Fermer', ar: 'إغلاق')),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final uid = (pro.authUid ?? '').trim();
    final orders = uid.isEmpty
        ? RequestStore.forProfessional(pro.proCode ?? pro.id)
        : RequestStore.requests.value
            .where((r) => r.professionalAuthUid == uid)
            .toList();
    const live = [
      RequestStatus.accepted,
      RequestStatus.enRoute,
      RequestStatus.arrived,
      RequestStatus.inProgress,
      RequestStatus.completed,
    ];
    final accepted = orders.where((r) => live.contains(r.status)).length;
    final refused =
        orders.where((r) => r.status == RequestStatus.refused).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primarySurface,
                child: Text(
                  pro.name.isNotEmpty ? pro.name[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pro.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(
                      // Dash-less join: an empty/- phone (the honest state
                      // until real contact data lands via Supabase) no longer
                      // renders as a dangling separator.
                      [
                        if (pro.proCode != null) pro.proCode!,
                        if (pro.phone.trim().isNotEmpty &&
                            pro.phone.trim() != '-')
                          pro.phone.trim(),
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    Text(
                      '${AppLocalizations.isArabic(context) ? pro.professionAr : pro.professionFr} • '
                      '${AppLocalizations.isArabic(context) ? TunisianLocations.getLocationByFr(pro.city ?? '')?.governorateAr ?? (pro.city ?? '-') : (pro.city ?? '-')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr(context, fr: 'Voir le document', ar: 'عرض الوثيقة'),
                onPressed: () => _showDocument(context),
                icon: const Icon(Icons.badge_rounded, color: AppColors.primary),
              ),
              IconButton(
                tooltip: tr(context,
                    fr: 'Gérer l\'abonnement', ar: 'إدارة الاشتراك'),
                onPressed: () => _showSubscriptionDialog(context, pro.id),
                icon: const Icon(Icons.card_membership, color: Colors.blue),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Chip(
                label: '⭐ ${ProProfileLookup.rating(pro)}/5',
                color: const Color(0xFFB8860B),
              ),
              _Chip(
                label: tr(context,
                    fr: 'Acceptées: $accepted', ar: 'مقبولة: $accepted'),
                color: AppColors.success,
              ),
              _Chip(
                label: tr(context,
                    fr: 'Refusées: $refused', ar: 'مرفوضة: $refused'),
                color: AppColors.error,
              ),
              _Chip(
                label: tr(context,
                    fr: 'Tokens: ${pro.tokens}', ar: 'توكنز: ${pro.tokens}'),
                color: AppColors.primary,
              ),
            ],
          ),
          // ── Lifecycle warnings (real-time from the registry) ──────────────
          // Instant visual cues so the admin spots pros needing a renewal:
          // expired/never-activated subscription · depleted token balance.
          if (!pro.isPaid || pro.tokens <= 0) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (!pro.isPaid)
                  _Chip(
                    label: pro.paidUntilMs == null
                        ? tr(context, fr: 'Sans abonnement', ar: 'بدون اشتراك')
                        : tr(context,
                            fr: 'Abonnement expiré', ar: 'منتهي الاشتراك'),
                    color: AppColors.warning,
                  ),
                if (pro.tokens <= 0)
                  _Chip(
                    label:
                        tr(context, fr: 'Tokens Épuisés', ar: 'نفدت التوكينات'),
                    color: AppColors.error,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),

          // ── Official badges (1-tap toggles — syncs Client & Pro views) ──
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final b in ProBadges.all)
                FilterChip(
                  label: Text(ProBadges.label(context, b)),
                  selected: pro.badges.contains(b),
                  onSelected: (on) async {
                    final ok = on
                        ? await AdminStore.addBadge(pro.id, b)
                        : await AdminStore.removeBadge(pro.id, b);
                    if (!context.mounted) return;
                    if (!ok) {
                      _snack(context, 'Badge non modifié. Réessayez.',
                          'لم تتغيّر الشارة. حاول مجددًا.');
                    } else if (on) {
                      _snack(context, 'Badge ajouté à ${pro.name}',
                          'تمت إضافة شارة ${pro.name}');
                    } else {
                      _snack(context, 'Badge retiré à ${pro.name}',
                          'تم إزالة شارة ${pro.name}');
                    }
                  },
                  selectedColor: AppColors.secondary,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: pro.badges.contains(b)
                        ? Colors.white
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                  backgroundColor: AppColors.background,
                ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Subscription controls ──
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    // +15 DT is logged on the target pro's own registry
                    // record: subscription flags + expiry live on the pro,
                    // the admin's global session store is never touched.
                    // AWAITED (Qodo): the store mutation is async — wait for
                    // the registry write to settle before reporting success.
                    final ok = await AdminStore.grantSubscription(pro.id);
                    if (!context.mounted) return;
                    if (!ok) {
                      _snack(
                          context,
                          'Échec : abonnement non activé. Réessayez.',
                          'فشل تفعيل الاشتراك. حاول مجددًا.');
                      return;
                    }
                    _snack(
                        context,
                        'Abonnement activé (+15 DT) pour ${pro.name}',
                        'تم تفعيل اشتراك ${pro.name} (+15 د.ت)');
                  },
                  icon: const Icon(Icons.check_circle_rounded, size: 15),
                  label: FittedBox(
                      child: Text(
                          tr(context,
                              fr: 'Activer 30j (+15DT)',
                              ar: 'تفعيل 30ي (+15د.ت)'),
                          maxLines: 1,
                          style: const TextStyle(fontSize: 11.5))),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                  child: ElevatedButton.icon(
                onPressed: () async {
                  final ok = await AdminStore.revokeSubscription(pro.id);
                  if (!context.mounted) return;
                  if (!ok) {
                    _snack(
                        context,
                        'Échec : abonnement non modifié. Réessayez.',
                        'فشل: لم يتغيّر الاشتراك. حاول مجددًا.');
                    return;
                  }
                  _snack(context, 'Abonnement expiré pour ${pro.name}',
                      'تم إنهاء اشتراك ${pro.name}');
                },
                icon: const Icon(Icons.block_rounded, size: 15),
                label: FittedBox(
                    child: Text(tr(context, fr: 'Expirer', ar: 'إلغاء'),
                        style: const TextStyle(fontSize: 11.5))),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                ),
              )),
            ],
          ),
          const SizedBox(height: 8),

          // ── Suspension controls ──
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: pro.deactivated
                      ? null
                      : () async {
                          // Suspends + notifies the pro ("تم تجميد حسابك").
                          // AWAITED (Qodo): wait for the registry write to
                          // settle before reporting success.
                          final ok = await AdminStore.suspendPro(pro.id);
                          if (!context.mounted) return;
                          if (!ok) {
                            _showActionFailed(context);
                            return;
                          }
                          _snack(context, 'Compte de ${pro.name} suspendu',
                              'تم تجميد حساب ${pro.name}');
                        },
                  icon: const Icon(Icons.ac_unit_rounded, size: 15),
                  label: Text(tr(context, fr: 'Suspendre', ar: 'تجميد'),
                      style: const TextStyle(fontSize: 11.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !pro.deactivated
                      ? null
                      : () async {
                          // Re-activates + notifies ("تم إعادة تفعيل حسابك").
                          // AWAITED (Qodo): wait for the registry write to
                          // settle before reporting success.
                          final ok = await AdminStore.reactivatePro(pro.id);
                          if (!context.mounted) return;
                          if (!ok) {
                            _showActionFailed(context);
                            return;
                          }
                          _snack(context, 'Compte de ${pro.name} réactivé',
                              'تم إعادة تفعيل حساب ${pro.name}');
                        },
                  icon: const Icon(Icons.restart_alt_rounded, size: 15),
                  label: Text(tr(context, fr: 'Réactiver', ar: 'إعادة تفعيل'),
                      style: const TextStyle(fontSize: 11.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small helper resolving the display rating of a registry pro.
class ProProfileLookup {
  ProProfileLookup._();

  static double rating(PendingProModel pro) {
    final live = ProfessionalsRepository.byId(pro.proCode ?? '');
    return live?.rating ?? ProProfileStore.rating.value;
  }
}

// TAB 2 — EN ATTENTE (verification queue)
class _PendingTab extends StatelessWidget {
  const _PendingTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<PendingProModel>>(
      valueListenable: AdminStore.pendingPros,
      builder: (_, list, __) {
        final q = query.toLowerCase();
        final pending = list
            .where((p) =>
                p.status == 'pending' &&
                (q.isEmpty ||
                    p.name.toLowerCase().contains(q) ||
                    (p.proCode ?? '').toLowerCase().contains(q)))
            .toList();
        if (pending.isEmpty) {
          return _EmptyView(
            icon: Icons.hourglass_empty_rounded,
            message: tr(context,
                fr: 'Aucune demande en attente 👌',
                ar: 'لا طلبات قيد الانتظار 👌'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: pending.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => _PendingCard(pro: pending[i]),
        );
      },
    );
  }
}

/// A pending-verification card. STATEFUL (CodeRabbit): the approve action is
/// gated on the admin having OPENED every submitted proof image — the
/// complete dossier renders first, approval-after-glance is impossible.
class _PendingCard extends StatefulWidget {
  const _PendingCard({required this.pro});

  final PendingProModel pro;

  @override
  State<_PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends State<_PendingCard> {
  /// True once the admin opened the document proof full-size. Defaults to
  /// true when NO proof was submitted (nothing left to inspect — the
  /// dossier explicitly renders the MISSING state instead). Same for the
  /// selfie-with-document.
  /// Mandatory document proof: an empty-string path counts as missing,
  /// exactly like null. The selfie is recommended but OPTIONAL.
  bool get _docPresent => (widget.pro.docImage ?? '').trim().isNotEmpty;
  bool get _selfiePresent => (widget.pro.selfiePath ?? '').trim().isNotEmpty;

  late bool _docViewed = !_docPresent;
  late bool _selfieViewed = !_selfiePresent;

  /// UNREADABLE-PROOF GUARD (CodeRabbit): a proof whose image FAILED to
  /// decode (corrupted / missing file) can NEVER count as reviewed — the
  /// flag stays locked until a readable version is submitted.
  bool _docUnreadable = false;
  bool _selfieUnreadable = false;

  /// Approval gate: the mandatory document must EXIST, be READABLE and have
  /// been opened, and an optional selfie (when submitted) must have been
  /// opened too. Missing or unreadable proofs block approval STRICTLY.
  bool get _allProofsViewed =>
      _docPresent &&
      _docViewed &&
      !_docUnreadable &&
      _selfieViewed &&
      !_selfieUnreadable;

  @override
  void didUpdateWidget(covariant _PendingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset the review flags when the State is recycled for a DIFFERENT
    // pending pro (list reorder / update) — or when the SAME pro's proof
    // PATHS change (a re-upload while the card is visible): the current
    // proof set must always be inspected again before approval. An
    // empty-string path counts as missing, exactly like null.
    if (oldWidget.pro.id != widget.pro.id ||
        oldWidget.pro.docImage != widget.pro.docImage ||
        oldWidget.pro.selfiePath != widget.pro.selfiePath) {
      setState(() {
        _docViewed = !_docPresent;
        _selfieViewed = !_selfiePresent;
        _docUnreadable = false;
        _selfieUnreadable = false;
      });
    }
  }

  /// Convenience accessor so the existing body keeps reading `pro.…`.
  PendingProModel get pro => widget.pro;

  void _snack(BuildContext context, String fr, String ar) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, fr: fr, ar: ar))));
  }

  @override
  Widget build(BuildContext context) {
    // STALE-CALLBACK GUARD (CodeRabbit): the image review callbacks are
    // bound to the EXACT owner (professional id) AND the exact proof path
    // this build was created with — a late decode from a recycled card or
    // an older (re-uploaded) proof path can never cross-contaminate the
    // review state of another professional.
    final boundPro = widget.pro;
    bool docStillBound() =>
        widget.pro.id == boundPro.id &&
        widget.pro.docImage == boundPro.docImage;
    bool selfieStillBound() =>
        widget.pro.id == boundPro.id &&
        widget.pro.selfiePath == boundPro.selfiePath;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.secondarySurface,
                child: Text(
                  pro.name.isNotEmpty ? pro.name[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pro.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14.5)),
                    Text(
                      // Dash-less join: an empty/- phone no longer renders as
                      // a dangling separator (contact data will come from the
                      // Supabase professionals row).
                      [
                        if (pro.phone.trim().isNotEmpty &&
                            pro.phone.trim() != '-')
                          pro.phone.trim(),
                        pro.professionFr,
                        if ((pro.city ?? '').trim().isNotEmpty) pro.city!,
                      ].join(' • '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── FULL verification dossier (CodeRabbit) ──
          // Every submitted artifact — document proof, selfie-with-document
          // and ALL payload details — is rendered inline so the admin
          // reviews the complete dossier before approving.
          // STALE-CALLBACK GUARD: callbacks below are bound to the owner +
          // proof paths captured in build() (see top of this method).
          _PendingDossier(
            pro: pro,
            onDocumentOpened: () {
              if (!mounted) return;
              if (docStillBound()) {
                setState(() {
                  _docViewed = true;
                  // A successful decode supersedes any earlier failure: the
                  // unreadable flag resets immediately so a retried / cached
                  // image never leaves the proof permanently locked.
                  _docUnreadable = false;
                });
              }
            },
            onSelfieOpened: () {
              if (!mounted) return;
              if (selfieStillBound()) {
                setState(() {
                  _selfieViewed = true;
                  _selfieUnreadable = false;
                });
              }
            },
            onDocumentUnreadable: () {
              if (!mounted) return;
              if (docStillBound()) setState(() => _docUnreadable = true);
            },
            onSelfieUnreadable: () {
              if (!mounted) return;
              if (selfieStillBound()) setState(() => _selfieUnreadable = true);
            },
          ),
          const SizedBox(height: 10),
          // ── One-tap approval (auto-grants 'cin') — GATED (CodeRabbit) ──
          // Disabled until every submitted proof image has been OPENED full
          // size: an approval without inspecting the payload is impossible.
          if (!_allProofsViewed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(Icons.visibility_outlined,
                      size: 14, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr(context,
                          fr: !_docPresent
                              ? 'Aucun document soumis — la validation est bloquée.'
                              : (_docUnreadable || _selfieUnreadable)
                                  ? 'Preuve illisible — demandez un nouvel envoi.'
                                  : 'Ouvrez la preuve (document / selfie) pour activer la validation.',
                          ar: !_docPresent
                              ? 'لم تُرفع وثيقة — القبول مُعطّل.'
                              : (_docUnreadable || _selfieUnreadable)
                                  ? 'الإثبات غير مقروء — اطلب إعادة الإرسال.'
                                  : 'افتح الإثبات (الوثيقة / السيلفي) لتفعيل القبول.'),
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _allProofsViewed
                  ? () async {
                      // Phase 3P — SERVER-FIRST: `approvePro` provisions the
                      // professional on the backend and reports success ONLY
                      // when the server confirmed it. The success snack is
                      // shown on that confirmation alone; a failure leaves the
                      // card PENDING and shows a generic, non-sensitive
                      // message (no internal error text, no tokens/secrets).
                      final approved = await AdminStore.approvePro(pro.id);
                      if (!context.mounted) return;
                      if (approved) {
                        _snack(
                            context,
                            '${pro.name} approuvé — badge CIN Vérifié attribué',
                            'تم قبول ${pro.name} — منح شارة الهوية المفعلة');
                      } else {
                        _snack(
                            context,
                            'Activation serveur impossible — ${pro.name} reste en attente.',
                            'تعذّر التفعيل من الخادم — ${pro.name} ما زال قيد المراجعة.');
                      }
                    }
                  : null,
              icon: const Icon(Icons.how_to_reg_rounded),
              label: FittedBox(
                  child: Text(tr(context, fr: 'Approuver', ar: 'قبول الحساب'),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800))),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _reject(context, pro),
              icon: const Icon(Icons.cancel_outlined),
              label: Text(tr(context, fr: 'Refuser', ar: 'رفض')),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks why, then refuses: the professional reads the reason and can send a
/// new proof.
Future<void> _reject(BuildContext context, PendingProModel pro) async {
  final controller = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(
          tr(context, fr: 'Refuser ${pro.name} ?', ar: 'رفض ${pro.name}؟')),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 3,
        maxLength: 300,
        decoration: InputDecoration(
          hintText: tr(context,
              fr: 'Motif (ex : photo illisible)',
              ar: 'السبب (مثال: الصورة غير واضحة)'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(tr(context, fr: 'Annuler', ar: 'إلغاء')),
        ),
        // Without a reason the professional cannot correct anything.
        ValueListenableBuilder(
          valueListenable: controller,
          builder: (_, value, __) => TextButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () => Navigator.pop(dialogContext, value.text.trim()),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(tr(context, fr: 'Refuser', ar: 'رفض')),
          ),
        ),
      ],
    ),
  );
  if (reason == null) return;
  final ok = await AdminStore.rejectPro(pro.id, reason: reason);
  if (!context.mounted) return;
  if (!ok) {
    _showActionFailed(context);
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content:
        Text(tr(context, fr: '${pro.name} refusé', ar: 'تم رفض ${pro.name}')),
  ));
}

/// The COMPLETE verification dossier of a pending pro (CodeRabbit): document
/// proof + selfie-with-document (tap → full size), and every payload detail
/// — doc type, experience, pricing, description, specialties and the work
/// gallery — rendered inline. A missing artifact is called out explicitly
/// instead of being silently absent.
class _PendingDossier extends StatelessWidget {
  const _PendingDossier({
    required this.pro,
    required this.onDocumentOpened,
    required this.onSelfieOpened,
    required this.onDocumentUnreadable,
    required this.onSelfieUnreadable,
  });

  final PendingProModel pro;
  final VoidCallback onDocumentOpened;
  final VoidCallback onSelfieOpened;
  final VoidCallback onDocumentUnreadable;
  final VoidCallback onSelfieUnreadable;

  void _viewImage(
    BuildContext context,
    String? path,
    String title, {
    required VoidCallback onLoaded,
    required VoidCallback onUnreadable,
  }) {
    if (path == null || path.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.slate900,
        // RESPONSIVE DIALOG (CodeRabbit): LayoutBuilder caps the dialog to
        // the SHORT viewport (85% height / 92% width) and the viewer box
        // takes at most ~55% of it with the WHOLE content scrollable — a
        // 420px fixed box inside a compact phone screen can never overflow.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxDialogH = MediaQuery.sizeOf(context).height * 0.85;
            final maxDialogW = MediaQuery.sizeOf(context).width * 0.92;
            final viewerH = (maxDialogH * 0.55).clamp(200.0, 480.0).toDouble();
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: maxDialogH,
                maxWidth: maxDialogW,
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      // Overflow-proof viewer: bounded box + clipped (see AppImage).
                      SizedBox(
                        height: viewerH,
                        width: double.infinity,
                        child: InteractiveViewer(
                          maxScale: 4,
                          child: DocumentImage(
                            path,
                            fit: BoxFit.contain,
                            errorIcon: Icons.broken_image_rounded,
                            placeholderColor: Colors.transparent,
                            // Mark reviewed ONLY when the proof actually decoded;
                            // a corrupted image LOCKS the flag instead.
                            onLoaded: onLoaded,
                            onLoadError: onUnreadable,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(tr(context, fr: 'Fermer', ar: 'إغلاق')),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasDoc = (pro.docImage ?? '').isNotEmpty;
    final hasSelfie = (pro.selfiePath ?? '').isNotEmpty;
    final docLabel = tr(context, fr: 'Pièce / document', ar: 'الوثيقة');
    final selfieLabel =
        tr(context, fr: 'Selfie avec document', ar: 'سيلفي مع الوثيقة');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.slate400.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.slate400.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(context, fr: 'Dossier de vérification', ar: 'ملف التحقق'),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 10),
          // ── Proof images: doc + selfie side by side, tap = full size ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _ProofTile(
                  label: docLabel,
                  missingLabel: tr(context,
                      fr: 'Aucun document soumis', ar: 'لم تُرفع وثيقة'),
                  path: pro.docImage,
                  onLoadError: onDocumentUnreadable,
                  onTap: hasDoc
                      ? () => _viewImage(
                            context,
                            pro.docImage,
                            docLabel,
                            onLoaded: onDocumentOpened,
                            onUnreadable: onDocumentUnreadable,
                          )
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ProofTile(
                  label: selfieLabel,
                  missingLabel: tr(context,
                      fr: 'Aucun selfie soumis', ar: 'لم يُرفع سيلفي'),
                  path: pro.selfiePath,
                  onLoadError: onSelfieUnreadable,
                  onTap: hasSelfie
                      ? () => _viewImage(
                            context,
                            pro.selfiePath,
                            selfieLabel,
                            onLoaded: onSelfieOpened,
                            onUnreadable: onSelfieUnreadable,
                          )
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // ── Payload details ──
          _DetailRow(
            label: tr(context, fr: 'Type de document', ar: 'نوع الوثيقة'),
            value:
                pro.docType ?? tr(context, fr: 'non précisé', ar: 'غير محدد'),
          ),
          _DetailRow(
            label: tr(context, fr: 'Expérience', ar: 'الخبرة'),
            value: pro.experienceYears == null
                ? tr(context, fr: 'non précisée', ar: 'غير محددة')
                : tr(context,
                    fr: '${pro.experienceYears} an(s)',
                    ar: '${pro.experienceYears} سنة'),
          ),
          _DetailRow(
            label: tr(context, fr: 'Tarification', ar: 'الأسعار'),
            // Absent/null prices NEVER render as `0`: non-quote pros without
            // a submitted price show the same placeholder as a missing doc
            // type instead of a misleading zero.
            value: pro.pricingType == null
                ? '-'
                : pro.pricingType == 'quote'
                    ? tr(context, fr: 'Sur devis', ar: 'حسب الطلب')
                    : pro.pricingType == 'hourly'
                        ? pro.priceFrom == null
                            ? tr(context, fr: 'non précisé', ar: 'غير محدد')
                            : '${pro.priceFrom} DT/h'
                        : pro.priceFrom == null
                            ? tr(context, fr: 'non précisé', ar: 'غير محدد')
                            : '${pro.priceFrom} DT',
          ),
          if ((pro.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr(context, fr: 'Description :', ar: 'الوصف:'),
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 2),
            Text(
              pro.description!,
              style: const TextStyle(
                  fontSize: 12.5, color: AppColors.slate800, height: 1.35),
            ),
          ],
          if (pro.specialtiesFr.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr(context, fr: 'Spécialités :', ar: 'الاختصاصات:'),
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < pro.specialtiesFr.length; i++)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.primarySurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      // Bilingual pair: FR label with the AR one after the
                      // separator (the admin UI may run in either locale).
                      (pro.specialtiesAr.length > i &&
                              pro.specialtiesAr[i] != pro.specialtiesFr[i])
                          ? '${pro.specialtiesFr[i]} · ${pro.specialtiesAr[i]}'
                          : pro.specialtiesFr[i],
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ],
          if (pro.galleryPhotos.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr(context, fr: 'Galerie de travaux :', ar: 'معرض الأعمال:'),
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pro.galleryPhotos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => _viewImage(
                      context,
                      pro.galleryPhotos[i],
                      tr(context,
                          fr: 'Réalisation ${i + 1}', ar: 'عمل ${i + 1}'),
                      // Gallery shots are not part of the approval gate —
                      // no-op review callbacks.
                      onLoaded: () {},
                      onUnreadable: () {}),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: DocumentImage(pro.galleryPhotos[i]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One proof tile: a fixed-height bounded image (tap → full-size dialog) or
/// an explicit MISSING state — an absent artifact is never silently blank.
class _ProofTile extends StatelessWidget {
  const _ProofTile({
    required this.label,
    required this.missingLabel,
    required this.path,
    required this.onTap,
    required this.onLoadError,
  });

  final String label;
  final String missingLabel;
  final String? path;
  final VoidCallback? onTap;
  final VoidCallback onLoadError;

  @override
  Widget build(BuildContext context) {
    final hasImage = (path ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 120,
              width: double.infinity,
              child: hasImage
                  ? AppImage(
                      path!,
                      fit: BoxFit.cover,
                      // A corrupted thumbnail instantly flags the proof
                      // unreadable — it can never be marked reviewed.
                      onLoadError: onLoadError,
                    )
                  : Container(
                      color: AppColors.slate400.withValues(alpha: .12),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        missingLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One label/value row of the payload details.
class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      // RESPONSIVE (CodeRabbit): label + value are rendered as ONE wrapping
      // rich-text paragraph instead of a `Row(label, Expanded(value))`. The
      // previous unconstrained label took its natural width and pushed a
      // long localized label ('Motif du refus …' / 'رقم الهاتف …') past the
      // dossier card on a 320px-wide phone, overflowing the Row by a few
      // pixels. A single Text can never overflow: every run wraps.
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label : ',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(fontSize: 12.5, color: AppColors.slate800),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable empty-state used across the admin tabs.
class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.slate400),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// Small metric chip used in the pros cards.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color, fontSize: 11.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

// TAB 3 — TICKETS (support & complaints)
class _TicketsTab extends StatelessWidget {
  const _TicketsTab();

  void _showTicket(BuildContext context, SupportTicket ticket) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.slate900,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: _TicketReplySheet(ticket: ticket),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<SupportTicket>>(
      valueListenable: SupportStore.tickets,
      builder: (_, tickets, __) {
        if (tickets.isEmpty) {
          return _EmptyView(
            icon: Icons.confirmation_number_outlined,
            message:
                tr(context, fr: 'Aucun ticket ouvert', ar: 'لا تذاكر مفتوحة'),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: tickets.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final t = tickets[i];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
                      _Chip(
                        label: t.status == 'resolved'
                            ? tr(context, fr: 'Fermé', ar: 'مغلق')
                            : tr(context, fr: 'Ouvert', ar: 'مفتوح'),
                        color: t.status == 'resolved'
                            ? AppColors.error
                            : AppColors.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${t.senderName} • ${t.date}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.slate800, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: t.status == 'resolved'
                              ? null
                              : () => _showTicket(context, t),
                          icon: const Icon(Icons.chat_rounded, size: 16),
                          label: Text(tr(context, fr: 'Répondre', ar: 'رد')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextButton.icon(
                        onPressed: t.status == 'resolved'
                            ? null
                            : () async {
                                final ok = await SupportStore.resolve(t.id);
                                if (!context.mounted) return;
                                if (!ok) {
                                  _showActionFailed(context);
                                  return;
                                }
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(tr(context,
                                        fr: 'Ticket fermé',
                                        ar: 'هذه التذكرة مغلقة')),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: FittedBox(
                            child: Text(tr(context,
                                fr: '[Fermer Ticket]', ar: '[إغلاق التذكرة]'))),
                      )),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

void _showActionFailed(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(tr(context,
        fr: 'Échec. Vérifiez votre connexion et réessayez.',
        ar: 'فشلت العملية. تحقق من الاتصال وحاول مجددًا.')),
    backgroundColor: AppColors.error,
  ));
}

class _TicketReplySheet extends StatefulWidget {
  const _TicketReplySheet({required this.ticket});
  final SupportTicket ticket;

  @override
  State<_TicketReplySheet> createState() => _TicketReplySheetState();
}

class _TicketReplySheetState extends State<_TicketReplySheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.ticket.subject,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16)),
        const SizedBox(height: 8),
        for (final m in widget.ticket.conversation)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  m.fromUser
                      ? Icons.person_rounded
                      : Icons.support_agent_rounded,
                  size: 14,
                  color:
                      m.fromUser ? AppColors.textSecondary : AppColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(m.text,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13)),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        if (widget.ticket.status == 'resolved')
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              tr(context, fr: 'Ticket fermé', ar: 'هذه التذكرة مغلقة'),
              style: const TextStyle(
                  color: AppColors.error, fontWeight: FontWeight.w800),
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: 'AlloService',
                    hintStyle: TextStyle(color: AppColors.slate400),
                    filled: true,
                    fillColor: AppColors.slate800,
                  ),
                ),
              ),
              IconButton(
                onPressed: () async {
                  final text = _controller.text.trim();
                  if (text.isEmpty) {
                    return; // reject blank/whitespace-only replies
                  }
                  final ok = await SupportStore.addMessage(
                    widget.ticket.id,
                    ChatMsg(
                      text: text,
                      fromUser: false,
                      time: 'admin',
                    ),
                  );
                  if (!context.mounted) return;
                  if (!ok) {
                    _showActionFailed(context);
                    return;
                  }
                  _controller.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.send_rounded, color: AppColors.success),
              ),
            ],
          ),
      ],
    );
  }
}

// TAB 4 — CLIENTS (management + suspension)
class _ClientsTab extends StatelessWidget {
  const _ClientsTab({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<UserModel>>(
      valueListenable: UserStore.registeredClients,
      builder: (_, clients, __) {
        final q = query.toLowerCase();
        final filtered = clients.where((c) {
          if (q.isEmpty) return true;
          return c.name.toLowerCase().contains(q) ||
              c.phone.contains(q) ||
              c.id.toLowerCase().contains(q);
        }).toList();
        if (filtered.isEmpty) {
          return _EmptyView(
            icon: Icons.people_outline_rounded,
            message: tr(context, fr: 'Aucun client', ar: 'لا عملاء'),
          );
        }
        return ValueListenableBuilder<List<String>>(
          // Reactive suspension: rebuilds the list the instant any client is
          // banned/unbanned, so the Suspendre/Réactiver toggles reflect the
          // new state immediately (no pull-to-refresh required).
          valueListenable: AdminStore.suspendedClients,
          builder: (_, suspended, __) => ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) =>
                _ClientCard(client: filtered[i], suspendedIds: suspended),
          ),
        );
      },
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.client, required this.suspendedIds});
  final UserModel client;
  final List<String> suspendedIds;

  @override
  Widget build(BuildContext context) {
    final s = suspendedIds.contains(client.id);
    final orders = RequestStore.requests.value
        .where((r) => r.customerId == client.id)
        .length;
    void snap(String fr, String ar) => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(context, fr: fr, ar: ar))));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primarySurface,
                child: Text(
                  client.name.isNotEmpty ? client.name[0].toUpperCase() : '?',
                  style: const TextStyle(
                      color: AppColors.primary, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(client.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                    Text(
                      '${client.phone} • ${client.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              _Chip(
                label:
                    tr(context, fr: 'Commandes: $orders', ar: 'طلبات: $orders'),
                color: AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: s
                      ? null
                      : () async {
                          final ok = await AdminStore.suspendClient(client.id);
                          if (!context.mounted) return;
                          if (!ok) {
                            _showActionFailed(context);
                            return;
                          }
                          snap('Client suspendu: ${client.name}',
                              'تم تجميد حساب ${client.name}');
                        },
                  icon: const Icon(Icons.ac_unit_rounded, size: 15),
                  label: Text(tr(context, fr: 'Suspendre', ar: 'تجميد'),
                      style: const TextStyle(fontSize: 11.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: !s
                      ? null
                      : () async {
                          final ok =
                              await AdminStore.reactivateClient(client.id);
                          if (!context.mounted) return;
                          if (!ok) {
                            _showActionFailed(context);
                            return;
                          }
                          snap('Client réactivé: ${client.name}',
                              'تم إعادة تفعيل ${client.name}');
                        },
                  icon: const Icon(Icons.restart_alt_rounded, size: 15),
                  label: Text(tr(context, fr: 'Réactiver', ar: 'إعادة تفعيل'),
                      style: const TextStyle(fontSize: 11.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// TAB 5 — PARAMÈTRES & BROADCAST
class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _broadcastController = TextEditingController();
  String _broadcastTarget = 'clients';

  @override
  void dispose() {
    _broadcastController.dispose();
    super.dispose();
  }

  Future<void> _sendBroadcast() async {
    final text = _broadcastController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(tr(context, fr: 'Écrivez un message', ar: 'اكتب رسالة أولاً')),
      ));
      return;
    }

    try {
      // 1. Send actual push notification via Supabase Edge Function
      final response = await Supabase.instance.client.functions.invoke(
        'broadcast-notification',
        body: {
          'title': '📣 AlloService',
          'body': text,
          'target': _broadcastTarget, // 'clients' or 'pros'
        },
      );

      // OneSignal answers with an `id` only when something was really sent.
      final data = response.data;
      if (data is! Map || '${data['id'] ?? ''}'.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context,
              fr: 'Notification non envoyée (aucun destinataire ou service refusé).',
              ar: 'لم يُرسل الإشعار (لا يوجد مستلمون أو رُفض الطلب).')),
          backgroundColor: AppColors.error,
        ));
        return;
      }

      // 2. Also save to local NotificationStore for in-app history
      final targetRole = _broadcastTarget == 'pros' ? 'professional' : 'client';
      NotificationStore.add(NotificationModel(
        id: '${DateTime.now().millisecondsSinceEpoch}_broadcast',
        title:
            '📣 AlloService', // N7ina el tr hna 5ater nafs el kelma f el 2 langues
        message: text,
        type: 'system',
        recipientId: 'all',
        targetRole: targetRole,
        createdAt: DateTime.now(),
      ));

      _broadcastController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context,
              fr: 'Notification envoyée 🚀', ar: 'تم إرسال الإشعار 🚀')),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr(context, fr: 'Erreur: $e', ar: 'خطأ: $e')),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(tr(context, fr: '📢 Diffusion / Broadcast', ar: '📢 إشعار جماعي'),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Row(
          children: [
            ChoiceChip(
              label:
                  Text(tr(context, fr: 'Tous les Clients', ar: 'كل العملاء')),
              selected: _broadcastTarget == 'clients',
              onSelected: (_) => setState(() => _broadcastTarget = 'clients'),
              selectedColor: AppColors.secondary,
              labelStyle: TextStyle(
                  color: _broadcastTarget == 'clients'
                      ? Colors.white
                      : AppColors.slate400),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(tr(context, fr: 'Tous les Pros', ar: 'كل الحرفيين')),
              selected: _broadcastTarget == 'pros',
              onSelected: (_) => setState(() => _broadcastTarget = 'pros'),
              selectedColor: AppColors.secondary,
              labelStyle: TextStyle(
                  color: _broadcastTarget == 'pros'
                      ? Colors.white
                      : AppColors.slate400),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _broadcastController,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: tr(context, fr: 'Votre message…', ar: 'رسالتك…'),
            hintStyle: const TextStyle(color: AppColors.slate400),
            filled: true,
            fillColor: AppColors.slate800,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _sendBroadcast,
            icon: const Icon(Icons.send_rounded),
            label: Text(tr(context, fr: 'Envoyer 🚀', ar: 'إرسال 🚀'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _Card(
          title: tr(context,
              fr: '💰 Récapitulatif recettes cash', ar: '💰 ملخص مداخيل الكاش'),
          body: ValueListenableBuilder<List<PendingProModel>>(
            valueListenable: AdminStore.pendingPros,
            builder: (_, list, __) {
              final paid = list.where((p) => p.isPaid).length;
              return Text(
                '$paid ${tr(context, fr: 'abonnements actifs', ar: 'اشتراك نشط')}'
                ' × 15 DT = $paid×15 = ${paid * 15} DT',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        _Card(
          title: tr(context,
              fr: 'Fermeture du chat après le rendez-vous',
              ar: 'إغلاق المحادثة بعد الموعد'),
          body: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final days in const [2, 3, 4, 7])
                ChoiceChip(
                  label: Text(tr(context, fr: '$days jours', ar: '$days أيام')),
                  showCheckmark: false,
                  selected: ChatStore.expiryHours == days * 24,
                  onSelected: (_) async {
                    final ok = await ChatSettingsRepository.save(days * 24);
                    if (!context.mounted) return;
                    setState(() {});
                    if (!ok) _showActionFailed(context);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Card(
          title: tr(context, fr: 'Gestion', ar: 'التسيير'),
          body: Column(
            children: [
              for (final (icon, fr, ar, page)
                  in <(IconData, String, String, Widget)>[
                (
                  Icons.bar_chart_rounded,
                  'Statistiques',
                  'الإحصائيات',
                  const DetailedStatisticsScreen()
                ),
                (
                  Icons.category_rounded,
                  'Catégories et services',
                  'الفئات والخدمات',
                  const CategoryManagementScreen()
                ),
                (
                  Icons.checkroom_rounded,
                  'Uniformes',
                  'الأزياء الموحّدة',
                  const UniformManagementScreen()
                ),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(icon, color: AppColors.secondary),
                  title: Text(tr(context, fr: fr, ar: ar),
                      style: const TextStyle(color: Colors.white)),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.slate400),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => page)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _Card(
          title: 'Session',
          body: Align(
            alignment: AlignmentDirectional.center,
            child: LogoutTile(),
          ),
        ),
      ],
    );
  }
}

/// Simple titled card used inside admin Settings.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate800,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            body,
          ],
        ),
      ),
    );
  }
}
