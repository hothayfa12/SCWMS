import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scwms_frontend/app/theme/scwms_theme.dart';
import 'package:scwms_frontend/core/auth/auth_controller.dart';
import 'package:scwms_frontend/core/auth/auth_repository.dart';
import 'package:scwms_frontend/core/auth/user_profile.dart';
import 'package:scwms_frontend/core/errors/api_exception.dart';
import 'package:scwms_frontend/features/account/presentation/account_screen.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_models.dart';
import 'package:scwms_frontend/features/catalog/data/catalog_repository.dart';
import 'package:scwms_frontend/features/catalog/presentation/product_dialogs.dart';
import 'package:scwms_frontend/features/employees/data/employee_repository.dart';
import 'package:scwms_frontend/features/employees/presentation/employee_dialog.dart';
import 'package:scwms_frontend/features/warehouses/data/warehouse_repository.dart';
import 'package:scwms_frontend/features/warehouses/presentation/warehouse_dialogs.dart';

class _TrackingAuthRepository extends FixtureAuthRepository {
  _TrackingAuthRepository({
    UserPreferences? initialPreferences,
    this.failLoadPreferences = false,
  }) : _storedPrefs =
           initialPreferences ??
           const UserPreferences(
             theme: 'LIGHT',
             pageSize: 20,
             emailNotifications: false,
           );

  UserPreferences _storedPrefs;
  bool failLoadPreferences;
  final List<UserPreferences> savedPayloads = [];
  int profileUpdates = 0;

  @override
  Future<UserPreferences> getPreferences() async {
    if (failLoadPreferences) {
      throw const ApiFailure(
        statusCode: 503,
        code: 'SERVICE_UNAVAILABLE',
        message: 'Preferences service temporarily unavailable',
      );
    }
    return _storedPrefs;
  }

  @override
  Future<UserPreferences> savePreferences(UserPreferences prefs) async {
    savedPayloads.add(prefs);
    _storedPrefs = prefs;
    return _storedPrefs;
  }

  @override
  Future<UserProfile> updateProfile({String? fullName, String? email}) async {
    profileUpdates++;
    return super.updateProfile(fullName: fullName, email: email);
  }
}

class _ConflictCatalogRepository extends FixtureCatalogRepository {
  int? lastExpectedVersion;

  @override
  Future<ProductItem> updateProduct({
    required String id,
    required int expectedVersion,
    required String sku,
    required String name,
    required String categoryId,
    required String unitId,
    required String salePrice,
    required String status,
    String? lowStockThreshold,
    String? description,
  }) async {
    lastExpectedVersion = expectedVersion;
    throw const ApiFailure(
      statusCode: 409,
      code: 'VERSION_CONFLICT',
      message: 'Product was modified by another user',
    );
  }
}

class _RecordingEmployeeRepository extends FixtureEmployeeRepository {
  int createCalls = 0;

  @override
  Future<UserProfile> createEmployee({
    required String fullName,
    required String email,
    required String role,
    required String status,
    required String initialPassword,
    required List<String> warehouseIds,
  }) async {
    createCalls++;
    return super.createEmployee(
      fullName: fullName,
      email: email,
      role: role,
      status: status,
      initialPassword: initialPassword,
      warehouseIds: warehouseIds,
    );
  }
}

