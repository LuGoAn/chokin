import 'package:flutter_test/flutter_test.dart';
import 'package:chokin/domain/engine/financial_movement_engine.dart';
import 'package:chokin/domain/entities/credit_card.dart';
import 'package:chokin/domain/entities/person.dart';
import 'package:chokin/domain/entities/transaction.dart';

void main() {
  const card = CreditCard(id: 'card', name: 'Nubank', closingDay: 1, dueDay: 8, creditLimitCents: 500000);

  FinancialState comCompra() => FinancialMovementEngine.processNewTransaction(
        currentState: FinancialState.reconciled(
          availableCents: 100000,
          cards: [card],
          people: [Person(id: 'ME', name: 'Eu', createdAt: DateTime(2026, 1, 1))],
        ),
        transaction: FinancialTransaction(
          id: 'tx',
          description: 'Monitor',
          amountCents: 12550,
          purchaseDate: DateTime(2026, 8, 15),
          categoryId: 'cat_tech',
          paymentMethod: PaymentMethod.creditCard,
          cardId: card.id,
        ),
      );

  FinancialState pagar(FinancialState state, {int? cents, bool quitar = false}) =>
      FinancialMovementEngine.processInvoicePayment(
        currentState: state,
        invoiceId: state.invoices.first.id,
        paymentDate: DateTime(2026, 9, 8),
        customAmountCents: cents,
        settleRemainder: quitar,
      );

  int usado(FinancialState state, DateTime date) =>
      FinancialMovementEngine.calculateCardUsedLimitCents(state: state, cardId: card.id, referenceDate: date);

  int comprometido(FinancialState state) =>
      FinancialMovementEngine.calculateDashboardSummary(state: state, month: 9, year: 2026).committedCents;

  test('pagamento parcial deixa o restante em aberto', () {
    final state = pagar(comCompra(), cents: 2550);

    final inv = state.invoices.first;
    expect(inv.isPaid, isFalse);
    expect(inv.outstandingCents, 10000);
    expect(state.availableCents, 97450);
    expect(comprometido(state), 10000);
    expect(usado(state, DateTime(2026, 9, 10)), 10000);
    // antes da fatura virar a atual
    expect(usado(state, DateTime(2026, 7, 10)), 0);
  });

  test('segundo pagamento quita o que faltava', () {
    final state = pagar(pagar(comCompra(), cents: 2550));

    expect(state.invoices.first.isPaid, isTrue);
    expect(state.invoices.first.paidAmountCents, 12550);
    expect(state.availableCents, 87450);
    expect(comprometido(state), 0);
  });

  test('com desconto a fatura fecha pelo valor pago', () {
    final state = pagar(comCompra(), cents: 12000, quitar: true);

    expect(state.invoices.first.isPaid, isTrue);
    expect(state.invoices.first.outstandingCents, 0);
    expect(state.invoices.first.paidAmountCents, 12000);
    expect(comprometido(state), 0);
  });
}
