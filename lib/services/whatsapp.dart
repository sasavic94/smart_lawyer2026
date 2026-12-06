import 'package:url_launcher/url_launcher.dart';

/// يحوّل الرقم المصري لصيغة واتساب الدولية، مثال: 0101622 => 20101622
String toWhatsAppNumber(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('0')) digits = '20${digits.substring(1)}';
  return digits;
}

/// يفتح محادثة واتساب مع رسالة جاهزة. الرسالة مش بتتبعت إلا لما المستخدم يضغط إرسال
Future<bool> openWhatsAppChat(String phone, {String message = ''}) async {
  final number = toWhatsAppNumber(phone);
  if (number.isEmpty) return false;
  final query = message.isEmpty ? '' : '?text=${Uri.encodeComponent(message)}';
  final uri = Uri.parse('https://wa.me/$number$query');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
