import 'package:flutter/material.dart';

/// A service category of the Allo Service catalog.
class ServiceCategoryData {
  final String id;
  final String nameFr;
  final String nameAr;

  /// Fallback icon when the category PNG asset is missing.
  final IconData icon; // ← added (Phase 6-2c-1A)

  const ServiceCategoryData({
    required this.id,
    required this.nameFr,
    required this.nameAr,
    required this.icon,
  });
}

/// A single bookable service of the catalog.
class ServiceItem {
  final String id;
  final String nameAr;
  final String nameFr;
  final String categoryId;

  /// Local asset path (French slug — may differ from [id]):
  /// `assets/services/<slug>.png`.
  ///
  /// Files are auto-generated (Icons8 CDN); when a file is missing at
  /// runtime the UI falls back to [icon].
  final String imagePath;
  final IconData icon;

  const ServiceItem({
    required this.id,
    required this.nameAr,
    required this.nameFr,
    required this.categoryId,
    required this.imagePath,
    required this.icon,
  });
}

/// Full Allo Service catalog: 11 categories · 99 services.
///
/// One catalog, one source of truth: service and category ids are the
/// English canonical vocabulary (`home:mason`, `education:tutor`, …);
/// [ServiceItem.imagePath] keeps the French asset slugs
/// (`assets/services/macon.png`), unchanged. No other id catalog exists.
class AppServicesCatalog {
  AppServicesCatalog._();

  /// Built-in catalog with the administrator's edits ([applyOverrides]).
  static List<ServiceCategoryData> categories = _builtInCategories;
  static List<ServiceItem> services = _builtInServices;

  /// Categories the home grid shows by id: they can be renamed, not removed.
  static const Set<String> protectedCategoryIds = {
    'home',
    'auto',
    'health',
    'beauty',
    'education',
    'tech',
  };

  /// Rebuilds the catalog: built-ins + [rows] of `catalog_entries`. A row
  /// renames a built-in, adds a new entry, or hides one (`deleted`).
  static void applyOverrides(List<Map<String, dynamic>> rows) {
    final cats = {for (final c in _builtInCategories) c.id: c};
    final items = {for (final s in _builtInServices) s.id: s};
    for (final r in rows) {
      final id = '${r['id']}';
      final fr = '${r['name_fr'] ?? ''}';
      final ar = '${r['name_ar'] ?? ''}';
      final deleted = r['deleted'] == true;
      if (r['kind'] == 'category') {
        final old = cats[id];
        if (deleted) {
          if (protectedCategoryIds.contains(id)) continue;
          cats.remove(id);
          items.removeWhere((_, s) => s.categoryId == id);
        } else {
          cats[id] = ServiceCategoryData(
            id: id,
            nameFr: fr,
            nameAr: ar,
            icon: old?.icon ?? Icons.category_rounded,
          );
        }
      } else if (r['kind'] == 'service') {
        final old = items[id];
        if (deleted) {
          items.remove(id);
        } else {
          items[id] = ServiceItem(
            id: id,
            categoryId: '${r['category_id'] ?? old?.categoryId ?? ''}',
            nameFr: fr,
            nameAr: ar,
            imagePath: old?.imagePath ?? '',
            icon: old?.icon ?? Icons.build_rounded,
          );
        }
      }
    }
    categories = List.unmodifiable(cats.values);
    services = List.unmodifiable(items.values);
  }

