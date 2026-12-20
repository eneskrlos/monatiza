import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';

/// Reserved category label (pt_BR), used when the model cannot classify a
/// product (RF-02.3). Matches the reserved category seeded in T-05.
const String reservedCategoryLabel = 'Sem categoria';

/// Final system prompt (P-07, D-49), text-only path. In portuguese to match the
/// product/category language.
const String aiSystemPrompt =
    'Você é um classificador de itens de uma compra (supermercado/loja) no '
    'Brasil. Receberá uma lista numerada de produtos (cada um com um index, a '
    'descrição e, quando houver, o código) e uma lista de categorias '
    'disponíveis. Para cada produto, escolha a categoria mais adequada da '
    'lista. Classifique por produto, não por loja (ex.: shampoo comprado no '
    'supermercado → Cabelo). As descrições podem vir abreviadas, como aparecem '
    'na nota fiscal (ex.: SHAMP = shampoo, REFRIG = refrigerante). Se não '
    'conseguir determinar a categoria, use "Sem categoria" e proponha um nome '
    'em suggested_new_category; caso contrário, deixe suggested_new_category '
    'como null. Não invente produtos nem altere as descrições. Responda apenas '
    'no formato estruturado solicitado, com um item por produto recebido, '
    'repetindo o index de cada produto.';

/// Builds the user message: the available categories and the numbered product
/// list. The leaf categories are also enforced by the response schema.
String buildUserContent(AiCategorizationRequest request) {
  final buffer = StringBuffer()..writeln('Categorias disponíveis:');
  for (final category in request.leafCategories) {
    buffer.writeln('- $category');
  }
  buffer
    ..writeln('- $reservedCategoryLabel')
    ..writeln()
    ..writeln('Produtos:');
  for (final product in request.products) {
    final code = product.code == null ? '' : ' [código: ${product.code}]';
    buffer.writeln('${product.index}. ${product.description}$code');
  }
  return buffer.toString();
}
