// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Monatiza';

  @override
  String get homeTab => 'Início';

  @override
  String homeSpentInMonth(String month) {
    return 'Gasto em $month';
  }

  @override
  String monthName(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'janeiro',
      '2': 'fevereiro',
      '3': 'março',
      '4': 'abril',
      '5': 'maio',
      '6': 'junho',
      '7': 'julho',
      '8': 'agosto',
      '9': 'setembro',
      '10': 'outubro',
      '11': 'novembro',
      '12': 'dezembro',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get lockUnlockButton => 'Desbloquear';

  @override
  String get lockReason => 'Desbloqueie o Monatiza para continuar';

  @override
  String get lockBiometricTitle => 'Desbloquear';

  @override
  String get lockBiometricHint => 'Biometria ou bloqueio de tela';

  @override
  String get lockCancel => 'Cancelar';

  @override
  String get lockError => 'Não foi possível desbloquear. Tente novamente.';

  @override
  String get lockNoScreenLock =>
      'Configure um bloqueio de tela no dispositivo para usar o Monatiza';

  @override
  String get newExpenseButton => 'Novo gasto';

  @override
  String get newExpenseTitle => 'Novo gasto';

  @override
  String get fieldDescription => 'Descrição';

  @override
  String get fieldAmount => 'Valor (R\$)';

  @override
  String get fieldDate => 'Data';

  @override
  String get fieldCategory => 'Categoria';

  @override
  String get fieldPaymentMethod => 'Forma de pagamento (opcional)';

  @override
  String get fieldNote => 'Nota (opcional)';

  @override
  String get selectHint => 'Selecione';

  @override
  String get changeDate => 'Alterar';

  @override
  String get saveButton => 'Salvar';

  @override
  String get validationRequired => 'Obrigatório';

  @override
  String get validationInvalidAmount => 'Informe um valor válido';

  @override
  String get validationSelectCategory => 'Selecione uma categoria';

  @override
  String get saveSuccess => 'Gasto salvo';

  @override
  String get scanReceiptButton => 'Ler ticket (QR)';

  @override
  String get scanReceiptTitle => 'Ler ticket';

  @override
  String get scanProcessing => 'Lendo o ticket…';

  @override
  String get scanError =>
      'Não foi possível ler o ticket. Tente novamente ou use a foto.';

  @override
  String get scanErrorInvalidQr =>
      'Este QR não é de uma nota fiscal (NFC-e) válida.';

  @override
  String get scanErrorUnsupportedState =>
      'Por enquanto só é possível ler notas de São Paulo.';

  @override
  String get scanErrorNetwork =>
      'A SEFAZ não respondeu. Verifique a conexão e tente novamente.';

  @override
  String get scanErrorUnavailable =>
      'A SEFAZ não encontrou esta nota. Ela pode não estar disponível ainda.';

  @override
  String get scanErrorUnrecognized =>
      'Não foi possível entender a página da SEFAZ.';

  @override
  String get scanUsePhoto => 'Usar a foto';

  @override
  String get scanTryAgain => 'Tentar novamente';

  @override
  String get scanReviewPending => 'Revisão e salvamento na próxima etapa.';

  @override
  String get receiptTotalLabel => 'Total';

  @override
  String get photoReceiptButton => 'Ler ticket (foto)';

  @override
  String get photoReceiptTitle => 'Ler ticket (foto)';

  @override
  String get photoTakePhoto => 'Tirar foto';

  @override
  String get photoChooseGallery => 'Escolher da galeria';

  @override
  String get photoProcessing => 'Analisando a foto…';

  @override
  String get photoError => 'Não foi possível ler a foto. Tente novamente.';

  @override
  String get reviewTitle => 'Revisar ticket';

  @override
  String get reviewPreparing => 'Preparando a revisão…';

  @override
  String get reviewCreateCategory => 'Criar categoria';

  @override
  String get reviewNewCategoryTitle => 'Nova categoria';

  @override
  String get reviewNewCategoryLabel => 'Nome da categoria';

  @override
  String reviewUncategorized(int count) {
    return 'Há $count itens sem categoria. Salvar mesmo assim?';
  }

  @override
  String get reviewWarningTitle => 'Verificar valores';

  @override
  String reviewTotalMismatch(String sum, String total) {
    return 'A soma dos itens ($sum) é diferente do total ($total).';
  }

  @override
  String get reviewWeighedMismatch =>
      'Há itens ao peso com valor inconsistente.';

  @override
  String get reviewDateInvalid => 'Data inválida. Não é possível salvar.';

  @override
  String get reviewDateLabel => 'Data do ticket';

  @override
  String get reviewDateMissing => 'Informe a data do ticket.';

  @override
  String get reviewEditDate => 'Alterar data';

  @override
  String get reviewDateRequired => 'Informe a data do ticket para salvar.';

  @override
  String get reviewDateFuture =>
      'A data do ticket não pode ser futura. Corrija a data para salvar.';

  @override
  String get reviewDuplicate =>
      'Este ticket já foi salvo (mesma chave de acesso).';

  @override
  String get reviewIncompleteItems =>
      'Informe o preço e o nome dos itens incompletos, ou remova-os, para salvar.';

  @override
  String get reviewNoPrice => 'Sem preço';

  @override
  String get reviewNoDescription => 'Sem descrição';

  @override
  String get reviewBadgeCalculated => 'Calculado';

  @override
  String get reviewBadgeReview => 'Revisar';

  @override
  String get reviewCalculatedHelp => 'Total calculado: quantidade × preço.';

  @override
  String reviewItemMismatch(String lido, String calc) {
    return 'O total lido ($lido) não confere com quantidade × preço. Sugerimos $calc. Confira no cupom.';
  }

  @override
  String get reviewEditValues => 'Editar valores';

  @override
  String get reviewInformPrice => 'Informar preço';

  @override
  String get reviewRemoveItem => 'Remover item';

  @override
  String get reviewRemoveItemTitle => 'Remover item?';

  @override
  String get reviewRemoveItemBody => 'Este item não será salvo.';

  @override
  String get reviewRemoveConfirm => 'Remover';

  @override
  String get reviewEditValuesTitle => 'Editar valores';

  @override
  String get reviewNameLabel => 'Nome do produto';

  @override
  String get reviewUnitPriceLabel => 'Preço unitário';

  @override
  String get reviewTotalFieldLabel => 'Total';

  @override
  String get reviewInvalidNumber => 'Valor inválido.';

  @override
  String get reviewNameRequired => 'Informe o nome do item.';

  @override
  String reviewItemCode(String code) {
    return 'Cód.: $code';
  }

  @override
  String get reviewKeyInvalid =>
      'A chave de acesso não confere (dígito verificador).';

  @override
  String get reviewKeyInvalidHelp =>
      'Você pode corrigir a chave, escanear o QR do cupom ou salvar sem chave fiscal.';

  @override
  String get reviewKeyFix => 'Corrigir';

  @override
  String get reviewKeyScan => 'Escanear QR';

  @override
  String get reviewKeyScanTitle => 'Escanear QR da nota';

  @override
  String get reviewKeyDialogTitle => 'Corrigir chave de acesso';

  @override
  String get reviewKeyField => 'Chave de acesso (44 caracteres)';

  @override
  String get reviewKeySaveWithout => 'Salvar sem chave fiscal';

  @override
  String get reviewKeySavedWithout => 'Salvo sem chave fiscal.';

  @override
  String get reviewKeyQrInvalid =>
      'QR inválido ou de outro ticket. A chave não foi alterada.';

  @override
  String get reviewKeyOtherTicket =>
      'Este QR parece ser de outro ticket. Usar esta chave mesmo assim?';

  @override
  String reviewKeyNoTicketCnpj(String cnpj) {
    return 'CNPJ da chave: $cnpj. Usar esta chave?';
  }

  @override
  String get dupTitle => 'Possível compra duplicada';

  @override
  String dupFact(String total, String data) {
    return 'Já existe uma compra de $total em $data.';
  }

  @override
  String dupFactTime(String total, String data, String hora) {
    return 'Já existe uma compra de $total em $data, $hora.';
  }

  @override
  String dupFactMerchant(String total, String data, String comercio) {
    return 'Já existe uma compra de $total em $data: $comercio.';
  }

  @override
  String dupFactTimeMerchant(
    String total,
    String data,
    String hora,
    String comercio,
  ) {
    return 'Já existe uma compra de $total em $data, $hora: $comercio.';
  }

  @override
  String dupMore(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'E mais $n compras parecidas.',
      one: 'E mais 1 compra parecida.',
    );
    return '$_temp0';
  }

  @override
  String get dupQuestion => 'Deseja salvar mesmo assim?';

  @override
  String get reviewSumLabel => 'Soma dos itens';

  @override
  String get reviewCupomTotalLabel => 'Total do cupom';

  @override
  String get reviewDifferenceLabel => 'Diferença';

  @override
  String get reviewPartialSum => 'Soma parcial: há itens sem preço.';

  @override
  String get reviewTotalNotRead =>
      'Não foi possível ler o total do cupom. Confira a soma com o papel.';

  @override
  String get reviewEditTotal => 'Alterar total';

  @override
  String get reviewMismatchTitle => 'Os valores não conferem';

  @override
  String reviewMismatchBody(String sum, String total, String dif) {
    return 'A soma dos itens ($sum) é diferente do total do cupom ($total). Diferença de $dif. Deseja salvar assim mesmo?';
  }

  @override
  String get reviewSaveAnyway => 'Salvar assim mesmo';

  @override
  String get reviewReviewAction => 'Revisar';

  @override
  String reviewItemCountMismatch(int n, int m) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n itens',
      one: '1 item',
    );
    String _temp1 = intl.Intl.pluralLogic(
      m,
      locale: localeName,
      other: '$m itens',
      one: '1 item',
    );
    return 'Lemos $_temp0 no cupom, mas há $_temp1 na lista. Confira.';
  }

  @override
  String get dialogCancel => 'Cancelar';

  @override
  String get dialogOk => 'OK';

  @override
  String aiQuotaLabel(int used, int limit) {
    return 'IA hoje: $used de $limit pedidos';
  }

  @override
  String get aiModeSwitchLabel => 'Modo sem IA';

  @override
  String get aiStatusManual => 'Modo sem IA ativado';

  @override
  String get aiStatusExhausted => 'Cota diária de IA esgotada';

  @override
  String get aiStatusOffline => 'Sem conexão com a internet';

  @override
  String get reportsButton => 'Relatórios';

  @override
  String get reportsTitle => 'Relatórios';

  @override
  String get reportsTabByCategory => 'Categorias';

  @override
  String get reportsTabMonthly => 'Evolução';

  @override
  String get reportsTabDetail => 'Detalhe';

  @override
  String get reportsEmpty => 'Nenhum gasto no período.';

  @override
  String reportsTotalLabel(String amount) {
    return 'Total: $amount';
  }

  @override
  String get reportsPeriodTotal => 'Total do período';

  @override
  String get reportsPreviousPeriod => 'Mês anterior';

  @override
  String get reportsNextPeriod => 'Próximo mês';

  @override
  String monthYear(String month, String year) {
    return '$month de $year';
  }

  @override
  String get reportsPickRange => 'Escolher período';

  @override
  String reportsMonthsCount(int count) {
    return '$count meses';
  }

  @override
  String get reportsSelectCategories => 'Categorias';

  @override
  String get reportsPickCategory => 'Escolher categoria';

  @override
  String reportsProductLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get pairButton => 'Vincular celular';

  @override
  String get pairTitle => 'Vincular celular';

  @override
  String get pairInstructions =>
      'Mostre este código ao outro celular ou escaneie o código dele. Os dois celulares ficam vinculados.';

  @override
  String get pairAlreadyPaired =>
      'Este celular já está vinculado. Gerar um novo código substitui o vínculo anterior.';

  @override
  String get pairScanButton => 'Escanear código';

  @override
  String get pairScanTitle => 'Escanear código';

  @override
  String get pairSuccess => 'Celulares vinculados.';

  @override
  String get pairError =>
      'Código inválido. Verifique que é o código de vínculo do outro celular e tente de novo.';

  @override
  String get pairTryAgain => 'Tentar de novo';

  @override
  String get syncButton => 'Sincronizar agora';

  @override
  String get syncTitle => 'Sincronização';

  @override
  String get syncRunning => 'Sincronizando…';

  @override
  String syncDone(int pulled, int pushed) {
    return 'Sincronizado: $pulled recebidos, $pushed enviados.';
  }

  @override
  String get syncNotFound =>
      'Não encontrei o outro celular. Verifique que os dois estão na mesma wifi (redes de convidados podem isolar os aparelhos).';

  @override
  String get syncNotPaired => 'Vincule os dois celulares primeiro.';

  @override
  String get syncFailed => 'Falha ao sincronizar com o outro celular.';

  @override
  String get syncOutdated =>
      'Atualize o app nos dois celulares para sincronizar.';

  @override
  String syncLostCategory(int n, String merchant, String date) {
    return 'Não foi possível manter $n categoria(s) escolhida(s) à mão. Confira: $merchant, $date.';
  }

  @override
  String syncLostCategoryNoMerchant(int n, String date) {
    return 'Não foi possível manter $n categoria(s) escolhida(s) à mão. Confira a compra de $date.';
  }

  @override
  String get syncDiagTitle => 'Diagnóstico de sincronização';

  @override
  String get syncDiagRun => 'Executar diagnóstico';

  @override
  String get syncDiagCopy => 'Copiar diagnóstico';

  @override
  String get syncDiagCopied => 'Diagnóstico copiado.';

  @override
  String get syncDiagHint => 'Execute nos dois celulares, na mesma wifi.';

  @override
  String get syncDiagBusy =>
      'Sincronização em andamento. Tente novamente em instantes.';

  @override
  String get syncDiagLocalNetwork => 'Rede local e IP';

  @override
  String get syncDiagAdvertise => 'Anúncio na rede (mDNS)';

  @override
  String get syncDiagDiscovery => 'Descoberta do outro celular';

  @override
  String get syncDiagResolution => 'Resolução de IP/porta';

  @override
  String get syncDiagTcp => 'Conexão TCP';

  @override
  String get syncDiagHandshake => 'Handshake';

  @override
  String get syncDiagExchange => 'Troca de dados';

  @override
  String get syncDiagPending => 'pendente';

  @override
  String get syncDiagRunning => 'em andamento';

  @override
  String get syncDiagOk => 'ok';

  @override
  String get syncDiagError => 'erro';

  @override
  String get backupButton => 'Exportar backup';

  @override
  String get backupTitle => 'Backup';

  @override
  String get backupExplain =>
      'Gera uma cópia do banco de dados (já criptografado) para você guardar ou compartilhar.';

  @override
  String get backupKeyWarning =>
      'Atenção: este backup só pode ser aberto neste celular. Se perder o aparelho, não é possível restaurá-lo.';

  @override
  String get backupDone => 'Backup exportado.';

  @override
  String get backupError => 'Falha ao exportar o backup.';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonSave => 'Salvar';

  @override
  String get commonOk => 'OK';

  @override
  String get syncBusy => 'Já está sincronizando…';

  @override
  String get configButton => 'Configurações';

  @override
  String get configTitle => 'Configurações';

  @override
  String get configDeviceSection => 'Este celular';

  @override
  String get configEdit => 'Editar';

  @override
  String get configAiSection => 'Modo IA';

  @override
  String get configDevicesSection => 'Celulares vinculados';

  @override
  String get configNoPeers => 'Nenhum celular vinculado ainda.';

  @override
  String get configPairingWaiting => 'Aguardando o outro celular.';

  @override
  String get configPairingLinkedNotSynced =>
      'Vinculado, ainda não sincronizado.';

  @override
  String configPairingSynced(String date, String time) {
    return 'Sincronizado em $date, $time.';
  }

  @override
  String get configRename => 'Renomear';

  @override
  String get configDataSection => 'Dados';

  @override
  String get configNameDialogTitle => 'Nome';

  @override
  String get configNameLabel => 'Nome';

  @override
  String get categoriesTitle => 'Categorias';

  @override
  String get categoriesLoadError => 'Falha ao carregar as categorias.';

  @override
  String get categoriesCreate => 'Criar categoria';

  @override
  String get categoriesName => 'Nome';

  @override
  String get categoriesNoParent => 'Sem categoria-mãe';

  @override
  String get categoriesRename => 'Renomear';

  @override
  String get categoriesDeactivate => 'Desativar';

  @override
  String get categoriesMerge => 'Fundir';

  @override
  String get categoriesActions => 'Ações';

  @override
  String categoriesMergeInto(String name) {
    return 'Fundir \"$name\" em…';
  }

  @override
  String get categoriesSave => 'Salvar';

  @override
  String get rulesTitle => 'Regras';

  @override
  String get rulesLoadError => 'Falha ao carregar as regras.';

  @override
  String get rulesExplain =>
      'Quando não há IA, estas palavras-chave sugerem a categoria.';

  @override
  String get rulesCreate => 'Criar regra';

  @override
  String get rulesEmpty => 'Nenhuma regra ainda.';

  @override
  String get rulesDelete => 'Excluir';

  @override
  String get rulesKeyword => 'Palavra-chave';

  @override
  String get dbLockedMessage =>
      'Não foi possível abrir seus dados. Nada foi apagado.';

  @override
  String get dbLockedRetry => 'Tentar novamente';
}
