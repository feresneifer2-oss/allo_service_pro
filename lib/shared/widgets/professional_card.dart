import 'package:flutter/material.dart';
import 'package:allo_service_pro/core/theme/app_colors.dart';
import 'package:allo_service_pro/shared/app_locale.dart';
import 'package:allo_service_pro/shared/widgets/initials_avatar.dart';

class ProfessionalCard extends StatelessWidget {
  const ProfessionalCard({
    super.key,
    this.name = "Ahmed Ben Ali",
    this.profession = "Electricien",
    this.rating = 0.0,
    this.location = "Ariana",
    this.verified = true,
    this.available = true,
    this.buttonText = "Voir",
    this.priceFrom,
    this.pricingType = 'fixed',
    this.onPressed,
  });

  final String name;
  final String profession;
  final double rating;
  final String location;
  final bool verified;

  /// Live availability board flag (Supabase `pro_availability`).
  /// `false` renders the "Indisponible" badge and disables the CTA.
  /// Defaults to `true` so callers that do not opt in keep today's look.
  final bool available;
  final String buttonText;

  /// Starting price in TND — rendered next to the button.
  final int? priceFrom;

  /// How the price is charged: 'hourly', 'fixed' or 'quote'. Only 'hourly'
  /// appends the per-hour unit (DT/h / د.ت/ساعة) to the badge.
  final String pricingType;
  final VoidCallback? onPressed;

  /// Starting price as clients read it, or `null` when the pro set none.
  static String? priceLabel(
    BuildContext context, {
    required String pricingType,
    required int? priceFrom,
  }) {
    // Quote-based pros: no numeric price is ever shown.
    if (pricingType == 'quote') {
      return tr(context, fr: 'Sur devis', ar: 'حسب الطلب');
    }
    if (priceFrom == null) return null;
    final hourly = pricingType == 'hourly';
    return tr(
      context,
      fr: hourly ? 'dès $priceFrom DT/h' : 'dès $priceFrom DT',
      ar: hourly
          ? 'ابتداءً من $priceFrom د.ت/ساعة'
          : 'ابتداءً من $priceFrom د.ت',
    );
  }

  @override
  Widget build(BuildContext context) {
    final price =
        priceLabel(context, pricingType: pricingType, priceFrom: priceFrom);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InitialsAvatar(
                name: name,
                radius: 28,
                textStyle: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      profession,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        // A pro without reviews is new, not rated zero.
                        _InfoChip(
                          icon: Icons.star_rounded,
                          color: AppColors.warning,
                          text: rating > 0
                              ? rating.toStringAsFixed(1)
                              : tr(context, fr: 'Nouveau', ar: 'جديد'),
                        ),
                        if (location.trim().isNotEmpty)
                          _InfoChip(
                            icon: Icons.location_on_rounded,
                            color: AppColors.slate400,
                            text: location,
                          ),
                        // Identity card checked by the administrator.
                        if (verified)
                          _InfoChip(
                            icon: Icons.verified_user_rounded,
                            color: const Color(0xFF057A55),
                            text: tr(context,
                                fr: 'CIN Vérifié', ar: 'بطاقة هويّة مفعلة'),
                          ),
                        if (!available)
                          _InfoChip(
                            icon: Icons.block_rounded,
                            color: AppColors.error,
                            text:
                                tr(context, fr: 'Indisponible', ar: 'غير متاح'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: price == null
                    ? const SizedBox.shrink()
                    : Text(
                        price,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: available ? (onPressed ?? () {}) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  minimumSize: const Size(112, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  buttonText,
                  maxLines: 1,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
