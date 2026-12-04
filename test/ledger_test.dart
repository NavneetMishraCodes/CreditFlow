import 'package:flutter_test/flutter_test.dart';
import 'package:credit_flow/utils/currency_formatter.dart';
import 'package:credit_flow/models/transaction.dart';

void main() {
  group('CurrencyFormatter', () {
    test('formats paise to INR string', () {
      expect(CurrencyFormatter.format(12050), '₹120.50');
      expect(CurrencyFormatter.format(0), '₹0.00');
      expect(CurrencyFormatter.format(100), '₹1.00');
      expect(CurrencyFormatter.format(99999), '₹999.99');
    });

    test('formats plain number without symbol', () {
      expect(CurrencyFormatter.formatPlain(12050), '120.50');
      expect(CurrencyFormatter.formatPlain(1000000), '10,000.00');
    });

    test('parses rupees string to paise', () {
      expect(CurrencyFormatter.parse('120.50'), 12050);
      expect(CurrencyFormatter.parse('₹1,200.00'), 120000);
      expect(CurrencyFormatter.parse('0'), 0);
    });

    test('returns null for invalid input', () {
      expect(CurrencyFormatter.parse(null), isNull);
      expect(CurrencyFormatter.parse(''), isNull);
      expect(CurrencyFormatter.parse('abc'), isNull);
      expect(CurrencyFormatter.parse('-100'), isNull);
    });
  });

  group('TransactionType', () {
    test('credit has positive balance sign', () {
      expect(TransactionType.credit.balanceSign, 1);
    });

    test('debit has negative balance sign', () {
      expect(TransactionType.debit.balanceSign, -1);
    });

    test('credit label', () {
      expect(TransactionType.credit.label, 'Credit');
    });

    test('debit label', () {
      expect(TransactionType.debit.label, 'Payment');
    });
  });

  group('Balance calculation', () {
    test('credit increases balance', () {
      int balance = 0;
      balance += TransactionType.credit.balanceSign * 10000; // ₹100 credit
      expect(balance, 10000);
    });

    test('debit decreases balance', () {
      int balance = 10000;
      balance += TransactionType.debit.balanceSign * 4000; // ₹40 payment
      expect(balance, 6000);
    });

    test('mixed transactions compute correct net balance', () {
      int balance = 0;
      // ₹500 credit
      balance += TransactionType.credit.balanceSign * 50000;
      // ₹200 payment
      balance += TransactionType.debit.balanceSign * 20000;
      // ₹100 credit
      balance += TransactionType.credit.balanceSign * 10000;
      expect(balance, 40000); // ₹400 net receivable
    });
  });
}
