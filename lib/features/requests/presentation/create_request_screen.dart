import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/services_catalog.dart';
import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/location/location_service.dart';
import 'package:allo_service_pro/core/services/document_media_service.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/auth/application/user_store.dart';
import 'package:allo_service_pro/features/professionals/data/professionals_repository.dart';
import 'package:allo_service_pro/features/requests/application/order_photo_service.dart';
import 'package:allo_service_pro/features/requests/application/request_store.dart';
import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/features/requests/presentation/confirm_request_screen.dart';
import 'package:allo_service_pro/features/requests/presentation/widgets/slot_picker.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/app_image.dart';
import 'package:allo_service_pro/shared/widgets/section_title.dart';

class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({
    super.key,
    required this.serviceTitleFr,
    required this.serviceTitleAr,
    required this.professionalId,
    required this.professionalName,
  })  : service = null,
        governorate = null,
        slot = null;

  /// The request goes to every professional of [service] in [governorate], at
  /// the time already chosen, instead of one of them.
  CreateRequestScreen.open({
    super.key,
    required ServiceItem this.service,
    required TunisianLocation this.governorate,
    required DateTime this.slot,
  })  : serviceTitleFr = service.nameFr,
        serviceTitleAr = service.nameAr,
        professionalId = '',
        professionalName = '';

  final String serviceTitleFr;
  final String serviceTitleAr;
  final String professionalId;
  final String professionalName;

  final ServiceItem? service;
  final TunisianLocation? governorate;
  final DateTime? slot;

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _addressController = TextEditingController();
  final _messageController = TextEditingController();
  late DateTime? _selectedDate = widget.slot;
  late TimeOfDay? _selectedTime =
      widget.slot == null ? null : TimeOfDay.fromDateTime(widget.slot!);
  final List<String> _photos = [];

  /// Services to choose from when the professional offers several and the
  /// client came through the profile rather than through one service.
  late final List<({String fr, String ar})> _services = _resolveServices();
  ({String fr, String ar})? _service;

  List<({String fr, String ar})> _resolveServices() {
    final pro = ProfessionalsRepository.byId(widget.professionalId);
    if (pro == null ||
        pro.servicesFr.length < 2 ||
        widget.serviceTitleFr != pro.professionFr) {
      return const [];
    }
    return [
      for (var i = 0; i < pro.servicesFr.length; i++)
        (
          fr: pro.servicesFr[i],
          ar: i < pro.servicesAr.length ? pro.servicesAr[i] : pro.servicesFr[i],
        ),
    ];
  }

  /// The time was chosen before a quick request gets here.
  int get _offset => widget.slot != null
      ? -1
      : _services.isEmpty
          ? 0
          : 1;

  @override
  void initState() {
    super.initState();
    _autoFillAddress();
  }

  /// Whether the manual-entry SnackBar was already shown for this screen.
  bool _manualNoticeShown = false;

  /// The professionals reached are those of the chosen governorate: an address
  /// found somewhere else would send one of them to the wrong place.
  bool _isElsewhere(String address) {
    final chosen = widget.governorate;
    if (chosen == null) return false;
    final found = TunisianLocations.fromAddress(address);
    return found != null && found.key != chosen.key;
  }

  /// GPS auto-fill: prefill the address from the resolved location and
  /// keep listening in case the startup detection completes while this
  /// screen is open. The user can always edit/overwrite manually.
  void _autoFillAddress() {
    final detected = LocationService.resolvedAddress.value;
    if (detected != null &&
        !_isElsewhere(detected) &&
        _addressController.text.trim().isEmpty) {
      _addressController.text = detected;
    }
    LocationService.resolvedAddress.addListener(_onAddressResolved);
    LocationService.manualFallbackNotice.addListener(_onManualFallbackNotice);
    LocationService.instance.ensureDetected();
  }

  /// Real GPS fetch triggered by the "Position actuelle" button:
  /// full permission pipeline + reverse geocoding. On failure the field
  /// stays EMPTY for manual typing and the fallback SnackBar appears —
  /// NEVER a hardcoded address.
  Future<void> _useCurrentLocation() async {
    final address = await LocationService.instance.requestFreshLocation();
    if (!mounted) return;
    if (address != null && _isElsewhere(address)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,
            fr: "Votre position n'est pas dans le gouvernorat choisi. Écrivez l'adresse où se fera le service.",
            ar: 'موقعك ليس في الولاية المختارة. اكتب عنوان مكان الخدمة.')),
      ));
      return;
    }
    if (address != null && address.isNotEmpty) {
      setState(() {
        _addressController.text = address;
        LocationService.resolvedAddress.value = address;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(
            context,
            fr: 'Localisation indisponible — vous pouvez saisir votre adresse manuellement.',
            ar: 'الموقع غير متاح — يمكنك كتابة العنوان يدوياً.',
          )),
        ),
      );
    }
  }

  void _onAddressResolved() {
    final value = LocationService.resolvedAddress.value;
    if (value == null || !mounted || _isElsewhere(value)) return;
    if (_addressController.text.trim().isEmpty) {
      setState(() => _addressController.text = value);
    }
  }

  /// Denial fallback UX: when location is unavailable (permission denied
  /// or GPS off) show one clean SnackBar and leave the field open for
  /// manual typing — never block or crash.
  void _onManualFallbackNotice() {
    if (_manualNoticeShown || !mounted) return;
    if (!LocationService.manualFallbackNotice.value) return;
    if (LocationService.resolvedAddress.value != null) return;
    _manualNoticeShown = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(
          context,
          fr: 'Localisation indisponible — vous pouvez saisir votre adresse manuellement.',
          ar: 'الموقع غير متاح — يمكنك كتابة العنوان يدوياً.',
        )),
      ),
    );
  }

  @override
  void dispose() {
    LocationService.resolvedAddress.removeListener(_onAddressResolved);
    LocationService.manualFallbackNotice
        .removeListener(_onManualFallbackNotice);
    _addressController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (result != null) _selectDate(result);
  }

  void _selectDate(DateTime day) => setState(() {
        _selectedDate = day;
        // A slot already chosen may be over on the new day.
        final time = _selectedTime;
        if (time != null &&
            !SlotPicker.isOpen(day, time.hour, DateTime.now())) {
          _selectedTime = null;
        }
      });

  Future<void> _addPhoto() async {
    final fromCamera = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(
                  tr(sheetContext, fr: 'Prendre une photo', ar: 'التقاط صورة')),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: Text(tr(sheetContext,
                  fr: 'Choisir dans la galerie', ar: 'اختيار من المعرض')),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
          ],
        ),
      ),
    );
    if (fromCamera == null) return;
    final path =
        await DocumentMediaService.pickWorkPhoto(fromCamera: fromCamera);
    if (path == null || !mounted) return;
    setState(() => _photos.add(path));
  }

  Widget _photoTile(String path) => Stack(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: AppImage(path, borderRadius: BorderRadius.circular(12)),
          ),
          PositionedDirectional(
            top: 0,
            end: 0,
            child: IconButton(
              tooltip: tr(context, fr: 'Retirer', ar: 'إزالة'),
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _photos.remove(path)),
              icon: const Icon(Icons.cancel_rounded, color: Colors.white),
            ),
          ),
        ],
      );

  void _continue() {
    if (_services.isNotEmpty && _service == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,
            fr: 'Choisissez le service dont vous avez besoin.',
            ar: 'اختر الخدمة التي تحتاجها.')),
      ));
      return;
    }
    if (_selectedDate == null ||
        _selectedTime == null ||
        _addressController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context,
              fr: 'Choisissez un jour, une heure et une adresse.',
              ar: 'اختر اليوم والساعة والعنوان.')),
        ),
      );
      return;
    }

    final dt = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );

    // Phase 3K: capture the auth identity of the professional this request
    // is addressed to — resolved from the SAME id stored on the draft, so
    // the uid can never belong to a different pro than `professionalId`.
    // Mock catalog entries resolve to null (their `authUid` has been null
    // since Phase 3J); an unknown id also yields null, never a foreign uid.
    final resolvedAuthUid =
        ProfessionalsRepository.byId(widget.professionalId)?.authUid;

    final draft = ServiceRequest(
      // Phase 3L: `orders.id` is a uuid — mint an RFC-4122 v4 id (the same
      // helper the RE-KEY seam uses), never a millisecond stamp.
      id: RequestStore.newClientId(),
      serviceTitleFr: _service?.fr ?? widget.serviceTitleFr,
      serviceTitleAr: _service?.ar ?? widget.serviceTitleAr,
      professionalId: widget.professionalId,
      professionalAuthUid: resolvedAuthUid,
      professionalName: widget.professionalName,
      customerName: UserStore.displayName,
      customerId: UserStore.user.value?.id ?? '',
      dateTime: dt,
      address: _addressController.text.trim(),
      message: _messageController.text.trim(),
      photoPaths: List.from(_photos),
      createdAt: DateTime.now(),
      governorate: widget.governorate?.governorateFr,
      serviceId: widget.service?.id,
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ConfirmRequestScreen(request: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(tr(context, fr: 'Votre demande', ar: 'طلبك'),
            style: const TextStyle(color: AppColors.textPrimary)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_services.isNotEmpty) ...[
                SectionTitle(
                    title: tr(context, fr: '1. Service', ar: '1. الخدمة')),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _services)
                      ChoiceChip(
                        label: Text(tr(context, fr: s.fr, ar: s.ar)),
                        selected: _service == s,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.border),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _service == s
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                        onSelected: (_) => setState(() => _service = s),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
              if (widget.slot case final slot?)
                _QuickSummary(
                  service: tr(context,
                      fr: widget.serviceTitleFr, ar: widget.serviceTitleAr),
                  details: '${tr(
                    context,
                    fr: widget.governorate!.governorateFr,
                    ar: widget.governorate!.governorateAr,
                  )} · ${SlotPicker.label(context, slot)}',
                )
              else ...[
                SectionTitle(
                    title: tr(context,
                        fr: '${1 + _offset}. Horaire',
                        ar: '${1 + _offset}. الموعد')),
                const SizedBox(height: 12),
                SlotPicker(
                  date: _selectedDate,
                  time: _selectedTime,
                  onDate: _selectDate,
                  onTime: (t) => setState(() => _selectedTime = t),
                  onOtherDate: _pickDate,
                ),
              ],
              const SizedBox(height: 24),
              SectionTitle(
                  title: tr(context,
                      fr: '${2 + _offset}. Lieu',
                      ar: '${2 + _offset}. المكان')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _useCurrentLocation,
                icon: const Icon(Icons.my_location_rounded,
                    color: AppColors.secondary),
                label: Text(
                    tr(context, fr: 'Position actuelle', ar: 'الموقع الحالي'),
                    style: const TextStyle(color: AppColors.textPrimary)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.secondary,
                  side: const BorderSide(color: AppColors.secondary),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _addressController,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: tr(context,
                      fr: 'Où se fera le service ?', ar: 'أين ستتم الخدمة؟'),
                  prefixIcon: const Icon(Icons.location_on_rounded,
                      color: AppColors.primary),
                  helperText: widget.slot == null
                      ? null
                      : tr(context,
                          fr: 'Visible seulement par le pro qui accepte.',
                          ar: 'لا يراه إلا المحترف الذي يقبل.'),
                ),
              ),
              const SizedBox(height: 24),
              SectionTitle(
                  title: tr(context,
                      fr: '${3 + _offset}. Message',
                      ar: '${3 + _offset}. رسالة')),
              const SizedBox(height: 12),
              TextField(
                controller: _messageController,
                maxLines: 4,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: tr(
                    context,
                    fr: 'Décrivez brièvement votre besoin…',
                    ar: 'صف احتياجك باختصار…',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SectionTitle(
                  title: tr(context,
                      fr: '${4 + _offset}. Photos (optionnel)',
                      ar: '${4 + _offset}. صور (اختياري)')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _photos.length >= OrderPhotoService.maxPhotos
                    ? null
                    : _addPhoto,
                icon: const Icon(Icons.add_a_photo_rounded),
                label: Text(
                    tr(context, fr: 'Ajouter des photos', ar: 'إضافة صور')),
              ),
              if (_photos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final p in _photos) _photoTile(p)],
                ),
              ],
              const SizedBox(height: 32),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _continue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                  ),
                  child: Text(tr(context, fr: 'Continuer', ar: 'متابعة')),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// What was chosen on the home page, reminded above the last step.
class _QuickSummary extends StatelessWidget {
  const _QuickSummary({required this.service, required this.details});

  final String service;
  final String details;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primarySurface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.bolt_rounded, color: AppColors.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(service,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(details,
                      style: const TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
}
