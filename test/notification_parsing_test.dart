import 'package:chokin/domain/notifications/notification_payload.dart';
import 'package:chokin/domain/notifications/parsers/generic_bank_parser.dart';
import 'package:chokin/domain/notifications/parsers/notification_parser.dart';
import 'package:chokin/domain/notifications/parsers/nubank_parser.dart';
import 'package:flutter_test/flutter_test.dart';

RawNotificationPayload _n(String pkg, String title, String text) => RawNotificationPayload(
      id: '1',
      packageName: pkg,
      appName: '',
      rawTitle: title,
      rawText: text,
      timestamp: DateTime(2026, 12, 8),
    );

void main() {
  group('Nubank', () {
    final parser = NubankParser();

    test('estabelecimento com asterisco e espaços', () {
      final d = parser.parse(_n('com.nu.production', 'Compra no crédito aprovada',
          'Compra de R\$ 9,20 APROVADA em fixpay*DCF 02 CONVENIE para o cartão com final 9844.'));
      expect(d!.merchant, 'fixpay*DCF 02 CONVENIE');
      expect(d.amount, 9.2);
    });

    test('espaços repetidos viram um só', () {
      final d = parser.parse(_n('com.nu.production', 'Compra no crédito aprovada',
          'Compra de R\$ 21,93 APROVADA em DL          *UberRides para o cartão com final 9961.'));
      expect(d!.merchant, 'DL *UberRides');
    });

    test('compra negada não vira lançamento', () {
      const text = 'Compra no crédito negada Compra de R\$ 5,24 NEGADA em ORACLE para o cartão com final 0204.';
      expect(NotificationParser.isPromotionalOrSpam(text), isTrue);
    });
  });

  group('Mercado Pago e Google Carteira', () {
    final parser = GenericBankParser();

    test('pagou valor a estabelecimento', () {
      final d = parser.parse(_n('com.mercadopago.wallet', 'Você pagou R\$ 19,90 a MP*MELIMAIS',
          'O valor vai entrar na próxima fatura do seu Cartão Mercado Pago.'));
      expect(d!.merchant, 'MP*MELIMAIS');
    });

    test('título é o estabelecimento no Google Carteira', () {
      final d = parser.parse(_n('com.google.android.apps.walletnfcrel', 'EMPORIO VERONA',
          'R\$ 13,84 com Nubank Mastercard Gold ••9844 Ver sua compra'));
      expect(d!.merchant, 'EMPORIO VERONA');
      expect(d.amount, 13.84);
    });
  });

  group('valor', () {
    test('milhar sem centavos', () {
      expect(NotificationParser.extractAmount('Você recebeu R\$ 1.053'), 1053);
      expect(NotificationParser.extractAmount('Você recebeu R\$ 1.212'), 1212);
    });

    test('formatos normais continuam', () {
      expect(NotificationParser.extractAmount('Compra de R\$ 1.829,97'), 1829.97);
      expect(NotificationParser.extractAmount('Compra de R\$ 9,20'), 9.2);
      expect(NotificationParser.extractAmount('R\$ 310'), 310);
    });
  });
}