  static const List<ServiceCategoryData> _builtInCategories = [
    ServiceCategoryData(
        id: 'home',
        nameFr: 'Maison',
        nameAr: 'المنزل',
        icon: Icons.home_rounded),
    ServiceCategoryData(
        id: 'auto',
        nameFr: 'Auto',
        nameAr: 'السيارة',
        icon: Icons.directions_car_rounded),
    ServiceCategoryData(
        id: 'health',
        nameFr: 'Santé',
        nameAr: 'الصحة',
        icon: Icons.health_and_safety_rounded),
    ServiceCategoryData(
        id: 'beauty',
        nameFr: 'Beauté',
        nameAr: 'الجمال',
        icon: Icons.brush_rounded),
    ServiceCategoryData(
        id: 'education',
        nameFr: 'Éducation',
        nameAr: 'التعليم',
        icon: Icons.school_rounded),
    ServiceCategoryData(
        id: 'tech',
        nameFr: 'Technologie',
        nameAr: 'التكنولوجيا',
        icon: Icons.computer_rounded),
    ServiceCategoryData(
        id: 'family',
        nameFr: 'Famille',
        nameAr: 'العائلة',
        icon: Icons.family_restroom_rounded),
    ServiceCategoryData(
        id: 'events',
        nameFr: 'Événements',
        nameAr: 'المناسبات',
        icon: Icons.celebration_rounded),
    ServiceCategoryData(
        id: 'transport',
        nameFr: 'Transport',
        nameAr: 'النقل',
        icon: Icons.local_shipping_rounded),
    ServiceCategoryData(
        id: 'business',
        nameFr: 'Business',
        nameAr: 'الأعمال',
        icon: Icons.business_center_rounded),
    ServiceCategoryData(
        id: 'other_services',
        nameFr: 'Autres services',
        nameAr: 'خدمات أخرى',
        icon: Icons.local_laundry_service_rounded),
  ];

