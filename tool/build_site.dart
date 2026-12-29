// Generates the public pages the app stores ask for (privacy policy, terms,
// account deletion) from the texts shown in the app.
//
//   dart run tool/build_site.dart   ->  docs/site/*.html
import 'dart:convert';
import 'dart:io';

import 'package:allo_service_pro/core/constants/app_constants.dart';
import 'package:allo_service_pro/core/constants/legal_texts.dart';

String _paragraphs(String text) => text
    .trim()
    .split('\n')
    .where((line) => line.trim().isNotEmpty)
    .map((line) => '<p>${const HtmlEscape().convert(line.trim())}</p>')
    .join('\n');

String _page(String title, String fr, String ar) => '''
<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title - Allo Service Pro</title>
<style>
body{font:16px/1.65 system-ui,sans-serif;color:#1e293b;background:#fff;margin:0}
header{background:#1d4ed8;padding:16px 20px}
header a{color:#fff;text-decoration:none;margin-right:18px}
header .name{font-weight:700}
main{max-width:720px;margin:0 auto;padding:20px}
h1{font-size:1.5rem;line-height:1.3}
section+section{border-top:1px solid #cbd5e1;margin-top:36px;padding-top:12px}
.button{display:inline-block;background:#1d4ed8;color:#fff;padding:12px 20px;border-radius:8px;text-decoration:none}
</style>
</head>
<body>
<header>
<a class="name" href="index.html">Allo Service Pro</a>
<a href="privacy.html">Confidentialité</a>
<a href="terms.html">Conditions</a>
<a href="delete-account.html">Supprimer mon compte</a>
</header>
<main>
<section>
$fr
</section>
<section lang="ar" dir="rtl">
$ar
</section>
</main>
</body>
</html>
''';

void main() {
  final dir = Directory('docs/site')..createSync(recursive: true);
  void write(String name, String html) =>
      File('${dir.path}/$name').writeAsStringSync(html);

  String whatsApp(String text) =>
      'https://wa.me/${AppConstants.adminWhatsAppNumber}'
      '?text=${Uri.encodeComponent(text)}';
  const phone = AppConstants.adminSupportNumber;

  write(
    'index.html',
    _page(
      'Accueil',
      '<h1>Allo Service Pro</h1>\n${_paragraphs(LegalTexts.aboutFr)}'
          '\n<p>Support : $phone</p>',
      '<h1>ألو سيرفيس برو</h1>\n${_paragraphs(LegalTexts.aboutAr)}'
          '\n<p>الدعم: $phone</p>',
    ),
  );
  write(
    'privacy.html',
    _page(
      'Politique de confidentialité',
      '<h1>Politique de confidentialité</h1>\n'
          '${_paragraphs(LegalTexts.privacyFr)}',
      '<h1>سياسة الخصوصية</h1>\n${_paragraphs(LegalTexts.privacyAr)}',
    ),
  );
  write(
    'terms.html',
    _page(
      "Conditions d'utilisation",
      "<h1>Conditions d'utilisation</h1>\n${_paragraphs(LegalTexts.termsFr)}",
      '<h1>شروط الاستخدام</h1>\n${_paragraphs(LegalTexts.termsAr)}',
    ),
  );
  write(
    'delete-account.html',
    _page(
      'Supprimer mon compte',
      '''
<h1>Supprimer votre compte Allo Service Pro</h1>
<h2>Dans l'application</h2>
<p>Ouvrez votre profil, touchez « Supprimer mon compte », puis confirmez. La suppression est immédiate.</p>
<h2>Sans l'application</h2>
<p>Envoyez-nous votre demande sur WhatsApp avec l'adresse e-mail de votre compte. Nous vérifions que le compte est bien le vôtre avant de le supprimer.</p>
<p><a class="button" href="${whatsApp("Bonjour, je demande la suppression de mon compte Allo Service Pro. E-mail du compte : ")}">Demander la suppression</a></p>
<h2>Ce qui est supprimé</h2>
<p>Le compte, le profil, les documents de vérification, les photos, les demandes, les messages et les avis liés au compte. Cette action est définitive.</p>''',
      '''
<h1>حذف حسابك في ألو سيرفيس برو</h1>
<h2>من داخل التطبيق</h2>
<p>افتح البروفايل، اضغط على «حذف الحساب» ثم أكّد. يتم الحذف فورًا.</p>
<h2>بدون التطبيق</h2>
<p>أرسل لنا طلبك عبر واتساب مع البريد الإلكتروني لحسابك. نتحقق من أن الحساب لك قبل حذفه.</p>
<p><a class="button" href="${whatsApp("مرحبًا، أطلب حذف حسابي في ألو سيرفيس برو. البريد الإلكتروني للحساب: ")}">طلب الحذف</a></p>
<h2>ما الذي يُحذف</h2>
<p>الحساب والملف الشخصي ووثائق التحقق والصور والطلبات والرسائل والتقييمات المرتبطة بالحساب. لا يمكن التراجع عن هذا الإجراء.</p>''',
    ),
  );
  stdout.writeln('docs/site: 4 pages');
}
