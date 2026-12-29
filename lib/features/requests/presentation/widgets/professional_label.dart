import 'package:flutter/widgets.dart';

import 'package:allo_service_pro/features/requests/models/service_request.dart';
import 'package:allo_service_pro/shared/app_locale.dart';

/// Name of the professional of [request], or what stands in its place while
/// nobody accepted an order sent to everybody.
String professionalLabel(BuildContext context, ServiceRequest request) {
  if (request.professionalName.isNotEmpty) return request.professionalName;
  if (request.isOpen && !request.isExpired) {
    return tr(context,
        fr: "Recherche d'un professionnel…", ar: 'جارٍ البحث عن محترف…');
  }
  return tr(context, fr: 'Aucun professionnel', ar: 'لا يوجد محترف');
}
