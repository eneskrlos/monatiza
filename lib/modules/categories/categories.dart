/// Public API of the categories module (RF-07).
///
/// Only this file may be imported by other modules.
library;

export 'domain/category.dart' show Category;
export 'domain/category_exceptions.dart'
    show
        CategoryException,
        AdminRequiredException,
        ReservedCategoryException,
        CategoryHasReceiptsException,
        CategoryHasChildrenException,
        CategoryNotFoundException,
        InvalidCategoryOperationException;
export 'domain/category_repository.dart' show CategoryRepository;
export 'domain/category_rule_repository.dart'
    show CategoryRuleRepository, CategoryRuleView;
export 'domain/initial_categories.dart' show reservedCategoryId;
export 'domain/user_role.dart' show UserRole;
export 'presentation/category_management_screen.dart'
    show CategoryManagementScreen;
export 'presentation/category_rules_screen.dart' show CategoryRulesScreen;
export 'presentation/category_providers.dart'
    show
        categoryRepositoryProvider,
        categoryRuleRepositoryProvider,
        categoryRulesProvider,
        activeCategoriesProvider,
        activeLeafCategoriesProvider;