  static const List<ServiceItem> _builtInServices = [
    // ── Maison (24) ──
    ServiceItem(
      id: 'mason',
      nameAr: 'بنّاء',
      nameFr: 'Maçon',
      categoryId: 'home',
      imagePath: 'assets/services/macon.png',
      icon: Icons.construction_rounded,
    ),
    ServiceItem(
      id: 'painter',
      nameAr: 'دهّان',
      nameFr: 'Peintre',
      categoryId: 'home',
      imagePath: 'assets/services/peintre.png',
      icon: Icons.format_paint_rounded,
    ),
    ServiceItem(
      id: 'electrician',
      nameAr: 'كهربائي',
      nameFr: 'Électricien',
      categoryId: 'home',
      imagePath: 'assets/services/electricien.png',
      icon: Icons.electrical_services_rounded,
    ),
    ServiceItem(
      id: 'plumber',
      nameAr: 'سبّاك',
      nameFr: 'Plombier',
      categoryId: 'home',
      imagePath: 'assets/services/plombier.png',
      icon: Icons.plumbing_rounded,
    ),
    ServiceItem(
      id: 'ac',
      nameAr: 'تركيب وصيانة المكيفات',
      nameFr: 'Climatisation',
      categoryId: 'home',
      imagePath: 'assets/services/climatisation.png',
      icon: Icons.ac_unit_rounded,
    ),
    ServiceItem(
      id: 'water_heater',
      nameAr: 'صيانة سخان الماء',
      nameFr: 'Chauffe-eau',
      categoryId: 'home',
      imagePath: 'assets/services/chauffe_eau.png',
      icon: Icons.local_fire_department_rounded,
    ),
    ServiceItem(
      id: 'carpenter',
      nameAr: 'نجّار',
      nameFr: 'Menuisier',
      categoryId: 'home',
      imagePath: 'assets/services/menuisier.png',
      icon: Icons.carpenter_rounded,
    ),
    ServiceItem(
      id: 'glazier',
      nameAr: 'تركيب وإصلاح البلور',
      nameFr: 'Vitrier',
      categoryId: 'home',
      imagePath: 'assets/services/vitrier.png',
      icon: Icons.border_all_rounded,
    ),
    ServiceItem(
      id: 'locksmith',
      nameAr: 'فتح الأقفال',
      nameFr: 'Serrurier',
      categoryId: 'home',
      imagePath: 'assets/services/serrurier.png',
      icon: Icons.vpn_key_rounded,
    ),
    ServiceItem(
      id: 'cleaner',
      nameAr: 'تنظيف المنازل',
      nameFr: 'Ménage',
      categoryId: 'home',
      imagePath: 'assets/services/menage.png',
      icon: Icons.cleaning_services_rounded,
    ),
    ServiceItem(
      id: 'sofa_cleaning',
      nameAr: 'تنظيف الكنب',
      nameFr: 'Nettoyage canapés',
      categoryId: 'home',
      imagePath: 'assets/services/nettoyage_canapes.png',
      icon: Icons.weekend_rounded,
    ),
    ServiceItem(
      id: 'pest_control',
      nameAr: 'مكافحة الحشرات',
      nameFr: 'Anti-nuisibles',
      categoryId: 'home',
      imagePath: 'assets/services/anti_nuisibles.png',
      icon: Icons.pest_control_rounded,
    ),
    ServiceItem(
      id: 'gardener',
      nameAr: 'بستاني',
      nameFr: 'Jardinier',
      categoryId: 'home',
      imagePath: 'assets/services/jardinier.png',
      icon: Icons.grass_rounded,
    ),
    ServiceItem(
      id: 'pool',
      nameAr: 'صيانة المسابح',
      nameFr: 'Entretien piscines',
      categoryId: 'home',
      imagePath: 'assets/services/piscine.png',
      icon: Icons.pool_rounded,
    ),
    ServiceItem(
      id: 'window_cleaning',
      nameAr: 'تنظيف النوافذ',
      nameFr: 'Nettoyage vitres',
      categoryId: 'home',
      imagePath: 'assets/services/nettoyage_vitres.png',
      icon: Icons.auto_fix_high_rounded,
    ),
    ServiceItem(
      id: 'moving',
      nameAr: 'نقل الأثاث',
      nameFr: 'Déménagement',
      categoryId: 'home',
      imagePath: 'assets/services/demenagement.png',
      icon: Icons.local_shipping_rounded,
    ),
    ServiceItem(
      id: 'furniture_assembly',
      nameAr: 'تركيب الأثاث',
      nameFr: 'Montage meubles',
      categoryId: 'home',
      imagePath: 'assets/services/montage_meubles.png',
      icon: Icons.build_rounded,
    ),
    ServiceItem(
      id: 'roof_isolation',
      nameAr: 'عزل الأسطح',
      nameFr: 'Étanchéité',
      categoryId: 'home',
      imagePath: 'assets/services/etancheite.png',
      icon: Icons.water_damage_rounded,
    ),
    ServiceItem(
      id: 'parabole',
      nameAr: 'تركيب الأطباق',
      nameFr: 'Installation parabole',
      categoryId: 'home',
      imagePath: 'assets/services/parabole.png',
      icon: Icons.settings_input_antenna_rounded,
    ),
    ServiceItem(
      id: 'cctv',
      nameAr: 'كاميرات المراقبة',
      nameFr: 'Caméras de surveillance',
      categoryId: 'home',
      imagePath: 'assets/services/cameras.png',
      icon: Icons.videocam_rounded,
    ),
    ServiceItem(
      id: 'doors',
      nameAr: 'تركيب الأبواب',
      nameFr: 'Installation portes',
      categoryId: 'home',
      imagePath: 'assets/services/portes.png',
      icon: Icons.meeting_room_rounded,
    ),
    ServiceItem(
      id: 'windows',
      nameAr: 'تركيب النوافذ',
      nameFr: 'Installation fenêtres',
      categoryId: 'home',
      imagePath: 'assets/services/fenetres.png',
      icon: Icons.web_asset_rounded,
    ),
    ServiceItem(
      id: 'plaster',
      nameAr: 'تركيب الجبس والديكور',
      nameFr: 'Plâtrerie & décoration',
      categoryId: 'home',
      imagePath: 'assets/services/platre.png',
      icon: Icons.format_color_fill_rounded,
    ),
    ServiceItem(
      id: 'handyman',
      nameAr: 'عامل صيانة عامة',
      nameFr: 'Handyman',
      categoryId: 'home',
      imagePath: 'assets/services/handyman.png',
      icon: Icons.construction_rounded,
    ),
    ServiceItem(
      id: 'mechanic',
      nameAr: 'ميكانيكي',
      nameFr: 'Mécanicien',
      categoryId: 'auto',
      imagePath: 'assets/services/mecanicien.png',
      icon: Icons.engineering_rounded,
    ),
    ServiceItem(
      id: 'auto_electric',
      nameAr: 'كهربائي سيارات',
      nameFr: 'Électricien auto',
      categoryId: 'auto',
      imagePath: 'assets/services/electricien_auto.png',
      icon: Icons.battery_charging_full_rounded,
    ),
    ServiceItem(
      id: 'bodywork',
      nameAr: 'هيكل سيارات',
      nameFr: 'Tôlier',
      categoryId: 'auto',
      imagePath: 'assets/services/tolier.png',
      icon: Icons.car_repair_rounded,
    ),
    ServiceItem(
      id: 'paint_auto',
      nameAr: 'دهان سيارات',
      nameFr: 'Peinture auto',
      categoryId: 'auto',
      imagePath: 'assets/services/peinture_auto.png',
      icon: Icons.format_paint_rounded,
    ),
    ServiceItem(
      id: 'tires',
      nameAr: 'إطارات',
      nameFr: 'Réparation pneus',
      categoryId: 'auto',
      imagePath: 'assets/services/pneumatique.png',
      icon: Icons.album_rounded,
    ),
    ServiceItem(
      id: 'battery',
      nameAr: 'بطاريات',
      nameFr: 'Remplacement batterie',
      categoryId: 'auto',
      imagePath: 'assets/services/batterie_auto.png',
      icon: Icons.battery_full_rounded,
    ),
    ServiceItem(
      id: 'glass_auto',
      nameAr: 'إصلاح البلور',
      nameFr: 'Vitres / pare-brise',
      categoryId: 'auto',
      imagePath: 'assets/services/vitres_auto.png',
      icon: Icons.blur_on_rounded,
    ),
    ServiceItem(
      id: 'lights',
      nameAr: 'إصلاح الأضواء',
      nameFr: 'Réparation éclairage',
      categoryId: 'auto',
      imagePath: 'assets/services/eclairage_auto.png',
      icon: Icons.wb_incandescent_rounded,
    ),
    ServiceItem(
      id: 'locksmith_auto',
      nameAr: 'مفتاح سيارات',
      nameFr: 'Serrurier automobile',
      categoryId: 'auto',
      imagePath: 'assets/services/serrurier_auto.png',
      icon: Icons.vpn_key_rounded,
    ),
    ServiceItem(
      id: 'ac_auto',
      nameAr: 'صيانة المكيف',
      nameFr: 'Climatisation auto',
      categoryId: 'auto',
      imagePath: 'assets/services/clim_auto.png',
      icon: Icons.ac_unit_rounded,
    ),
    ServiceItem(
      id: 'car_wash',
      nameAr: 'غسل السيارات',
      nameFr: 'Lavage auto',
      categoryId: 'auto',
      imagePath: 'assets/services/lavage_auto.png',
      icon: Icons.local_car_wash_rounded,
    ),
    ServiceItem(
      id: 'polish',
      nameAr: 'تلميع السيارات',
      nameFr: 'Polissage',
      categoryId: 'auto',
      imagePath: 'assets/services/polissage.png',
      icon: Icons.auto_awesome_rounded,
    ),
    ServiceItem(
      id: 'oil',
      nameAr: 'تغيير الزيت',
      nameFr: 'Vidange',
      categoryId: 'auto',
      imagePath: 'assets/services/vidange.png',
      icon: Icons.opacity_rounded,
    ),
    ServiceItem(
      id: 'diagnostic',
      nameAr: 'تشخيص الأعطال',
      nameFr: 'Diagnostic auto',
      categoryId: 'auto',
      imagePath: 'assets/services/diagnostic_auto.png',
      icon: Icons.insights_rounded,
    ),
    ServiceItem(
      id: 'towing',
      nameAr: 'مساعدة على الطريق',
      nameFr: 'Dépannage',
      categoryId: 'auto',
      imagePath: 'assets/services/depannage.png',
      icon: Icons.report_problem_rounded,
    ),
    ServiceItem(
      id: 'gp',
      nameAr: 'طبيب عام',
      nameFr: 'Médecin généraliste',
      categoryId: 'health',
      imagePath: 'assets/services/medecin_generaliste.png',
      icon: Icons.medical_services_rounded,
    ),
    ServiceItem(
      id: 'specialist',
      nameAr: 'طبيب مختص',
      nameFr: 'Médecin spécialiste',
      categoryId: 'health',
      imagePath: 'assets/services/medecin_specialiste.png',
      icon: Icons.local_hospital_rounded,
    ),
    ServiceItem(
      id: 'dentist',
      nameAr: 'طبيب أسنان',
      nameFr: 'Dentiste',
      categoryId: 'health',
      imagePath: 'assets/services/dentiste.png',
      icon: Icons.healing_rounded,
    ),
    ServiceItem(
      id: 'nurse',
      nameAr: 'ممرض',
      nameFr: 'Infirmier',
      categoryId: 'health',
      imagePath: 'assets/services/infirmier.png',
      icon: Icons.vaccines_rounded,
    ),
    ServiceItem(
      id: 'kine',
      nameAr: 'معالج طبيعي',
      nameFr: 'Kiné',
      categoryId: 'health',
      imagePath: 'assets/services/kine.png',
      icon: Icons.accessibility_new_rounded,
    ),
    ServiceItem(
      id: 'psych',
      nameAr: 'نفساني',
      nameFr: 'Psychologue',
      categoryId: 'health',
      imagePath: 'assets/services/psychologue.png',
      icon: Icons.psychology_rounded,
    ),
    ServiceItem(
      id: 'vision',
      nameAr: 'بصريات',
      nameFr: 'Opticien',
      categoryId: 'health',
      imagePath: 'assets/services/opticien.png',
      icon: Icons.visibility_rounded,
    ),
    ServiceItem(
      id: 'pharmacy',
      nameAr: 'صيدلية',
      nameFr: 'Pharmacie',
      categoryId: 'health',
      imagePath: 'assets/services/pharmacie.png',
      icon: Icons.local_pharmacy_rounded,
    ),
    ServiceItem(
      id: 'barber',
      nameAr: 'حلاق رجال',
      nameFr: 'Coiffeur homme',
      categoryId: 'beauty',
      imagePath: 'assets/services/coiffeur_homme.png',
      icon: Icons.content_cut_rounded,
    ),
    ServiceItem(
      id: 'hair_women',
      nameAr: 'حلاقة نساء',
      nameFr: 'Coiffeuse dame',
      categoryId: 'beauty',
      imagePath: 'assets/services/coiffeuse_dame.png',
      icon: Icons.face_retouching_natural_rounded,
    ),
    ServiceItem(
      id: 'nails',
      nameAr: 'عناية بالأظافر',
      nameFr: 'Nail artist',
      categoryId: 'beauty',
      imagePath: 'assets/services/nail_artist.png',
      icon: Icons.brush_rounded,
    ),
    ServiceItem(
      id: 'makeup',
      nameAr: 'مكياج',
      nameFr: 'Makeup artist',
      categoryId: 'beauty',
      imagePath: 'assets/services/makeup_artist.png',
      icon: Icons.palette_rounded,
    ),
    ServiceItem(
      id: 'aesthetic',
      nameAr: 'عناية بالبشرة',
      nameFr: 'Esthéticienne',
      categoryId: 'beauty',
      imagePath: 'assets/services/estheticienne.png',
      icon: Icons.spa_rounded,
    ),
    ServiceItem(
      id: 'massage',
      nameAr: 'مساج',
      nameFr: 'Massage',
      categoryId: 'beauty',
      imagePath: 'assets/services/massage.png',
      icon: Icons.self_improvement_rounded,
    ),
    ServiceItem(
      id: 'aesthetic_med',
      nameAr: 'عناية بالجمال',
      nameFr: 'Soins beauté',
      categoryId: 'beauty',
      imagePath: 'assets/services/soins_beaute.png',
      icon: Icons.favorite_rounded,
    ),
    ServiceItem(
      id: 'tutor',
      nameAr: 'أستاذ خصوصي',
      nameFr: 'Professeur particulier',
      categoryId: 'education',
      imagePath: 'assets/services/prof_particulier.png',
      icon: Icons.school_rounded,
    ),
    ServiceItem(
      id: 'languages',
      nameAr: 'أستاذ لغات',
      nameFr: 'Prof de langues',
      categoryId: 'education',
      imagePath: 'assets/services/prof_langues.png',
      icon: Icons.translate_rounded,
    ),
    ServiceItem(
      id: 'it',
      nameAr: 'أستاذ إعلامية',
      nameFr: 'Prof informatique',
      categoryId: 'education',
      imagePath: 'assets/services/prof_informatique.png',
      icon: Icons.computer_rounded,
    ),
    ServiceItem(
      id: 'music',
      nameAr: 'أستاذ موسيقى',
      nameFr: 'Prof de musique',
      categoryId: 'education',
      imagePath: 'assets/services/prof_musique.png',
      icon: Icons.music_note_rounded,
    ),
    ServiceItem(
      id: 'swim',
      nameAr: 'مدرب سباحة',
      nameFr: 'Coach natation',
      categoryId: 'education',
      imagePath: 'assets/services/coach_natation.png',
      icon: Icons.pool_rounded,
    ),
    ServiceItem(
      id: 'sport',
      nameAr: 'مدرب رياضي',
      nameFr: 'Coach sportif',
      categoryId: 'education',
      imagePath: 'assets/services/coach_sportif.png',
      icon: Icons.fitness_center_rounded,
    ),
    ServiceItem(
      id: 'dev',
      nameAr: 'مبرمج',
      nameFr: 'Développeur',
      categoryId: 'tech',
      imagePath: 'assets/services/developpeur.png',
      icon: Icons.code_rounded,
    ),
    ServiceItem(
      id: 'web',
      nameAr: 'مصمم مواقع',
      nameFr: 'Web designer',
      categoryId: 'tech',
      imagePath: 'assets/services/web_designer.png',
      icon: Icons.design_services_rounded,
    ),
    ServiceItem(
      id: 'mobile',
      nameAr: 'تطوير تطبيقات',
      nameFr: 'Développeur mobile',
      categoryId: 'tech',
      imagePath: 'assets/services/dev_mobile.png',
      icon: Icons.smartphone_rounded,
    ),
    ServiceItem(
      id: 'graphic',
      nameAr: 'مصمم جرافيك',
      nameFr: 'Graphic designer',
      categoryId: 'tech',
      imagePath: 'assets/services/graphic_designer.png',
      icon: Icons.color_lens_rounded,
    ),
    ServiceItem(
      id: 'video_edit',
      nameAr: 'مونتاج فيديو',
      nameFr: 'Montage vidéo',
      categoryId: 'tech',
      imagePath: 'assets/services/montage_video.png',
      icon: Icons.movie_filter_rounded,
    ),
    ServiceItem(
      id: 'photo',
      nameAr: 'مصوّر',
      nameFr: 'Photographe',
      categoryId: 'tech',
      imagePath: 'assets/services/photographe.png',
      icon: Icons.photo_camera_rounded,
    ),
    ServiceItem(
      id: 'video',
      nameAr: 'تصوير فيديو',
      nameFr: 'Vidéaste',
      categoryId: 'tech',
      imagePath: 'assets/services/videaste.png',
      icon: Icons.videocam_rounded,
    ),
    ServiceItem(
      id: 'marketing',
      nameAr: 'تسويق رقمي',
      nameFr: 'Marketing digital',
      categoryId: 'tech',
      imagePath: 'assets/services/digital_marketing.png',
      icon: Icons.campaign_rounded,
    ),
    ServiceItem(
      id: 'cyber',
      nameAr: 'أمن سيبراني',
      nameFr: 'Cybersécurité',
      categoryId: 'tech',
      imagePath: 'assets/services/cyber_security.png',
      icon: Icons.security_rounded,
    ),
    ServiceItem(
      id: 'pc_repair',
      nameAr: 'صيانة الحواسيب',
      nameFr: 'Réparation PC',
      categoryId: 'tech',
      imagePath: 'assets/services/reparation_pc.png',
      icon: Icons.memory_rounded,
    ),
    ServiceItem(
      id: 'babysitter',
      nameAr: 'حاضنة أطفال',
      nameFr: 'Babysitter',
      categoryId: 'family',
      imagePath: 'assets/services/babysitter.png',
      icon: Icons.child_care_rounded,
    ),
    ServiceItem(
      id: 'elder',
      nameAr: 'رعاية كبار السن',
      nameFr: "Aide aux seniors",
      categoryId: 'family',
      imagePath: 'assets/services/aide_seniors.png',
      icon: Icons.elderly_rounded,
    ),
    ServiceItem(
      id: 'pet',
      nameAr: 'مراعاة الحيوانات',
      nameFr: 'Pet sitter',
      categoryId: 'family',
      imagePath: 'assets/services/pet_sitter.png',
      icon: Icons.pets_rounded,
    ),
    ServiceItem(
      id: 'trainer',
      nameAr: 'تدريب الحيوانات',
      nameFr: 'Dressage animaux',
      categoryId: 'family',
      imagePath: 'assets/services/dressage_animaux.png',
      icon: Icons.volunteer_activism_rounded,
    ),
    ServiceItem(
      id: 'wedding_photo',
      nameAr: 'مصور أعراس',
      nameFr: 'Photographe mariage',
      categoryId: 'events',
      imagePath: 'assets/services/photo_mariage.png',
      icon: Icons.photo_album_rounded,
    ),
    ServiceItem(
      id: 'videographer',
      nameAr: 'مصور فيديو الأعراس',
      nameFr: 'Vidéaste mariage',
      categoryId: 'events',
      imagePath: 'assets/services/videaste_mariage.png',
      icon: Icons.movie_rounded,
    ),
    ServiceItem(
      id: 'dj',
      nameAr: 'دي جي',
      nameFr: 'DJ',
      categoryId: 'events',
      imagePath: 'assets/services/dj.png',
      icon: Icons.queue_music_rounded,
    ),
    ServiceItem(
      id: 'musician',
      nameAr: 'موسيقي',
      nameFr: 'Musicien',
      categoryId: 'events',
      imagePath: 'assets/services/musicien.png',
      icon: Icons.music_note_rounded,
    ),
    ServiceItem(
      id: 'event_org',
      nameAr: 'تنظيم حفلات',
      nameFr: 'Organisation de fêtes',
      categoryId: 'events',
      imagePath: 'assets/services/organisation_fetes.png',
      icon: Icons.event_rounded,
    ),
    ServiceItem(
      id: 'decor',
      nameAr: 'ديكور',
      nameFr: 'Décoration',
      categoryId: 'events',
      imagePath: 'assets/services/decoration.png',
      icon: Icons.filter_vintage_rounded,
    ),
    ServiceItem(
      id: 'catering',
      nameAr: 'ترفيس',
      nameFr: 'Traiteur',
      categoryId: 'events',
      imagePath: 'assets/services/traiteur.png',
      icon: Icons.restaurant_menu_rounded,
    ),
    ServiceItem(
      id: 'moving_transport',
      nameAr: 'نقل الأثاث',
      nameFr: 'Déménagement',
      categoryId: 'transport',
      imagePath: 'assets/services/demenagement_trans.png',
      icon: Icons.airport_shuttle_rounded,
    ),
    ServiceItem(
      id: 'goods',
      nameAr: 'نقل البضائع',
      nameFr: 'Transport marchandises',
      categoryId: 'transport',
      imagePath: 'assets/services/transport_marchandises.png',
      icon: Icons.archive_rounded,
    ),
    ServiceItem(
      id: 'delivery',
      nameAr: 'توصيل سريع',
      nameFr: 'Livraison express',
      categoryId: 'transport',
      imagePath: 'assets/services/livraison_rapide.png',
      icon: Icons.delivery_dining_rounded,
    ),
    ServiceItem(
      id: 'driver',
      nameAr: 'سائق خاص',
      nameFr: 'Chauffeur privé',
      categoryId: 'transport',
      imagePath: 'assets/services/chauffeur_prive.png',
      icon: Icons.local_taxi_rounded,
    ),
    ServiceItem(
      id: 'lawyer',
      nameAr: 'محامي',
      nameFr: 'Avocat',
      categoryId: 'business',
      imagePath: 'assets/services/avocat.png',
      icon: Icons.gavel_rounded,
    ),
    ServiceItem(
      id: 'accountant',
      nameAr: 'محاسب',
      nameFr: 'Comptable',
      categoryId: 'business',
      imagePath: 'assets/services/comptable.png',
      icon: Icons.calculate_rounded,
    ),
    ServiceItem(
      id: 'real_estate',
      nameAr: 'وكيل عقاري',
      nameFr: "Agent immobilier",
      categoryId: 'business',
      imagePath: 'assets/services/agent_immobilier.png',
      icon: Icons.home_work_rounded,
    ),
    ServiceItem(
      id: 'legal',
      nameAr: 'مستشار قانوني',
      nameFr: 'Conseiller juridique',
      categoryId: 'business',
      imagePath: 'assets/services/conseiller_juridique.png',
      icon: Icons.balance_rounded,
    ),
    ServiceItem(
      id: 'consulting',
      nameAr: 'مستشار أعمال',
      nameFr: 'Consultant',
      categoryId: 'business',
      imagePath: 'assets/services/consultant_business.png',
      icon: Icons.trending_up_rounded,
    ),
    ServiceItem(
      id: 'laundry',
      nameAr: 'غسيل وكي الملابس',
      nameFr: 'Lavage & repassage',
      categoryId: 'other_services',
      imagePath: 'assets/services/pressing.png',
      icon: Icons.local_laundry_service_rounded,
    ),
    ServiceItem(
      id: 'tailor',
      nameAr: 'خياط',
      nameFr: 'Tailleur',
      categoryId: 'other_services',
      imagePath: 'assets/services/tailleur.png',
      icon: Icons.checkroom_rounded,
    ),
    ServiceItem(
      id: 'watch_repair',
      nameAr: 'ساعاتي',
      nameFr: 'Horloger',
      categoryId: 'other_services',
      imagePath: 'assets/services/horloger.png',
      icon: Icons.watch_later_rounded,
    ),
    ServiceItem(
      id: 'phone_repair',
      nameAr: 'تصليح هواتف',
      nameFr: 'Réparation téléphone',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_telephone.png',
      icon: Icons.phone_android_rounded,
    ),
    ServiceItem(
      id: 'tv_repair',
      nameAr: 'تصليح تلفاز',
      nameFr: 'Réparation TV',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_tv.png',
      icon: Icons.tv_rounded,
    ),
    ServiceItem(
      id: 'fridge_repair',
      nameAr: 'تصليح ثلاجات',
      nameFr: 'Réparation frigo',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_frigo.png',
      icon: Icons.kitchen_rounded,
    ),
    ServiceItem(
      id: 'washer_repair',
      nameAr: 'تصليح غسالات',
      nameFr: 'Réparation lave-linge',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_lave_linge.png',
      icon: Icons.wash_rounded,
    ),
    ServiceItem(
      id: 'oven_repair',
      nameAr: 'تصليح أفران',
      nameFr: 'Réparation four',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_four.png',
      icon: Icons.microwave_rounded,
    ),
    ServiceItem(
      id: 'coffee_repair',
      nameAr: 'تصليح ماكينة قهوة',
      nameFr: 'Réparation machine à café',
      categoryId: 'other_services',
      imagePath: 'assets/services/reparation_machine_cafe.png',
      icon: Icons.coffee_rounded,
    ),
  ];

  static ServiceItem? byId(String id) {
    for (final s in services) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Returns the category with the given id, or null if not found.
  /// Phase 6-2c-1A: legacy services_catalog.byId(categoryId) equivalent.
  static ServiceCategoryData? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  static List<ServiceItem> byCategory(String categoryId) =>
      services.where((s) => s.categoryId == categoryId).toList();

  /// Representative image per category id (grid / sheet headers).
  static const Map<String, String> categoryImages = {
    'home': 'assets/services/handyman.png',
    'auto': 'assets/services/mecanicien.png',
    'health': 'assets/services/medecin_generaliste.png',
    'beauty': 'assets/services/coiffeur_homme.png',
    'education': 'assets/services/prof_particulier.png',
    'tech': 'assets/services/developpeur.png',
    'family': 'assets/services/babysitter.png',
    'events': 'assets/services/photo_mariage.png',
    'transport': 'assets/services/livraison_rapide.png',
    'business': 'assets/services/avocat.png',
    'other_services': 'assets/services/pressing.png',
  };

  static String? categoryImage(String categoryId) => categoryImages[categoryId];
}
