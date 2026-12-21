/// Public API of the reports module (RF-09).
///
/// Only this file may be imported by other modules.
library;

export 'domain/report_models.dart'
    show CategoryTotal, DateRange, MonthlyCategoryTotal, ProductTotal;
export 'domain/reports_repository.dart' show ReportsRepository;
export 'presentation/reports_providers.dart'
    show
        categoryTotalsProvider,
        monthlyTotalsProvider,
        productTotalsProvider,
        reportsRepositoryProvider;
export 'presentation/reports_screen.dart' show ReportsScreen;
