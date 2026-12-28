import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/domain/ocr_line.dart';
import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart';

import '../../support/ocr_dump.dart';

/// Parser tests for the no-AI OCR reader (T-24). The fixtures hold the real
/// cornerPoint geometry of anonymized tickets; the text/prices are invented.
void main() {
  const parser = ReceiptOcrParser();

  String fixture(String name) =>
      File('test/modules/receipts/fixtures/$name').readAsStringSync();

  OcrParseResult parse(String name) => parser.parse(loadOcrDump(fixture(name)));

  group('Caso 2 — sem descrição (9 produtos, CENOURA sem nome)', () {
    late OcrParseResult r;
    setUp(() => r = parse('caso2_sem_descricao.txt'));

    test('lê os 9 produtos e o cabeçalho/total', () {
      expect(r.items.length, 9);
      expect(r.declaredTotalCents, 5287);
      expect(r.headerFound, isTrue);
      expect(r.qrDetected, isTrue);
      // Esta captura nova perdeu o rótulo "QTD. TOTAL DE ITENS" (só sobrou o
      // "009" solto): a contagem não é legível e NÃO deve falhar — fica nula.
      expect(r.declaredItemCount, isNull);
      expect(r.countMatchesDeclared, isFalse);
    });

    test('a soma fecha com o total declarado', () {
      expect(r.sumOfTotalsCents, 5287);
      expect(r.sumMatchesDeclared, isTrue);
    });

    test('todos os produtos têm preço estabelecido', () {
      expect(r.allPriced, isTrue);
      expect(r.indexesMissingPrice, isEmpty);
    });

    test('só a CENOURA (índice 6) fica sem descrição e para revisar', () {
      expect(r.indexesNeedingReview, [6]);
      final cenoura = r.items[6];
      expect(cenoura.descriptionMissing, isTrue);
      expect(cenoura.needsReview, isTrue);
      // O preço/total dela sobrevivem (0,607 kg × 4,50 = 2,73): não se perdem
      // nem se mesclam no produto anterior (que já tinha preço).
      expect(cenoura.unit, 'KG');
      expect(cenoura.quantity, closeTo(0.607, 1e-9));
      expect(cenoura.unitPriceCents, 450);
      expect(cenoura.effectiveTotalCents, 273);
    });

    test('os produtos de duas linhas (1, 2, 9) juntam descrição e valor', () {
      // TOALHA (0), IOG (1), BATATA (8): descrição numa linha, valor na linha
      // seguinte; devem sair com descrição e preço.
      for (final i in [0, 1, 8]) {
        expect(r.items[i].descriptionMissing, isFalse, reason: 'item $i');
        expect(r.items[i].priceMissing, isFalse, reason: 'item $i');
        expect(r.items[i].description.trim(), isNotEmpty, reason: 'item $i');
      }
      expect(r.items[0].effectiveTotalCents, 1250); // TOALHA
      expect(r.items[1].effectiveTotalCents, 890); // IOG
      expect(r.items[8].effectiveTotalCents, 396); // BATATA (1,421 × 2,79)
    });

    test('ignora o texto de fora do ticket (teclado) e o fragmento do QR', () {
      // Se o ruído entrasse, haveria itens a mais ou descrições estranhas.
      expect(r.items.length, 9);
      for (final it in r.items) {
        expect(it.description.toLowerCase(), isNot(contains('insert')));
        expect(it.description.toLowerCase(), isNot(contains('aspx')));
      }
    });
  });

  group('Caso 2 — completo (as 9 descrições presentes)', () {
    late OcrParseResult r;
    setUp(() => r = parse('caso2_completo.txt'));

    test('9 produtos, todos com descrição e preço, sem avisos', () {
      expect(r.items.length, 9);
      expect(r.items.every((i) => !i.descriptionMissing), isTrue);
      expect(r.items.every((i) => !i.priceMissing), isTrue);
      expect(r.indexesNeedingReview, isEmpty);
      expect(r.sumMatchesDeclared, isTrue);
      // Mesma captura: sem rótulo de contagem, declaredItemCount fica nulo.
      expect(r.declaredItemCount, isNull);
    });
  });

  group('Caso 1 — 1A (limpo, sem erros)', () {
    late OcrParseResult r;
    setUp(() => r = parse('caso1_1a.txt'));

    test('7 produtos, soma = total, nenhum aviso', () {
      expect(r.items.length, 7);
      expect(r.declaredItemCount, 7);
      expect(r.declaredTotalCents, 9546);
      expect(r.sumOfTotalsCents, 9546);
      expect(r.sumMatchesDeclared, isTrue);
      expect(r.countMatchesDeclared, isTrue);
      expect(r.indexesNeedingReview, isEmpty);
      expect(r.allPriced, isTrue);
    });

    test('cada produto tem total lido e consistente', () {
      expect(r.items.every((i) => i.totalSource == TotalSource.read), isTrue);
    });
  });

  group('Caso 1 — 1B (erros observados numa captura, injetados)', () {
    late OcrParseResult r;
    setUp(() => r = parse('caso1_1b.txt'));

    test('7 produtos e a contagem declarada (G07 → 7)', () {
      expect(r.items.length, 7);
      expect(r.declaredItemCount, 7);
      expect(r.declaredTotalCents, 9546);
    });

    test('02 total truncado "9" → propõe 9,90 e marca revisar', () {
      final it = r.items[1];
      expect(it.totalSource, TotalSource.mismatch);
      expect(it.effectiveTotalCents, 990);
      expect(it.needsReview, isTrue);
    });

    test('03 café total não bate (68,90) → propõe 18,90 e marca revisar', () {
      final it = r.items[2];
      expect(it.printedTotalCents, 6890);
      expect(it.totalSource, TotalSource.mismatch);
      expect(it.effectiveTotalCents, 1890);
      expect(it.needsReview, isTrue);
    });

    test('04 e 05 sem total impresso → calculado, sem revisar', () {
      expect(r.items[3].totalSource, TotalSource.calculated);
      expect(r.items[3].effectiveTotalCents, 1541);
      expect(r.items[3].needsReview, isFalse);
      expect(r.items[4].totalSource, TotalSource.calculated);
      expect(r.items[4].effectiveTotalCents, 249);
      expect(r.items[4].needsReview, isFalse);
    });

    test('06 ("99") e 07 ("5.4") preço incompleto → vazio, pedir correção', () {
      expect(r.indexesMissingPrice, [5, 6]);
      for (final i in [5, 6]) {
        expect(r.items[i].priceMissing, isTrue, reason: 'item $i');
        expect(r.items[i].unitPriceCents, isNull, reason: 'item $i');
        expect(r.items[i].effectiveTotalCents, isNull, reason: 'item $i');
        expect(r.items[i].needsReview, isTrue, reason: 'item $i');
      }
    });

    test('a soma não bate com o total declarado até corrigir', () {
      expect(r.allPriced, isFalse);
      expect(r.sumMatchesDeclared, isFalse);
      expect(r.indexesNeedingReview, [1, 2, 5, 6]);
    });
  });

  group('Inclinação (de-skew) — positiva, negativa e zero', () {
    // Dois produtos em colunas (descrição à esquerda, valor à direita). Com
    // inclinação a descrição e o valor de uma mesma linha ficam em "top"
    // diferentes; o de-skew tem de reuni-los na mesma fila.
    List<OcrLine> ticket(double m) {
      const x0 = 1000.0;
      OcrLine line(String text, double left, double right, double yBase) {
        double y(double x) => yBase + m * (x - x0);
        final top = y(left), topR = y(right);
        return OcrLine(text: text, corners: [
          Point(left, top),
          Point(right, topR),
          Point(right, topR + 50),
          Point(left, top + 50),
        ]);
      }

      return [
        line('DESCRICAO VL.UNIT ST TOTAL', 500, 1900, 400),
        line('01 789000000001 PRODUTO A 1 UN', 500, 1200, 600),
        line('5,00 T06 5,00', 1500, 1900, 600),
        line('02 789000000002 PRODUTO B 1 UN', 500, 1200, 700),
        line('3,50 T06 3,50', 1500, 1900, 700),
        line('VALOR TOTAL 8,50', 500, 1200, 850),
      ];
    }

    for (final m in [0.0, 0.05, -0.05]) {
      test('m = $m agrupa 2 produtos e soma 8,50', () {
        final r = parser.parse(ticket(m));
        expect(r.items.length, 2, reason: 'm=$m');
        expect(r.items[0].effectiveTotalCents, 500);
        expect(r.items[1].effectiveTotalCents, 350);
        expect(r.sumOfTotalsCents, 850);
        expect(r.skewSlope, closeTo(m, 0.02));
      });
    }
  });

  group('Casos sintéticos: desconto e produto sem código', () {
    test('linha de desconto vira total negativo', () {
      final lines = loadOcrDump('''
BLOCO 0
  L0 [500,400,1900,460] c=[(500,400);(1900,400);(1900,460);(500,460)]  DESCRICAO VL.UNIT ST TOTAL
  L0 [500,600,1900,660] c=[(500,600);(1900,600);(1900,660);(500,660)]  01 789000000001 PRODUTO A 1 UN 10,00 T06 10,00
  L0 [500,700,1900,760] c=[(500,700);(1900,700);(1900,760);(500,760)]  DESCONTO 2,00
  L0 [500,900,1900,960] c=[(500,900);(1900,900);(1900,960);(500,960)]  VALOR TOTAL 8,00
''');
      final r = parser.parse(lines);
      // produto + desconto
      final discount = r.items.firstWhere((i) => i.effectiveTotalCents! < 0);
      expect(discount.effectiveTotalCents, -200);
      expect(r.sumOfTotalsCents, 800);
    });

    test('produto sem código é lido na mesma', () {
      final lines = loadOcrDump('''
BLOCO 0
  L0 [500,400,1900,460] c=[(500,400);(1900,400);(1900,460);(500,460)]  DESCRICAO VL.UNIT ST TOTAL
  L0 [500,600,1900,660] c=[(500,600);(1900,600);(1900,660);(500,660)]  SACOLA PLASTICA 1 UN 0,10 T06 0,10
  L0 [500,900,1900,960] c=[(500,900);(1900,900);(1900,960);(500,960)]  VALOR TOTAL 0,10
''');
      final r = parser.parse(lines);
      expect(r.items.length, 1);
      expect(r.items.single.code, isNull);
      expect(r.items.single.effectiveTotalCents, 10);
    });
  });

  group('Robustez: QTD ausente e total ausente', () {
    test('sem "QTD TOTAL DE ITENS" não falha (declaredItemCount nulo)', () {
      final lines = loadOcrDump('''
BLOCO 0
  L0 [500,400,1900,460] c=[(500,400);(1900,400);(1900,460);(500,460)]  DESCRICAO VL.UNIT ST TOTAL
  L0 [500,600,1900,660] c=[(500,600);(1900,600);(1900,660);(500,660)]  01 789000000001 PRODUTO A 1 UN 10,00 T06 10,00
  L0 [500,900,1900,960] c=[(500,900);(1900,900);(1900,960);(500,960)]  VALOR TOTAL 10,00
''');
      final r = parser.parse(lines);
      expect(r.declaredItemCount, isNull);
      expect(r.declaredTotalCents, 1000);
      expect(r.items.length, 1);
    });
  });
}
