import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// The three choices of a quick request, each in its own bottom sheet. They
/// answer `null` when the sheet is closed without choosing.

Future<ServiceItem?> pickService(BuildContext context) =>
    _show(context, const _ServiceSheet());

Future<TunisianLocation?> pickGovernorate(BuildContext context,
        {TunisianLocation? selected}) =>
    _show(context, _GovernorateSheet(selected: selected));

Future<DateTime?> pickSlot(BuildContext context, {DateTime? initial}) =>
    _show(context, _SlotSheet(initial: initial), tall: false);

Future<T?> _show<T>(BuildContext context, Widget sheet, {bool tall = true}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          tall ? FractionallySizedBox(heightFactor: .9, child: sheet) : sheet,
    );

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
}

class _ServiceSheet extends StatefulWidget {
  const _ServiceSheet();

  @override
  State<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends State<_ServiceSheet> {
  String _query = '';

  /// "Électricien" is found by "elec".
  static String _plain(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ûù]'), 'u')
      .replaceAll('ç', 'c');

  @override
  Widget build(BuildContext context) {
    final query = _plain(_query);
    bool shown(ServiceItem s) =>
        query.isEmpty ||
        _plain(s.nameFr).contains(query) ||
        s.nameAr.contains(query);

    // A category heading, then its services.
    final rows = <Object>[
      for (final c in AppServicesCatalog.categories)
        if (AppServicesCatalog.byCategory(c.id).where(shown).toList()
            case final services when services.isNotEmpty) ...[
          c,
          ...services,
        ],
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          _Title(tr(context,
              fr: 'De quel service avez-vous besoin ?',
              ar: 'ما الخدمة التي تحتاجها؟')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText:
                    tr(context, fr: 'Plombier, ménage…', ar: 'سباك، تنظيف…'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      tr(context,
                          fr: 'Aucun service trouvé', ar: 'لا توجد خدمة'),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) => switch (rows[i]) {
                      final ServiceCategoryData c => Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                          child: Text(
                            tr(context, fr: c.nameFr, ar: c.nameAr),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      final ServiceItem s => ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 20),
                          leading: Image.asset(
                            s.imagePath,
                            width: 32,
                            height: 32,
                            errorBuilder: (_, __, ___) =>
                                Icon(s.icon, color: AppColors.primary),
                          ),
                          title: Text(tr(context, fr: s.nameFr, ar: s.nameAr)),
                          onTap: () => Navigator.pop(context, s),
                        ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _GovernorateSheet extends StatelessWidget {
  const _GovernorateSheet({this.selected});

  final TunisianLocation? selected;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          _Title(
              tr(context, fr: 'Dans quel gouvernorat ?', ar: 'في أي ولاية؟')),
          Expanded(
            child: ListView(
              children: [
                for (final l in TunisianLocations.locations)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text(
                        tr(context, fr: l.governorateFr, ar: l.governorateAr)),
                    trailing: l.key == selected?.key
                        ? const Icon(Icons.check_rounded,
                            color: AppColors.primary)
                        : null,
                    onTap: () => Navigator.pop(context, l),
                  ),
              ],
            ),
          ),
        ],
      );
}

class _SlotSheet extends StatefulWidget {
  const _SlotSheet({this.initial});

  final DateTime? initial;

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late DateTime? _date = widget.initial;
  late TimeOfDay? _time =
      widget.initial == null ? null : TimeOfDay.fromDateTime(widget.initial!);

  void _setDate(DateTime day) => setState(() {
        _date = day;
        // The hour already chosen may be over on the new day.
        if (_time case final time?
            when !SlotPicker.isOpen(day, time.hour, DateTime.now())) {
          _time = null;
        }
      });

  Future<void> _otherDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (day != null && mounted) _setDate(day);
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final time = _time;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 20),
      child: Column(
        children: [
          _Title(tr(context, fr: 'Quand ?', ar: 'متى؟')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SlotPicker(
              date: date,
              time: time,
              onDate: _setDate,
              onTime: (t) => setState(() => _time = t),
              onOtherDate: _otherDate,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: ElevatedButton(
              onPressed: date == null || time == null
                  ? null
                  : () => Navigator.pop(
                      context,
                      DateTime(date.year, date.month, date.day, time.hour,
                          time.minute)),
              child: Text(tr(context, fr: 'Valider', ar: 'تأكيد')),
            ),
          ),
        ],
      ),
    );
  }
}
