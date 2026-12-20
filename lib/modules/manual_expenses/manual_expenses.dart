/// Public API of the manual_expenses module (RF-06).
///
/// Only this file may be imported by other modules.
library;

export 'domain/manual_expense_draft.dart' show ManualExpenseDraft;
export 'domain/manual_expense_exceptions.dart'
    show
        ManualExpenseException,
        EmptyDescriptionException,
        InvalidAmountException,
        InvalidCategoryException;
export 'domain/manual_expense_repository.dart' show ManualExpenseRepository;
export 'presentation/manual_expense_providers.dart'
    show manualExpenseRepositoryProvider;
export 'presentation/new_expense_screen.dart' show NewExpenseScreen;