void main() {
  group('UserPreferences serialization', () {
    test('serializes true and false emailNotifications without forcing false', () {
      const enabled = UserPreferences(
        theme: 'DARK',
        pageSize: 50,
        emailNotifications: true,
      );
      expect(enabled.toWriteJson(), {
        'theme': 'DARK',
        'pageSize': 50,
        'emailNotifications': true,
      });

      const disabled = UserPreferences(
        theme: 'LIGHT',
        pageSize: 20,
        emailNotifications: false,
      );
      expect(disabled.toWriteJson(), {
        'theme': 'LIGHT',
        'pageSize': 20,
        'emailNotifications': false,
      });

      expect(enabled.toWriteJson(includeEmailNotifications: false), {
        'theme': 'DARK',
        'pageSize': 50,
      });
    });

    test('parses emailNotifications accurately from API JSON', () {
      final parsedTrue = UserPreferences.fromJson({
        'theme': 'SYSTEM',
        'pageSize': 25,
        'emailNotifications': true,
      });
      expect(parsedTrue.theme, 'SYSTEM');
      expect(parsedTrue.pageSize, 25);
      expect(parsedTrue.emailNotifications, isTrue);

      final parsedFalse = UserPreferences.fromJson({
        'theme': 'LIGHT',
        'pageSize': 10,
        'emailNotifications': false,
      });
      expect(parsedFalse.emailNotifications, isFalse);
    });
  });

  group('AccountScreen Email Notifications & persistence', () {
    testWidgets(
      'loads saved emailNotifications=true, toggles accurately, and preserves value when saving unrelated settings',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _TrackingAuthRepository(
          initialPreferences: const UserPreferences(
            theme: 'LIGHT',
            pageSize: 20,
            emailNotifications: true,
          ),
        );
        await repo.login(email: 'admin@scwms.dev', password: 'pw');

        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.notifier).bootstrap();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.light(),
              darkTheme: ScwmsTheme.dark(),
              home: const Scaffold(body: AccountScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Saving Profile (unrelated setting) must NEVER touch preferences.
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();
        expect(repo.profileUpdates, 1);
        expect(repo.savedPayloads, isEmpty);
        expect((await repo.getPreferences()).emailNotifications, isTrue);

        // 2. Open Security & Preferences tab -> Email Notifications switch loads as TRUE.
        await tester.tap(find.text('Security'));
        await tester.pumpAndSettle();

        final switchFinder = find.byKey(
          const Key('email_notifications_switch'),
        );
        expect(switchFinder, findsOneWidget);
        expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);

        // 3. Change unrelated preference (Page Size 20 -> 50) and save -> MUST preserve emailNotifications=true.
        await tester.tap(
          find.byKey(const Key('preferences_page_size_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('50 rows').last);
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('save_preferences_button')),
        );
        await tester.tap(find.byKey(const Key('save_preferences_button')));
        await tester.pumpAndSettle();

        expect(repo.savedPayloads, hasLength(1));
        expect(repo.savedPayloads.last.pageSize, 50);
        expect(repo.savedPayloads.last.emailNotifications, isTrue);

        // 4. Toggle Email Notifications OFF and save -> sends false.
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);

        await tester.ensureVisible(
          find.byKey(const Key('save_preferences_button')),
        );
        await tester.tap(find.byKey(const Key('save_preferences_button')));
        await tester.pumpAndSettle();

        expect(repo.savedPayloads, hasLength(2));
        expect(repo.savedPayloads.last.emailNotifications, isFalse);

        // 5. Toggle Email Notifications ON again and save -> sends true.
        await tester.ensureVisible(switchFinder);
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('save_preferences_button')),
        );
        await tester.tap(find.byKey(const Key('save_preferences_button')));
        await tester.pumpAndSettle();

        expect(repo.savedPayloads, hasLength(3));
        expect(repo.savedPayloads.last.emailNotifications, isTrue);
      },
    );

    testWidgets(
      'blocks saving preferences when initial load fails and recovers on Retry (Dark mode + 360px mobile)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _TrackingAuthRepository(
          initialPreferences: const UserPreferences(
            theme: 'DARK',
            pageSize: 25,
            emailNotifications: true,
          ),
          failLoadPreferences: true,
        );
        await repo.login(email: 'admin@scwms.dev', password: 'pw');

        final container = ProviderContainer(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
        );
        addTearDown(container.dispose);
        await container.read(authControllerProvider.notifier).bootstrap();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: ScwmsTheme.light(),
              darkTheme: ScwmsTheme.dark(),
              themeMode: ThemeMode.dark,
              home: const Scaffold(body: AccountScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Security'));
        await tester.pumpAndSettle();

        // Load error shown, save button disabled so saved backend preference cannot be overwritten.
        expect(
          find.text('Preferences service temporarily unavailable'),
          findsOneWidget,
        );
        final saveBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('save_preferences_button')),
        );
        expect(saveBtn.onPressed, isNull);

        // Recover and retry -> loads real emailNotifications=true
        repo.failLoadPreferences = false;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('email_notifications_switch')),
              )
              .value,
          isTrue,
        );
        expect(
          tester
              .widget<ElevatedButton>(
                find.byKey(const Key('save_preferences_button')),
              )
              .onPressed,
          isNotNull,
        );
      },
    );
  });

  group('Warehouse Officer validation & 409 conflict handling', () {
    const warehouses = [
      WarehouseItem(
        id: '1',
        name: 'Central Hub',
        address: 'Zone A',
        status: 'ACTIVE',
        code: 'WH-01',
        version: 1,
      ),
    ];

    testWidgets(
      'EmployeeFormDialog blocks ACTIVE WO without warehouse and succeeds once assigned',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final empRepo = _RecordingEmployeeRepository();
        final container = ProviderContainer(
          overrides: [employeeRepositoryProvider.overrideWithValue(empRepo)],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: EmployeeFormDialog(warehouses: warehouses),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Fill valid name, email, password; default role is WO + ACTIVE with 0 warehouses selected.
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Warehouse Test Officer');
        await tester.enterText(fields.at(1), 'wo.validation@scwms.dev');
        await tester.enterText(fields.at(2), 'StrongPass1234!');

        await tester.tap(find.text('Save Employee'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Active Warehouse Officers must have at least one assigned warehouse.',
          ),
          findsOneWidget,
        );
        expect(empRepo.createCalls, 0);

        // Select WH-01 and submit -> succeeds.
        await tester.tap(find.byType(CheckboxListTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Employee'));
        await tester.pumpAndSettle();

        expect(empRepo.createCalls, 1);
      },
    );

    testWidgets(
      'AssignEmployeeDialog rejects clearing last warehouse for ACTIVE WO',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const activeWo = UserProfile(
          id: '3',
          fullName: 'Omar Farooq',
          email: 'wo@scwms.dev',
          role: UserRole.wo,
          status: 'ACTIVE',
          warehouseIds: ['1'],
          warehouses: [WarehouseRef(id: '1', name: 'Central Hub', code: 'WH-01')],
          permissions: [],
          mustChangePassword: false,
          version: 2,
        );

        final container = ProviderContainer(
          overrides: [
            warehouseRepositoryProvider.overrideWithValue(
              FixtureWarehouseRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: AssignEmployeeDialog(
                  warehouse: warehouses.first,
                  allWarehouses: warehouses,
                  employees: const [activeWo],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Uncheck the only warehouse and try to save.
        await tester.tap(find.byType(CheckboxListTile).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Assignment'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Active Warehouse Officers must have at least one assigned warehouse.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ProductFormDialog sends expectedVersion and displays clear 409 Version Conflict guidance',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final conflictRepo = _ConflictCatalogRepository();
        final container = ProviderContainer(
          overrides: [catalogRepositoryProvider.overrideWithValue(conflictRepo)],
        );
        addTearDown(container.dispose);

        const existing = ProductItem(
          id: '10',
          sku: 'SKU-409',
          name: 'Surgical Gloves',
          categoryId: '1',
          categoryName: 'Medical',
          unitId: '1',
          unitName: 'Box',
          salePrice: '15.00',
          currency: 'USD',
          status: 'ACTIVE',
          lowStockThreshold: '10',
          version: 7,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: ProductFormDialog(
                  categories: const [CategoryItem(id: '1', name: 'Medical')],
                  units: const [
                    UnitItem(
                      id: '1',
                      code: 'BOX',
                      name: 'Box',
                      quantityScale: 0,
                    ),
                  ],
                  existing: existing,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final saveButton = find.byType(ElevatedButton).first;
        await tester.ensureVisible(saveButton);
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(conflictRepo.lastExpectedVersion, 7);
        expect(find.textContaining('Version conflict (409)'), findsOneWidget);
      },
    );
  });
}
