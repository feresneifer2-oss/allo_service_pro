import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/data/tunisian_locations.dart';
import 'package:allo_service_pro/core/services/document_media_service.dart';
import 'package:allo_service_pro/core/services/supabase_storage_service.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/features/admin/application/admin_store.dart';
import 'package:allo_service_pro/features/auth/application/supabase_auth_service.dart';
import 'package:allo_service_pro/features/auth/data/profile_repository.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/document_image.dart';

/// What an approved professional may change alone: description, price, zones
/// and work photos. The trade and the documents stay with the administrator.
class EditProProfileScreen extends StatefulWidget {
  const EditProProfileScreen({super.key});

  @override
  State<EditProProfileScreen> createState() => _EditProProfileScreenState();
}

class _EditProProfileScreenState extends State<EditProProfileScreen> {
  static const int _maxPhotos = 10;

  final _bio = TextEditingController();
  String _pricingType = 'fixed';
  double _price = 50;

  /// French names, in the order chosen: clients see the first one.
  List<String> _zones = [];
  List<String> _photos = [];

  /// Files to delete once the server no longer lists them.
  final List<String> _removed = [];

  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = SupabaseAuthService.currentUserId;
    final row = uid == null
        ? null
        : await ProfileRepository.fetchOwnProfessionalStatus(id: uid);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = row == null || row.isEmpty;
      if (_failed) return;
      _bio.text = (row!['bio'] as String?) ?? '';
      _pricingType = (row['pricing_type'] as String?) ?? 'fixed';
      final price = (row['price_from'] as num?)?.toDouble() ?? 0;
      if (price > 0) _price = price;
      _zones = [...?(row['zones'] as List?)?.whereType<String>()];
      _photos = [...?(row['work_images'] as List?)?.whereType<String>()];
    });
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: AppColors.error));

  Future<void> _addPhoto(bool fromCamera) async {
    final uid = SupabaseAuthService.currentUserId;
    final path =
        await DocumentMediaService.pickWorkPhoto(fromCamera: fromCamera);
    if (path == null || uid == null || !mounted) return;
    setState(() => _busy = true);
    final remote = await SupabaseStorageService.uploadDocument(uid, File(path),
        kind: 'work');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (remote != null) _photos.add(remote);
    });
    if (remote == null) {
      _say(tr(context,
          fr: 'Envoi de la photo impossible. Réessayez.',
          ar: 'تعذّر إرسال الصورة. حاول مجددًا.'));
    }
  }

  Future<void> _save() async {
    if (_zones.isEmpty) {
      _say(tr(context,
          fr: 'Choisissez au moins un gouvernorat.',
          ar: 'اختر ولاية واحدة على الأقل.'));
      return;
    }
    setState(() => _busy = true);
    final ok = await ProfileRepository.updateOwnProfessionalProfile(
      bio: _bio.text,
      pricingType: _pricingType,
      priceFrom: _pricingType == 'quote' ? null : _price.round(),
      zones: _zones,
      workImages: _photos,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      _say(tr(context,
          fr: 'Modification impossible. Vérifiez votre connexion et réessayez.',
          ar: 'تعذّر التعديل. تحقق من الاتصال وحاول مجددًا.'));
      return;
    }
    for (final path in _removed) {
      unawaited(SupabaseStorageService.deleteDocument(path));
    }
    unawaited(AdminStore.hydrateApprovedProsFromSupabase());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          tr(context, fr: 'Profil mis à jour', ar: 'تم تحديث الملف المهني')),
    ));
    Navigator.pop(context);
  }

  Widget _title(String fr, String ar) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(tr(context, fr: fr, ar: ar),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      );

  ChoiceChip _priceChip(String value, String fr, String ar) => ChoiceChip(
        label: Text(tr(context, fr: fr, ar: ar)),
        selected: _pricingType == value,
        showCheckmark: false,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
          color: _pricingType == value ? Colors.white : AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) => setState(() => _pricingType = value),
      );

  Widget _photo(String path) => SizedBox.square(
        key: ValueKey(path),
        dimension: 96,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: DocumentImage(path),
            ),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: IconButton.filled(
                tooltip: tr(context, fr: 'Retirer', ar: 'إزالة'),
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(backgroundColor: AppColors.error),
                iconSize: 16,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _photos.remove(path);
                          _removed.add(path);
                        }),
              ),
            ),
          ],
        ),
      );

  Widget _form() {
    final sliderMax = _price > 300 ? _price : 300.0;
    final suffix = _pricingType == 'hourly' ? 'DT/h' : 'DT';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        _title('Description', 'الوصف'),
        TextField(
          controller: _bio,
          maxLines: 4,
          maxLength: 500,
          decoration: InputDecoration(
            hintText: tr(context,
                fr: 'Décrivez vos services, spécialités, matériel…',
                ar: 'صف خدماتك، أسلوب عملك، الأدوات التي تستعملها...'),
          ),
        ),
        _title('Tarif', 'السعر'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          _priceChip('fixed', 'Prix fixe', 'سعر ثابت'),
          _priceChip('hourly', "À l'heure", 'بالساعة'),
          _priceChip('quote', 'Sur devis', 'حسب الطلب'),
        ]),
        if (_pricingType != 'quote') ...[
          const SizedBox(height: 12),
          Text(
            tr(context,
                fr: 'À partir de ${_price.round()} $suffix',
                ar: 'ابتداءً من ${_price.round()} د.ت${_pricingType == 'hourly' ? ' / ساعة' : ''}'),
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.secondary),
          ),
          Slider(
            value: _price.clamp(10, sliderMax),
            min: 10,
            max: sliderMax,
            divisions: (sliderMax - 10) ~/ 10,
            activeColor: AppColors.secondary,
            onChanged: (v) => setState(() => _price = v),
          ),
        ],
        _title('Zones de service', 'مناطق الخدمة'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final l in TunisianLocations.locations)
              FilterChip(
                label:
                    Text(tr(context, fr: l.governorateFr, ar: l.governorateAr)),
                selected: _zones.contains(l.governorateFr),
                onSelected: (on) => setState(() => on
                    ? _zones.add(l.governorateFr)
                    : _zones.remove(l.governorateFr)),
              ),
          ],
        ),
        _title('Photos de vos travaux', 'صور أعمالك'),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final p in _photos) _photo(p),
        ]),
        if (_photos.length < _maxPhotos) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _addPhoto(true),
              icon: const Icon(Icons.photo_camera_rounded),
              label: Text(tr(context, fr: 'Caméra', ar: 'الكاميرا')),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _addPhoto(false),
              icon: const Icon(Icons.photo_library_rounded),
              label: Text(tr(context, fr: 'Galerie', ar: 'المعرض')),
            ),
          ]),
        ],
        const SizedBox(height: 28),
        ElevatedButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4))
              : Text(tr(context, fr: 'Enregistrer', ar: 'حفظ')),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(tr(context, fr: 'Modifier mon profil', ar: 'تعديل ملفي')),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? Center(
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() => _loading = true);
                        unawaited(_load());
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(tr(context,
                          fr: 'Chargement impossible. Réessayer',
                          ar: 'تعذّر التحميل. أعد المحاولة')),
                    ),
                  )
                : _form(),
      ),
    );
  }
}
