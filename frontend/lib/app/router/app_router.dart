import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/account/presentation/change_password_dialog.dart';
import '../../features/audit/presentation/audit_log_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/catalog/presentation/product_details_screen.dart';
import '../../features/catalog/presentation/products_screen.dart';
import '../../features/customers/presentation/customer_details_screen.dart';
import '../../features/customers/presentation/customers_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/employees/presentation/employees_screen.dart';
import '../../features/inventory/presentation/inventory_screen.dart';
import '../../features/inventory/presentation/stock_movements_screen.dart';
import '../../features/procurement/presentation/create_purchase_order_screen.dart';
import '../../features/procurement/presentation/purchase_order_details_screen.dart';
import '../../features/procurement/presentation/purchase_orders_screen.dart';
import '../../features/procurement/presentation/receive_goods_screen.dart';
import '../../features/reports/presentation/reports_screen.dart';
import '../../features/sales/presentation/create_sales_order_screen.dart';
import '../../features/sales/presentation/sales_order_details_screen.dart';
import '../../features/sales/presentation/sales_orders_screen.dart';
import '../../features/shipments/presentation/shipment_details_screen.dart';
import '../../features/shipments/presentation/shipments_screen.dart';
import '../../features/suppliers/presentation/supplier_details_screen.dart';
import '../../features/suppliers/presentation/suppliers_screen.dart';
import '../../features/warehouses/presentation/warehouse_details_screen.dart';
import '../../features/warehouses/presentation/warehouses_screen.dart';
import '../shell/app_shell.dart';
import '../theme/scwms_theme.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authControllerProvider, (_, __) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);
  String? pendingLocation;

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (auth.status == AuthStatus.initializing) {
        if (loc != '/loading' &&
            loc != '/login' &&
            loc != '/force-password-change') {
          pendingLocation = state.uri.toString();
        }
        return loc == '/loading' ? null : '/loading';
      }

      if (!auth.isAuthenticated) {
        return loc == '/login' ? null : '/login';
      }

      if (auth.mustChangePassword) {
        return loc == '/force-password-change'
            ? null
            : '/force-password-change';
      }

      if (loc == '/login' ||
          loc == '/loading' ||
          loc == '/force-password-change') {
        final target = pendingLocation;
        pendingLocation = null;
        if (target != null &&
            target.isNotEmpty &&
            target != '/login' &&
            target != '/loading' &&
            auth.user!.canAccessRoute(target)) {
          return target;
        }
        return '/dashboard';
      }

      if (!auth.user!.canAccessRoute(loc)) {
        return '/forbidden';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/loading',
        builder:
            (_, __) => const Scaffold(
              backgroundColor: ScwmsColors.background,
              body: Center(child: CircularProgressIndicator()),
            ),
      ),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
        path: '/force-password-change',
        builder: (_, __) => const ChangePasswordDialog(forced: true),
      ),
      ShellRoute(
        builder: (context, state, child) {
          final loc = state.matchedLocation;
          final (section, page) = _breadcrumbsFor(loc);
          return AppShell(
            currentPath: loc,
            breadcrumbSection: section,
            breadcrumbPage: page,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardScreen(),
          ),
          GoRoute(path: '/account', builder: (_, __) => const AccountScreen()),
          GoRoute(
            path: '/forbidden',
            builder: (_, __) => const _AccessDeniedView(),
          ),
          // Phase 3 Master Data routes (implemented)
          GoRoute(
            path: '/products',
            builder: (_, __) => const ProductsScreen(),
          ),
          GoRoute(
            path: '/products/:id',
            builder:
                (_, state) => ProductDetailsScreen(
                  productId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/suppliers',
            builder: (_, __) => const SuppliersScreen(),
          ),
          GoRoute(
            path: '/suppliers/:id',
            builder:
                (_, state) => SupplierDetailsScreen(
                  supplierId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/purchase-orders',
            builder: (_, __) => const PurchaseOrdersScreen(),
          ),
          GoRoute(
            path: '/purchase-orders/new',
            builder: (_, __) => const CreatePurchaseOrderScreen(),
          ),
          GoRoute(
            path: '/purchase-orders/:id',
            builder:
                (_, state) => PurchaseOrderDetailsScreen(
                  orderId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/purchase-orders/:id/edit',
            builder:
                (_, state) => CreatePurchaseOrderScreen(
                  orderId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/purchase-orders/:id/receive',
            builder:
                (_, state) => ReceiveGoodsScreen(
                  orderId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/warehouses',
            builder: (_, __) => const WarehousesScreen(),
          ),
          GoRoute(
            path: '/warehouses/:id',
            builder:
                (_, state) => WarehouseDetailsScreen(
                  warehouseId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/inventory',
            builder: (_, __) => const InventoryScreen(),
          ),
          GoRoute(
            path: '/inventory/movements',
            builder: (_, __) => const StockMovementsScreen(),
          ),
          GoRoute(
            path: '/customers',
            builder: (_, __) => const CustomersScreen(),
          ),
          GoRoute(
            path: '/customers/:id',
            builder:
                (_, state) => CustomerDetailsScreen(
                  customerId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/sales-orders',
            builder: (_, __) => const SalesOrdersScreen(),
          ),
          GoRoute(
            path: '/sales-orders/new',
            builder: (_, __) => const CreateSalesOrderScreen(),
          ),
          GoRoute(
            path: '/sales-orders/:id',
            builder:
                (_, state) => SalesOrderDetailsScreen(
                  orderId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(
            path: '/shipments',
            builder: (_, __) => const ShipmentsScreen(),
          ),
          GoRoute(
            path: '/shipments/:id',
            builder:
                (_, state) => ShipmentDetailsScreen(
                  shipmentId: state.pathParameters['id'] ?? '',
                ),
          ),
          GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
          GoRoute(
            path: '/employees',
            builder: (_, __) => const EmployeesScreen(),
          ),
          GoRoute(
            path: '/audit-log',
            builder: (_, __) => const AuditLogScreen(),
          ),
        ],
      ),
    ],
  );
});

(String, String) _breadcrumbsFor(String path) {
  if (path == '/dashboard') return ('Overview', 'Dashboard');
  if (path == '/account') return ('Account', 'My Account');
  if (path == '/forbidden') return ('Security', 'Access Denied');
  if (path.startsWith('/products')) return ('Procurement', 'Products');
  if (path.startsWith('/suppliers')) return ('Procurement', 'Suppliers');
  if (path.startsWith('/purchase-orders')) {
    return ('Procurement', 'Purchase Orders');
  }
  if (path.startsWith('/warehouses')) return ('Warehouse', 'Warehouses');
  if (path.startsWith('/inventory/movements')) {
    return ('Warehouse', 'Stock Movements');
  }
  if (path.startsWith('/inventory')) return ('Warehouse', 'Inventory');
  if (path.startsWith('/customers')) return ('Sales', 'Customers');
  if (path.startsWith('/sales-orders')) return ('Sales', 'Sales Orders');
  if (path.startsWith('/shipments')) return ('Sales', 'Shipments');
  if (path.startsWith('/reports')) return ('Management', 'Reports');
  if (path.startsWith('/employees')) return ('Management', 'Employees');
  if (path.startsWith('/audit-log')) return ('Management', 'Audit Log');
  return ('SCWMS', 'Overview');
}

class _AccessDeniedView extends StatelessWidget {
  const _AccessDeniedView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: ScwmsColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ScwmsColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 40,
                color: ScwmsColors.error,
              ),
              const SizedBox(height: 12),
              const Text(
                'Access Denied',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Your role does not have permission to access this screen.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: ScwmsColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => context.go('/dashboard'),
                child: const Text('Return to Dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
