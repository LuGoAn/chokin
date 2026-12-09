import '../notification_payload.dart';
import 'notification_parser.dart';

class GenericBankParser implements NotificationParser {
  @override
  bool canHandle(RawNotificationPayload payload) {
    final text = '${payload.rawTitle} ${payload.rawText}'.trim();
    return NotificationParser.isFinancialTransaction(text);
  }

  @override
  ParsedTransactionDraft? parse(RawNotificationPayload payload) {
    final text = '${payload.rawTitle} ${payload.rawText}'.trim();

    if (NotificationParser.isPromotionalOrSpam(text)) {
      return null;
    }

    final amount = NotificationParser.extractAmount(text);
    if (amount == null || amount <= 0) {
      return null;
    }

    String paymentMethod = 'creditCard';
    if (text.toLowerCase().contains('pix')) {
      paymentMethod = 'pix';
    } else if (text.toLowerCase().contains('débito') || text.toLowerCase().contains('debito')) {
      paymentMethod = 'cash';
    }

    final merchant = _merchantFrom(payload, text);

    return ParsedTransactionDraft(
      amount: amount,
      merchant: merchant,
      paymentMethod: paymentMethod,
      date: payload.timestamp,
      sourceApp: payload.appName.isNotEmpty ? payload.appName : 'Banco',
    );
  }

  static String? _merchantFrom(RawNotificationPayload payload, String text) {
    String clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
    final title = payload.rawTitle.trim();
    final body = payload.rawText.trim();

    // Google Carteira: o título é o estabelecimento e o texto é "R$ 13,84 com Nubank ..."
    if (payload.packageName.contains('walletnfcrel') && RegExp(r'^R\$').hasMatch(body.replaceAll(' ', ' ')) && title.isNotEmpty) {
      return clean(title);
    }

    final sender = RegExp(r'valor que (.+?) te transferiu', caseSensitive: false).firstMatch(body);
    if (sender != null) return clean(sender.group(1)!);

    // Mercado Pago: "Você pagou R$ 19,90 a MP*MELIMAIS" ou "Você pagou Fixpay dcf convenienci"
    final paidWithAmount = RegExp(r'pagou\s+R\$[\s ]*[0-9.,]+\s+(?:a|para|ao)\s+(.+)$', caseSensitive: false).firstMatch(title);
    if (paidWithAmount != null) return clean(paidWithAmount.group(1)!);
    final paidTo = RegExp(r'pagou\s+(?!R\$)(.+)$', caseSensitive: false).firstMatch(title);
    if (paidTo != null) return clean(paidTo.group(1)!);

    final approved = RegExp(r'APROVADA\s+em\s+(.+?)(?:\s+para\s+o\s+cart[aã]o|\s+no\s+cart[aã]o|\s+com\s+final|\.\s*$|$)', caseSensitive: false)
        .firstMatch(text);
    if (approved != null) return clean(approved.group(1)!);

    final match = RegExp(r'(?:em|no|na|para|de)\s+([A-Za-z0-9À-ÿ\s\.\-_\*]+?)(?:\s+aprovado|\s+com sucesso|\.|$)', caseSensitive: false)
        .firstMatch(text);
    return match?.group(1)?.trim();
  }
}
