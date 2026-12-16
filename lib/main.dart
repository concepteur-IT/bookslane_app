import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/device/device_identity.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/upgrade_required_notifier.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:bookslane_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/auth/presentation/widgets/auth_gate.dart';
import 'package:bookslane_app/features/auth/presentation/widgets/auth_navigator_listener.dart';
import 'package:bookslane_app/features/update/presentation/upgrade_gate.dart';
import 'package:bookslane_app/features/books/data/datasources/books_remote_datasource.dart';
import 'package:bookslane_app/features/books/data/repositories/books_repository_impl.dart';
import 'package:bookslane_app/features/books/domain/repositories/books_repository.dart';
import 'package:bookslane_app/features/dashboard/data/dashboard_repository_impl.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:bookslane_app/features/orders/data/datasources/orders_remote_datasource.dart';
import 'package:bookslane_app/features/orders/data/repositories/orders_repository_impl.dart';
import 'package:bookslane_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/profile/data/profile_repository_impl.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:bookslane_app/features/products/data/datasources/products_remote_datasource.dart';
import 'package:bookslane_app/features/books/data/repositories/delete_requests_repository_impl.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';
import 'package:bookslane_app/features/team/data/catalogue_activity_repository_impl.dart';
import 'package:bookslane_app/features/team/data/team_repository_impl.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/shop/data/datasources/shop_remote_datasource.dart';
import 'package:bookslane_app/features/shop/data/repositories/shop_repository_impl.dart';
import 'package:bookslane_app/features/shop/domain/repositories/shop_repository.dart';
import 'package:bookslane_app/features/products/data/repositories/products_repository_impl.dart';
import 'package:bookslane_app/features/products/domain/repositories/products_repository.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Read once before anything talks to the API: the id and version go out with
  // every request.
  final device = await DeviceIdentity.load();
  if (kDebugMode) {
    // Debug builds only: lets you confirm the id is the same on every launch.
    debugPrint(
      'Device: id=${device.deviceId} platform=${device.platform} '
      'name=${device.deviceName} version=${device.appVersion}',
    );
  }
  runApp(BooksLane(device: device));
}

class BooksLane extends StatefulWidget {
  const BooksLane({super.key, this.device});

  /// Null only in tests.
  final DeviceIdentity? device;

  @override
  State<BooksLane> createState() => _BooksLaneState();
}

class _BooksLaneState extends State<BooksLane> {
  late final AuthProvider _authProvider;
  final _upgradeRequired = UpgradeRequiredNotifier();
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final ApiClient _apiClient;
  late final ProductsRepository _productsRepository;
  late final BooksRepository _booksRepository;
  late final ShopRepository _shopRepository;
  late final OrdersRepository _ordersRepository;
  late final ProfileRepository _profileRepository;
  late final InvoiceService _invoiceService;
  late final DashboardRepository _dashboardRepository;
  late final TeamRepository _teamRepository;
  late final CatalogueActivityRepository _activityRepository;
  late final DeleteRequestsRepository _deleteRequestsRepository;

  @override
  void initState() {
    super.initState();

    // Built once for the life of the app: each ApiClient carries its own Dio
    // and connection pool.
    //
    // onSessionExpired fires when a token refresh fails mid-session. It flips
    // the provider, and AuthGate swaps to the login screen from wherever the
    // user happened to be.
    _apiClient = ApiClient(
      device: widget.device,
      onSessionExpired: (code) => _authProvider.onSessionExpired(code),
      onUpgradeRequired: _upgradeRequired.report,
    );

    final AuthRepository repository = AuthRepositoryImpl(
      remoteDataSource: AuthRemoteDataSource(apiClient: _apiClient),
      tokenStorage: _apiClient.storage,
      device: widget.device,
    );

    // Shares the one ApiClient, so products ride the same bearer token and
    // refresh handling as everything else.
    _productsRepository = ProductsRepositoryImpl(
      remoteDataSource: ProductsRemoteDataSource(apiClient: _apiClient),
    );

    _booksRepository = BooksRepositoryImpl(
      remoteDataSource: BooksRemoteDataSource(apiClient: _apiClient),
    );

    _shopRepository = ShopRepositoryImpl(
      remoteDataSource: ShopRemoteDataSource(apiClient: _apiClient),
    );

    _ordersRepository = OrdersRepositoryImpl(
      remoteDataSource: OrdersRemoteDataSource(apiClient: _apiClient),
    );

    _profileRepository = ProfileRepositoryImpl(apiClient: _apiClient);
    _invoiceService = DeviceInvoiceService(profiles: _profileRepository);

    _dashboardRepository = DashboardRepositoryImpl(apiClient: _apiClient);
    _teamRepository = TeamRepositoryImpl(apiClient: _apiClient);
    _activityRepository = CatalogueActivityRepositoryImpl(
      apiClient: _apiClient,
    );
    _deleteRequestsRepository = DeleteRequestsRepositoryImpl(
      apiClient: _apiClient,
    );

    _authProvider = AuthProvider(repository);
    // Checks the stored token; the splash stays up until it answers.
    _authProvider.bootstrap();
  }

  @override
  void dispose() {
    _authProvider.dispose();
    _upgradeRequired.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<UpgradeRequiredNotifier>.value(
          value: _upgradeRequired,
        ),
        Provider<ProductsRepository>.value(value: _productsRepository),
        Provider<BooksRepository>.value(value: _booksRepository),
        Provider<ShopRepository>.value(value: _shopRepository),
        Provider<OrdersRepository>.value(value: _ordersRepository),
        Provider<ProfileRepository>.value(value: _profileRepository),
        Provider<InvoiceService>.value(value: _invoiceService),
        Provider<DashboardRepository>.value(value: _dashboardRepository),
        Provider<TeamRepository>.value(value: _teamRepository),
        Provider<CatalogueActivityRepository>.value(value: _activityRepository),
        Provider<DeleteRequestsRepository>.value(
          value: _deleteRequestsRepository,
        ),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        // The rich-text editor's toolbar needs its own strings.
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        // Every colour, type style, radius and motion token lives in
        // lib/core/theme - never style a widget with a raw value.
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.light,
        // Pops pushed screens when the user is signed out from anywhere.
        builder: (context, child) => AuthNavigatorListener(
          navigatorKey: _navigatorKey,
          child: child ?? const SizedBox.shrink(),
        ),
        // Not a fixed home screen: the gate derives it from the auth status;
        // above it, a build the server refuses sees only the update page.
        home: const UpgradeGate(child: AuthGate()),
      ),
    );
  }
}
