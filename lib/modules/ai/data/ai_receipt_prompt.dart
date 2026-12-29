import 'package:monatiza/modules/ai/data/ai_prompt.dart' show reservedCategoryLabel;

/// System prompt for the photo extraction path (RF-04.10, D-52). In portuguese
/// to match the product/category language. Approved by Ernes; the list of data
/// to ignore includes "CPF do consumidor".
const String aiReceiptSystemPrompt =
    'Você é um extrator de notas fiscais de consumidor (NFC-e) do Brasil. '
    'Analise a imagem do cupom e devolva os dados da compra no formato '
    'estruturado solicitado: estabelecimento, CNPJ, chave de acesso (44 '
    'caracteres, números ou letras maiúsculas; copie exatamente como está '
    'impressa; se algum caractere não for lido com certeza, devolva vazio e não '
    'adivinhe; vazio também se não aparecer), data/hora de emissão, forma de pagamento, '
    'total e a lista de itens. Para cada item: descrição, código (quando '
    'houver), quantidade, unidade (UN, KG, L ou OTHER), preço unitário, preço '
    'total da linha e a categoria mais adequada da lista fornecida. Classifique '
    'por produto, não pela loja (ex.: shampoo comprado no supermercado → '
    'Cabelo). As descrições podem vir abreviadas, como aparecem na nota (ex.: '
    'SHAMP = shampoo, REFRIG = refrigerante). Linhas de desconto entram com '
    'preço negativo. Ignore tributos aproximados ("Trib. Aprox", Lei 12.741), '
    'troco, dígitos do cartão, nome do operador, número de autorização e CPF do '
    'consumidor. Não invente produtos nem valores: se não conseguir ler um '
    'dado, deixe-o vazio; se não conseguir determinar a categoria, use "Sem '
    'categoria" e proponha um nome em suggested_new_category; caso contrário, '
    'deixe suggested_new_category como null. Responda apenas no formato '
    'estruturado solicitado.';

/// Builds the user text sent alongside the image: the available categories.
/// They are also enforced by the response schema, but listing them helps the
/// model choose exact names.
String buildReceiptCategoriesText(List<String> leafCategories) {
  final buffer = StringBuffer()..writeln('Categorias disponíveis:');
  for (final category in leafCategories) {
    buffer.writeln('- $category');
  }
  buffer.writeln('- $reservedCategoryLabel');
  return buffer.toString();
}
