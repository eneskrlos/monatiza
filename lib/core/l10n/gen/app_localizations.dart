import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('pt')];

  /// Application title shown to the user.
  ///
  /// In pt, this message translates to:
  /// **'Monatiza'**
  String get appTitle;

  /// Bottom navigation label for the home view.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get homeTab;

  /// Home label above the current-month spending total.
  ///
  /// In pt, this message translates to:
  /// **'Gasto em {month}'**
  String homeSpentInMonth(String month);

  /// Full Brazilian-Portuguese month name for a month number 1-12 (as a string).
  ///
  /// In pt, this message translates to:
  /// **'{month, select, 1{janeiro} 2{fevereiro} 3{março} 4{abril} 5{maio} 6{junho} 7{julho} 8{agosto} 9{setembro} 10{outubro} 11{novembro} 12{dezembro} other{}}'**
  String monthName(String month);

  /// Button on the lock screen to start authentication.
  ///
  /// In pt, this message translates to:
  /// **'Desbloquear'**
  String get lockUnlockButton;

  /// Reason shown in the system biometric/credential prompt.
  ///
  /// In pt, this message translates to:
  /// **'Desbloqueie o Monatiza para continuar'**
  String get lockReason;

  /// Title of the Android system biometric/credential prompt (max 60 chars).
  ///
  /// In pt, this message translates to:
  /// **'Desbloquear'**
  String get lockBiometricTitle;

  /// Hint in the Android system biometric/credential prompt (max 60 chars).
  ///
  /// In pt, this message translates to:
  /// **'Biometria ou bloqueio de tela'**
  String get lockBiometricHint;

  /// Cancel button in the Android system biometric/credential prompt (max 30 chars).
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get lockCancel;

  /// Shown when authentication failed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível desbloquear. Tente novamente.'**
  String get lockError;

  /// Shown when the device has no screen lock configured.
  ///
  /// In pt, this message translates to:
  /// **'Configure um bloqueio de tela no dispositivo para usar o Monatiza'**
  String get lockNoScreenLock;

  /// Home button that opens the manual-expense screen.
  ///
  /// In pt, this message translates to:
  /// **'Novo gasto'**
  String get newExpenseButton;

  /// Title of the manual-expense screen (RF-06).
  ///
  /// In pt, this message translates to:
  /// **'Novo gasto'**
  String get newExpenseTitle;

  /// Label of the description field.
  ///
  /// In pt, this message translates to:
  /// **'Descrição'**
  String get fieldDescription;

  /// Label of the amount field.
  ///
  /// In pt, this message translates to:
  /// **'Valor (R\$)'**
  String get fieldAmount;

  /// Label of the date field.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get fieldDate;

  /// Label of the category selector.
  ///
  /// In pt, this message translates to:
  /// **'Categoria'**
  String get fieldCategory;

  /// Label of the optional payment-method field.
  ///
  /// In pt, this message translates to:
  /// **'Forma de pagamento (opcional)'**
  String get fieldPaymentMethod;

  /// Label of the optional note field.
  ///
  /// In pt, this message translates to:
  /// **'Nota (opcional)'**
  String get fieldNote;

  /// Placeholder for the category selector.
  ///
  /// In pt, this message translates to:
  /// **'Selecione'**
  String get selectHint;

  /// Button that opens the date picker.
  ///
  /// In pt, this message translates to:
  /// **'Alterar'**
  String get changeDate;

  /// Button that saves the manual expense.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get saveButton;

  /// Shown when a required field is empty.
  ///
  /// In pt, this message translates to:
  /// **'Obrigatório'**
  String get validationRequired;

  /// Shown when the amount is not a valid positive number.
  ///
  /// In pt, this message translates to:
  /// **'Informe um valor válido'**
  String get validationInvalidAmount;

  /// Shown when no category is selected.
  ///
  /// In pt, this message translates to:
  /// **'Selecione uma categoria'**
  String get validationSelectCategory;

  /// Confirmation shown after a manual expense is saved.
  ///
  /// In pt, this message translates to:
  /// **'Gasto salvo'**
  String get saveSuccess;

  /// Home button that opens the QR scanner.
  ///
  /// In pt, this message translates to:
  /// **'Ler ticket (QR)'**
  String get scanReceiptButton;

  /// Title of the QR scanner screen.
  ///
  /// In pt, this message translates to:
  /// **'Ler ticket'**
  String get scanReceiptTitle;

  /// Shown while the SEFAZ page is being fetched and parsed.
  ///
  /// In pt, this message translates to:
  /// **'Lendo o ticket…'**
  String get scanProcessing;

  /// Generic fallback shown when the QR/SEFAZ reading fails.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler o ticket. Tente novamente ou use a foto.'**
  String get scanError;

  /// Error when the scanned QR is not an NFC-e URL (T-27).
  ///
  /// In pt, this message translates to:
  /// **'Este QR não é de uma nota fiscal (NFC-e) válida.'**
  String get scanErrorInvalidQr;

  /// Error when the QR is from a state that is not supported yet (T-27).
  ///
  /// In pt, this message translates to:
  /// **'Por enquanto só é possível ler notas de São Paulo.'**
  String get scanErrorUnsupportedState;

  /// Error when the SEFAZ page could not be fetched (T-27).
  ///
  /// In pt, this message translates to:
  /// **'A SEFAZ não respondeu. Verifique a conexão e tente novamente.'**
  String get scanErrorNetwork;

  /// Error when SEFAZ loaded but the note is not available (T-27).
  ///
  /// In pt, this message translates to:
  /// **'A SEFAZ não encontrou esta nota. Ela pode não estar disponível ainda.'**
  String get scanErrorUnavailable;

  /// Error when the SEFAZ page layout was not recognized (T-27).
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível entender a página da SEFAZ.'**
  String get scanErrorUnrecognized;

  /// Button in the scan-error view that opens the photo path (T-27).
  ///
  /// In pt, this message translates to:
  /// **'Usar a foto'**
  String get scanUsePhoto;

  /// Button to scan again after an error.
  ///
  /// In pt, this message translates to:
  /// **'Tentar novamente'**
  String get scanTryAgain;

  /// Note that saving happens on the review screen (T-10).
  ///
  /// In pt, this message translates to:
  /// **'Revisão e salvamento na próxima etapa.'**
  String get scanReviewPending;

  /// Label for the receipt total.
  ///
  /// In pt, this message translates to:
  /// **'Total'**
  String get receiptTotalLabel;

  /// Home button that opens the photo receipt screen.
  ///
  /// In pt, this message translates to:
  /// **'Ler ticket (foto)'**
  String get photoReceiptButton;

  /// Title of the photo receipt screen (RF-04).
  ///
  /// In pt, this message translates to:
  /// **'Ler ticket (foto)'**
  String get photoReceiptTitle;

  /// Button to capture the receipt photo with the camera.
  ///
  /// In pt, this message translates to:
  /// **'Tirar foto'**
  String get photoTakePhoto;

  /// Button to choose the receipt photo from the gallery.
  ///
  /// In pt, this message translates to:
  /// **'Escolher da galeria'**
  String get photoChooseGallery;

  /// Shown while the photo is sent to Gemini and parsed.
  ///
  /// In pt, this message translates to:
  /// **'Analisando a foto…'**
  String get photoProcessing;

  /// Shown when the photo reading fails (controlled error).
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler a foto. Tente novamente.'**
  String get photoError;

  /// Title of the receipt review screen (RF-02).
  ///
  /// In pt, this message translates to:
  /// **'Revisar ticket'**
  String get reviewTitle;

  /// Shown while categories are proposed for the receipt.
  ///
  /// In pt, this message translates to:
  /// **'Preparando a revisão…'**
  String get reviewPreparing;

  /// Button to create a new category for an uncategorized line.
  ///
  /// In pt, this message translates to:
  /// **'Criar categoria'**
  String get reviewCreateCategory;

  /// Title of the create-category dialog.
  ///
  /// In pt, this message translates to:
  /// **'Nova categoria'**
  String get reviewNewCategoryTitle;

  /// Label of the new-category name field.
  ///
  /// In pt, this message translates to:
  /// **'Nome da categoria'**
  String get reviewNewCategoryLabel;

  /// Confirmation when some lines are left uncategorized.
  ///
  /// In pt, this message translates to:
  /// **'Há {count} itens sem categoria. Salvar mesmo assim?'**
  String reviewUncategorized(int count);

  /// Title of the value-mismatch warning dialog.
  ///
  /// In pt, this message translates to:
  /// **'Verificar valores'**
  String get reviewWarningTitle;

  /// Warning when the line totals do not add up to the receipt total.
  ///
  /// In pt, this message translates to:
  /// **'A soma dos itens ({sum}) é diferente do total ({total}).'**
  String reviewTotalMismatch(String sum, String total);

  /// Warning when a weighed line's quantity x unit price is off.
  ///
  /// In pt, this message translates to:
  /// **'Há itens ao peso com valor inconsistente.'**
  String get reviewWeighedMismatch;

  /// Blocking error when the emission date is invalid.
  ///
  /// In pt, this message translates to:
  /// **'Data inválida. Não é possível salvar.'**
  String get reviewDateInvalid;

  /// Label before the receipt emission date on the review screen.
  ///
  /// In pt, this message translates to:
  /// **'Data do ticket'**
  String get reviewDateLabel;

  /// Placeholder shown when the receipt has no emission date yet.
  ///
  /// In pt, this message translates to:
  /// **'Informe a data do ticket.'**
  String get reviewDateMissing;

  /// Button that opens the date picker to edit the emission date.
  ///
  /// In pt, this message translates to:
  /// **'Alterar data'**
  String get reviewEditDate;

  /// Blocking message when the user tries to save with no date.
  ///
  /// In pt, this message translates to:
  /// **'Informe a data do ticket para salvar.'**
  String get reviewDateRequired;

  /// Blocking error when the emission date is in the future (T-22).
  ///
  /// In pt, this message translates to:
  /// **'A data do ticket não pode ser futura. Corrija a data para salvar.'**
  String get reviewDateFuture;

  /// Shown when the access key already exists (RF-02.4).
  ///
  /// In pt, this message translates to:
  /// **'Este ticket já foi salvo (mesma chave de acesso).'**
  String get reviewDuplicate;

  /// Blocking message when saving with items that have no price or no name (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Informe o preço e o nome dos itens incompletos, ou remova-os, para salvar.'**
  String get reviewIncompleteItems;

  /// Shown instead of R$ 0 when the OCR could not read a line's price (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Sem preço'**
  String get reviewNoPrice;

  /// Placeholder when the OCR did not read a product's name (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Sem descrição'**
  String get reviewNoDescription;

  /// Badge: the line total was computed from quantity x unit price (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Calculado'**
  String get reviewBadgeCalculated;

  /// Badge: the line should be reviewed (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Revisar'**
  String get reviewBadgeReview;

  /// Help text for a calculated line total (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Total calculado: quantidade × preço.'**
  String get reviewCalculatedHelp;

  /// Per-line warning when the printed total does not match quantity x unit price (T-24).
  ///
  /// In pt, this message translates to:
  /// **'O total lido ({lido}) não confere com quantidade × preço. Sugerimos {calc}. Confira no cupom.'**
  String reviewItemMismatch(String lido, String calc);

  /// Button to edit a line's price and total (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Editar valores'**
  String get reviewEditValues;

  /// Button to fill a missing price (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Informar preço'**
  String get reviewInformPrice;

  /// Button to remove a line that is not a product (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Remover item'**
  String get reviewRemoveItem;

  /// Remove-item confirmation title (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Remover item?'**
  String get reviewRemoveItemTitle;

  /// Remove-item confirmation body (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Este item não será salvo.'**
  String get reviewRemoveItemBody;

  /// Confirm button to remove an item (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Remover'**
  String get reviewRemoveConfirm;

  /// Title of the edit-values dialog (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Editar valores'**
  String get reviewEditValuesTitle;

  /// Name field label in the edit-values dialog (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Nome do produto'**
  String get reviewNameLabel;

  /// Unit-price field label in the edit-values dialog (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Preço unitário'**
  String get reviewUnitPriceLabel;

  /// Total field label in the edit-values dialog (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Total'**
  String get reviewTotalFieldLabel;

  /// Shown when a typed amount cannot be parsed (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Valor inválido.'**
  String get reviewInvalidNumber;

  /// Shown when the user tries to save an item with an empty name in the edit-values dialog (T-25).
  ///
  /// In pt, this message translates to:
  /// **'Informe o nome do item.'**
  String get reviewNameRequired;

  /// Product code shown under an item's name on the review screen (T-25); hidden when there is no code.
  ///
  /// In pt, this message translates to:
  /// **'Cód.: {code}'**
  String reviewItemCode(String code);

  /// Banner/dialog title when the access key's check digit is invalid (T-28).
  ///
  /// In pt, this message translates to:
  /// **'A chave de acesso não confere (dígito verificador).'**
  String get reviewKeyInvalid;

  /// Explanation under the invalid-key banner (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Você pode corrigir a chave, escanear o QR do cupom ou salvar sem chave fiscal.'**
  String get reviewKeyInvalidHelp;

  /// Button to correct the access key by hand (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Corrigir'**
  String get reviewKeyFix;

  /// Button to re-scan the receipt QR to fix the access key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Escanear QR'**
  String get reviewKeyScan;

  /// Header of the QR scanner opened to correct the access key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Escanear QR da nota'**
  String get reviewKeyScanTitle;

  /// Title of the manual access-key correction dialog (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Corrigir chave de acesso'**
  String get reviewKeyDialogTitle;

  /// Label of the access-key field in the correction dialog (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Chave de acesso (44 caracteres)'**
  String get reviewKeyField;

  /// Confirm action to save the receipt with no fiscal key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Salvar sem chave fiscal'**
  String get reviewKeySaveWithout;

  /// Confirmation shown after saving a receipt with no fiscal key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Salvo sem chave fiscal.'**
  String get reviewKeySavedWithout;

  /// Shown when the re-scanned QR is not a usable NFC-e key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'QR inválido ou de outro ticket. A chave não foi alterada.'**
  String get reviewKeyQrInvalid;

  /// Confirmation when the scanned key's CNPJ differs from the ticket's (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Este QR parece ser de outro ticket. Usar esta chave mesmo assim?'**
  String get reviewKeyOtherTicket;

  /// Confirmation when the ticket has no CNPJ to compare against the scanned key (T-28).
  ///
  /// In pt, this message translates to:
  /// **'CNPJ da chave: {cnpj}. Usar esta chave?'**
  String reviewKeyNoTicketCnpj(String cnpj);

  /// Title of the possible-duplicate warning (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Possível compra duplicada'**
  String get dupTitle;

  /// Possible duplicate: no real time, no comercio (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma compra de {total} em {data}.'**
  String dupFact(String total, String data);

  /// Possible duplicate: with time, no comercio (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma compra de {total} em {data}, {hora}.'**
  String dupFactTime(String total, String data, String hora);

  /// Possible duplicate: no time, with comercio/description (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma compra de {total} em {data}: {comercio}.'**
  String dupFactMerchant(String total, String data, String comercio);

  /// Possible duplicate: with time and comercio/description (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma compra de {total} em {data}, {hora}: {comercio}.'**
  String dupFactTimeMerchant(
    String total,
    String data,
    String hora,
    String comercio,
  );

  /// Appended when there is more than one possible duplicate (T-28).
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{E mais 1 compra parecida.} other{E mais {n} compras parecidas.}}'**
  String dupMore(int n);

  /// Closing question of the possible-duplicate warning (T-28).
  ///
  /// In pt, this message translates to:
  /// **'Deseja salvar mesmo assim?'**
  String get dupQuestion;

  /// Label for the sum of the line totals (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Soma dos itens'**
  String get reviewSumLabel;

  /// Label for the receipt's printed total (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Total do cupom'**
  String get reviewCupomTotalLabel;

  /// Label for the sum/total difference (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Diferença'**
  String get reviewDifferenceLabel;

  /// Note that the sum is partial because some lines have no price (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Soma parcial: há itens sem preço.'**
  String get reviewPartialSum;

  /// Shown when the receipt total could not be read (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler o total do cupom. Confira a soma com o papel.'**
  String get reviewTotalNotRead;

  /// Button to edit the receipt total (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Alterar total'**
  String get reviewEditTotal;

  /// Title of the sum/total mismatch confirmation (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Os valores não conferem'**
  String get reviewMismatchTitle;

  /// Body of the sum/total mismatch confirmation (T-24).
  ///
  /// In pt, this message translates to:
  /// **'A soma dos itens ({sum}) é diferente do total do cupom ({total}). Diferença de {dif}. Deseja salvar assim mesmo?'**
  String reviewMismatchBody(String sum, String total, String dif);

  /// Confirm button to save despite a mismatch (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Salvar assim mesmo'**
  String get reviewSaveAnyway;

  /// Button that dismisses the mismatch dialog to review the values (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Revisar'**
  String get reviewReviewAction;

  /// Warning when the read item count differs from the number of lines (T-24).
  ///
  /// In pt, this message translates to:
  /// **'Lemos {n, plural, =1{1 item} other{{n} itens}} no cupom, mas há {m, plural, =1{1 item} other{{m} itens}} na lista. Confira.'**
  String reviewItemCountMismatch(int n, int m);

  /// Generic cancel button in dialogs.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get dialogCancel;

  /// Generic OK button in alert dialogs.
  ///
  /// In pt, this message translates to:
  /// **'OK'**
  String get dialogOk;

  /// Daily AI quota usage indicator (RF-05.1).
  ///
  /// In pt, this message translates to:
  /// **'IA hoje: {used} de {limit} pedidos'**
  String aiQuotaLabel(int used, int limit);

  /// Manual no-AI mode switch (RF-05.5).
  ///
  /// In pt, this message translates to:
  /// **'Modo sem IA'**
  String get aiModeSwitchLabel;

  /// Shown when the user forced the no-AI mode.
  ///
  /// In pt, this message translates to:
  /// **'Modo sem IA ativado'**
  String get aiStatusManual;

  /// Shown when the daily AI quota is used up (RF-05.3).
  ///
  /// In pt, this message translates to:
  /// **'Cota diária de IA esgotada'**
  String get aiStatusExhausted;

  /// Shown when there is no network (RF-05.4).
  ///
  /// In pt, this message translates to:
  /// **'Sem conexão com a internet'**
  String get aiStatusOffline;

  /// Home button that opens the charts screen (RF-09).
  ///
  /// In pt, this message translates to:
  /// **'Relatórios'**
  String get reportsButton;

  /// Title of the charts screen.
  ///
  /// In pt, this message translates to:
  /// **'Relatórios'**
  String get reportsTitle;

  /// Tab: spending by category (view 1). Single-line label.
  ///
  /// In pt, this message translates to:
  /// **'Categorias'**
  String get reportsTabByCategory;

  /// Tab: monthly evolution (view 2). Single-line label.
  ///
  /// In pt, this message translates to:
  /// **'Evolução'**
  String get reportsTabMonthly;

  /// Tab: category detail (view 3).
  ///
  /// In pt, this message translates to:
  /// **'Detalhe'**
  String get reportsTabDetail;

  /// Shown when a view has no data for the selected period.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum gasto no período.'**
  String get reportsEmpty;

  /// Sum of the current view.
  ///
  /// In pt, this message translates to:
  /// **'Total: {amount}'**
  String reportsTotalLabel(String amount);

  /// Card label above the period total (view 1).
  ///
  /// In pt, this message translates to:
  /// **'Total do período'**
  String get reportsPeriodTotal;

  /// Accessibility label for the previous-month arrow.
  ///
  /// In pt, this message translates to:
  /// **'Mês anterior'**
  String get reportsPreviousPeriod;

  /// Accessibility label for the next-month arrow.
  ///
  /// In pt, this message translates to:
  /// **'Próximo mês'**
  String get reportsNextPeriod;

  /// Written month and year, e.g. "dezembro de 2026".
  ///
  /// In pt, this message translates to:
  /// **'{month} de {year}'**
  String monthYear(String month, String year);

  /// Button that opens a free date-range picker (view 1).
  ///
  /// In pt, this message translates to:
  /// **'Escolher período'**
  String get reportsPickRange;

  /// Label for the 6/12 months toggle (view 2).
  ///
  /// In pt, this message translates to:
  /// **'{count} meses'**
  String reportsMonthsCount(int count);

  /// Button that opens the category selector for the lines (view 2).
  ///
  /// In pt, this message translates to:
  /// **'Categorias'**
  String get reportsSelectCategories;

  /// Hint to pick a category in the detail view (view 3).
  ///
  /// In pt, this message translates to:
  /// **'Escolher categoria'**
  String get reportsPickCategory;

  /// How many receipt lines were summed for a product (view 3).
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} itens}}'**
  String reportsProductLines(int count);

  /// Home button that opens the device-pairing screen (RF-10.1).
  ///
  /// In pt, this message translates to:
  /// **'Vincular celular'**
  String get pairButton;

  /// Title of the pairing screen that shows the QR.
  ///
  /// In pt, this message translates to:
  /// **'Vincular celular'**
  String get pairTitle;

  /// Explains how the one-time pairing works (RF-10.1).
  ///
  /// In pt, this message translates to:
  /// **'Mostre este código ao outro celular ou escaneie o código dele. Os dois celulares ficam vinculados.'**
  String get pairInstructions;

  /// Shown when a pairing secret already exists.
  ///
  /// In pt, this message translates to:
  /// **'Este celular já está vinculado. Gerar um novo código substitui o vínculo anterior.'**
  String get pairAlreadyPaired;

  /// Button that opens the pairing-QR scanner.
  ///
  /// In pt, this message translates to:
  /// **'Escanear código'**
  String get pairScanButton;

  /// Title of the pairing-QR scanner screen.
  ///
  /// In pt, this message translates to:
  /// **'Escanear código'**
  String get pairScanTitle;

  /// Shown after a pairing QR is scanned and the secret stored.
  ///
  /// In pt, this message translates to:
  /// **'Celulares vinculados.'**
  String get pairSuccess;

  /// Shown when a scanned code is not a valid pairing QR.
  ///
  /// In pt, this message translates to:
  /// **'Código inválido. Verifique que é o código de vínculo do outro celular e tente de novo.'**
  String get pairError;

  /// Retry button in the pairing scanner.
  ///
  /// In pt, this message translates to:
  /// **'Tentar de novo'**
  String get pairTryAgain;

  /// Home button and action that starts a sync (RF-10.6).
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar agora'**
  String get syncButton;

  /// Title of the sync screen.
  ///
  /// In pt, this message translates to:
  /// **'Sincronização'**
  String get syncTitle;

  /// Shown while discovering, connecting and exchanging rows.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizando…'**
  String get syncRunning;

  /// Shown when the exchange succeeds, with row counts.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizado: {pulled} recebidos, {pushed} enviados.'**
  String syncDone(int pulled, int pushed);

  /// Shown when no peer is found; covers the guest-network case (RF-10.7).
  ///
  /// In pt, this message translates to:
  /// **'Não encontrei o outro celular. Verifique que os dois estão na mesma wifi (redes de convidados podem isolar os aparelhos).'**
  String get syncNotFound;

  /// Shown when this phone has no pairing secret yet.
  ///
  /// In pt, this message translates to:
  /// **'Vincule os dois celulares primeiro.'**
  String get syncNotPaired;

  /// Shown when a peer was found but the secure exchange failed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao sincronizar com o outro celular.'**
  String get syncFailed;

  /// Shown when the paired phone runs a different app/schema version, so no data is exchanged (T-25).
  ///
  /// In pt, this message translates to:
  /// **'Atualize o app nos dois celulares para sincronizar.'**
  String get syncOutdated;

  /// Shown after a sync when merging a duplicate ticket could not keep some hand-picked categories (T-28, D7). One line per affected ticket.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível manter {n} categoria(s) escolhida(s) à mão. Confira: {merchant}, {date}.'**
  String syncLostCategory(int n, String merchant, String date);

  /// Like syncLostCategory but for a surviving receipt with no merchant (e.g. a manual note).
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível manter {n} categoria(s) escolhida(s) à mão. Confira a compra de {date}.'**
  String syncLostCategoryNoMerchant(int n, String date);

  /// Title of the temporary T-26 sync diagnosis screen.
  ///
  /// In pt, this message translates to:
  /// **'Diagnóstico de sincronização'**
  String get syncDiagTitle;

  /// Button that runs the sync diagnosis.
  ///
  /// In pt, this message translates to:
  /// **'Executar diagnóstico'**
  String get syncDiagRun;

  /// Button that copies the diagnosis report (no secrets).
  ///
  /// In pt, this message translates to:
  /// **'Copiar diagnóstico'**
  String get syncDiagCopy;

  /// Confirmation after copying the diagnosis.
  ///
  /// In pt, this message translates to:
  /// **'Diagnóstico copiado.'**
  String get syncDiagCopied;

  /// Hint on the diagnosis screen.
  ///
  /// In pt, this message translates to:
  /// **'Execute nos dois celulares, na mesma wifi.'**
  String get syncDiagHint;

  /// Shown when a sync is already running and the diagnosis cannot start.
  ///
  /// In pt, this message translates to:
  /// **'Sincronização em andamento. Tente novamente em instantes.'**
  String get syncDiagBusy;

  /// Diagnosis stage: local network / IP.
  ///
  /// In pt, this message translates to:
  /// **'Rede local e IP'**
  String get syncDiagLocalNetwork;

  /// Diagnosis stage: mDNS advertise.
  ///
  /// In pt, this message translates to:
  /// **'Anúncio na rede (mDNS)'**
  String get syncDiagAdvertise;

  /// Diagnosis stage: discovery.
  ///
  /// In pt, this message translates to:
  /// **'Descoberta do outro celular'**
  String get syncDiagDiscovery;

  /// Diagnosis stage: IP/port resolution.
  ///
  /// In pt, this message translates to:
  /// **'Resolução de IP/porta'**
  String get syncDiagResolution;

  /// Diagnosis stage: TCP connect.
  ///
  /// In pt, this message translates to:
  /// **'Conexão TCP'**
  String get syncDiagTcp;

  /// Diagnosis stage: handshake.
  ///
  /// In pt, this message translates to:
  /// **'Handshake'**
  String get syncDiagHandshake;

  /// Diagnosis stage: data exchange.
  ///
  /// In pt, this message translates to:
  /// **'Troca de dados'**
  String get syncDiagExchange;

  /// Diagnosis stage status: pending.
  ///
  /// In pt, this message translates to:
  /// **'pendente'**
  String get syncDiagPending;

  /// Diagnosis stage status: running.
  ///
  /// In pt, this message translates to:
  /// **'em andamento'**
  String get syncDiagRunning;

  /// Diagnosis stage status: ok.
  ///
  /// In pt, this message translates to:
  /// **'ok'**
  String get syncDiagOk;

  /// Diagnosis stage status: error.
  ///
  /// In pt, this message translates to:
  /// **'erro'**
  String get syncDiagError;

  /// Home button and action that exports the encrypted backup (RF-11).
  ///
  /// In pt, this message translates to:
  /// **'Exportar backup'**
  String get backupButton;

  /// Title of the backup export screen.
  ///
  /// In pt, this message translates to:
  /// **'Backup'**
  String get backupTitle;

  /// Explains what the backup export does.
  ///
  /// In pt, this message translates to:
  /// **'Gera uma cópia do banco de dados (já criptografado) para você guardar ou compartilhar.'**
  String get backupExplain;

  /// Warns that the backup is encrypted with this device's key and cannot be restored elsewhere.
  ///
  /// In pt, this message translates to:
  /// **'Atenção: este backup só pode ser aberto neste celular. Se perder o aparelho, não é possível restaurá-lo.'**
  String get backupKeyWarning;

  /// Shown when the backup file was created and shared.
  ///
  /// In pt, this message translates to:
  /// **'Backup exportado.'**
  String get backupDone;

  /// Shown when the backup export failed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao exportar o backup.'**
  String get backupError;

  /// Generic Cancel button.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get commonCancel;

  /// Generic Save button.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get commonSave;

  /// Generic OK button.
  ///
  /// In pt, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// Shown when a sync is skipped because one is already running.
  ///
  /// In pt, this message translates to:
  /// **'Já está sincronizando…'**
  String get syncBusy;

  /// Home entry that opens Settings.
  ///
  /// In pt, this message translates to:
  /// **'Configurações'**
  String get configButton;

  /// Title of the Settings screen.
  ///
  /// In pt, this message translates to:
  /// **'Configurações'**
  String get configTitle;

  /// Section header for this device's name.
  ///
  /// In pt, this message translates to:
  /// **'Este celular'**
  String get configDeviceSection;

  /// Edit button.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get configEdit;

  /// Section header for the AI mode and quota.
  ///
  /// In pt, this message translates to:
  /// **'Modo IA'**
  String get configAiSection;

  /// Section header for linked phones.
  ///
  /// In pt, this message translates to:
  /// **'Celulares vinculados'**
  String get configDevicesSection;

  /// Shown when no peer is linked yet.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum celular vinculado ainda.'**
  String get configNoPeers;

  /// Paired (secret stored) but this phone generated the QR and is waiting for the other to scan it (T-26).
  ///
  /// In pt, this message translates to:
  /// **'Aguardando o outro celular.'**
  String get configPairingWaiting;

  /// A peer is registered (this phone scanned the QR) but no sync has completed yet (T-26).
  ///
  /// In pt, this message translates to:
  /// **'Vinculado, ainda não sincronizado.'**
  String get configPairingLinkedNotSynced;

  /// Shown after at least one successful sync, with the local date and time (T-26).
  ///
  /// In pt, this message translates to:
  /// **'Sincronizado em {date}, {time}.'**
  String configPairingSynced(String date, String time);

  /// Rename a linked phone.
  ///
  /// In pt, this message translates to:
  /// **'Renomear'**
  String get configRename;

  /// Section header for categories, rules and backup.
  ///
  /// In pt, this message translates to:
  /// **'Dados'**
  String get configDataSection;

  /// Title of the rename dialog.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get configNameDialogTitle;

  /// Label of the name text field.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get configNameLabel;

  /// Title of the category management screen.
  ///
  /// In pt, this message translates to:
  /// **'Categorias'**
  String get categoriesTitle;

  /// Shown when the category list fails to load.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao carregar as categorias.'**
  String get categoriesLoadError;

  /// Create-category button.
  ///
  /// In pt, this message translates to:
  /// **'Criar categoria'**
  String get categoriesCreate;

  /// Category name field label.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get categoriesName;

  /// Option for a top-level category (no parent).
  ///
  /// In pt, this message translates to:
  /// **'Sem categoria-mãe'**
  String get categoriesNoParent;

  /// Rename a category.
  ///
  /// In pt, this message translates to:
  /// **'Renomear'**
  String get categoriesRename;

  /// Deactivate a category.
  ///
  /// In pt, this message translates to:
  /// **'Desativar'**
  String get categoriesDeactivate;

  /// Merge a category into another.
  ///
  /// In pt, this message translates to:
  /// **'Fundir'**
  String get categoriesMerge;

  /// Tooltip/label of the per-row actions menu (the '⋮' button).
  ///
  /// In pt, this message translates to:
  /// **'Ações'**
  String get categoriesActions;

  /// Title of the merge dialog, naming the source category.
  ///
  /// In pt, this message translates to:
  /// **'Fundir \"{name}\" em…'**
  String categoriesMergeInto(String name);

  /// Save button in the rename dialog.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get categoriesSave;

  /// Title of the keyword-rules screen.
  ///
  /// In pt, this message translates to:
  /// **'Regras'**
  String get rulesTitle;

  /// Shown when the rules fail to load.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao carregar as regras.'**
  String get rulesLoadError;

  /// Explains what keyword rules do.
  ///
  /// In pt, this message translates to:
  /// **'Quando não há IA, estas palavras-chave sugerem a categoria.'**
  String get rulesExplain;

  /// Create-rule button.
  ///
  /// In pt, this message translates to:
  /// **'Criar regra'**
  String get rulesCreate;

  /// Shown when there are no rules.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma regra ainda.'**
  String get rulesEmpty;

  /// Delete a rule.
  ///
  /// In pt, this message translates to:
  /// **'Excluir'**
  String get rulesDelete;

  /// Keyword field label.
  ///
  /// In pt, this message translates to:
  /// **'Palavra-chave'**
  String get rulesKeyword;

  /// Shown at startup when the database exists but its key is missing or unreadable. Reassures the user that nothing was deleted.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir seus dados. Nada foi apagado.'**
  String get dbLockedMessage;

  /// Button to retry opening the database on the data-locked screen.
  ///
  /// In pt, this message translates to:
  /// **'Tentar novamente'**
  String get dbLockedRetry;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
