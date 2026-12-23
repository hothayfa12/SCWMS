import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/user_profile.dart';
import '../../core/config/app_config.dart';
import '../../core/formatters/scwms_formatters.dart';
import '../theme/scwms_theme.dart';

class _NavItem {
  const _NavItem({
    required this.label,
    required this.path,
    required this.icon,
    required this.section,
    this.requiredPermission,
  });

  final String label;
  final String path;
  final IconData icon;
  final String section;
  final String? requiredPermission;
}

const List<_NavItem> _allNavItems = [
  _NavItem(
    label: 'Dashboard',
    path: '/dashboard',
    icon: Icons.dashboard_outlined,
    section: 'OVERVIEW',
  ),
  _NavItem(
    label: 'Products',
    path: '/products',
    icon: Icons.inventory_2_outlined,
    section: 'PROCUREMENT',
    requiredPermission: 'PRODUCT_READ',
  ),
  _NavItem(
    label: 'Suppliers',
    path: '/suppliers',
    icon: Icons.local_shipping_outlined,
    section: 'PROCUREMENT',
    requiredPermission: 'SUPPLIER_READ',
  ),
  _NavItem(
    label: 'Purchase Orders',
    path: '/purchase-orders',
    icon: Icons.shopping_cart_outlined,
    section: 'PROCUREMENT',
    requiredPermission: 'PURCHASE_READ',
  ),
  _NavItem(
    label: 'Warehouses',
    path: '/warehouses',
    icon: Icons.warehouse_outlined,
    section: 'WAREHOUSE',
    requiredPermission: 'WAREHOUSE_READ',
  ),
  _NavItem(
    label: 'Inventory',
    path: '/inventory',
    icon: Icons.fact_check_outlined,
    section: 'WAREHOUSE',
    requiredPermission: 'INVENTORY_READ',
  ),
  _NavItem(
    label: 'Stock Movements',
    path: '/inventory/movements',
    icon: Icons.swap_horiz_outlined,
    section: 'WAREHOUSE',
    requiredPermission: 'MOVEMENT_READ',
  ),
  _NavItem(
    label: 'Customers',
    path: '/customers',
    icon: Icons.people_outline,
    section: 'SALES',
    requiredPermission: 'CUSTOMER_READ',
  ),
  _NavItem(
    label: 'Sales Orders',
    path: '/sales-orders',
    icon: Icons.receipt_long_outlined,
    section: 'SALES',
    requiredPermission: 'SALE_READ',
  ),
  _NavItem(
    label: 'Shipments',
    path: '/shipments',
    icon: Icons.local_mall_outlined,
    section: 'SALES',
    requiredPermission: 'SHIPMENT_READ',
  ),
  _NavItem(
    label: 'Reports',
    path: '/reports',
    icon: Icons.bar_chart_outlined,
    section: 'MANAGEMENT',
  ),
  _NavItem(
    label: 'Employees',
    path: '/employees',
    icon: Icons.badge_outlined,
    section: 'MANAGEMENT',
    requiredPermission: 'USER_MANAGE',
  ),
  _NavItem(
    label: 'Audit Log',
    path: '/audit-log',
    icon: Icons.history_outlined,
    section: 'MANAGEMENT',
    requiredPermission: 'AUDIT_READ',
  ),
];

/// Responsive SCWMS App Shell strictly following `DESIGN.md` breakpoints:
/// - `>= 1440px`: Expanded sidebar (`248px`)
/// - `1024px .. 1439px`: Compact desktop sidebar (`216px`)
/// - `768px .. 1023px`: Collapsed icon rail (`72px`) with tooltips
/// - `< 768px`: Slide-out `Drawer` triggered from top header
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.currentPath,
    required this.breadcrumbSection,
    required this.breadcrumbPage,
    required this.child,
  });

  final String currentPath;
  final String breadcrumbSection;
  final String breadcrumbPage;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    if (user == null) return child;

    final width = MediaQuery.sizeOf(context).width;
    final isDrawerMode = width < 768;
    final isCollapsedRail = width >= 768 && width < 1024;
    final sidebarWidth = width >= 1440 ? 248.0 : (width >= 1024 ? 216.0 : 72.0);

    final sidebar = _ScwmsSidebar(
      user: user,
      currentPath: currentPath,
      collapsed: isCollapsedRail && !isDrawerMode,
      width: isDrawerMode ? 248.0 : sidebarWidth,
      onNavigate: (path) {
        if (isDrawerMode) Navigator.of(context).pop();
        context.go(path);
      },
      onLogout: () async {
        if (isDrawerMode) Navigator.of(context).pop();
        await ref.read(authControllerProvider.notifier).logout();
      },
    );

    return Scaffold(
      backgroundColor: ScwmsColors.background,
      drawer: isDrawerMode ? Drawer(width: 248, child: sidebar) : null,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isDrawerMode) sidebar,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TopHeader(
                  user: user,
                  breadcrumbSection: breadcrumbSection,
                  breadcrumbPage: breadcrumbPage,
                  showMenuButton: isDrawerMode,
                  onAccount: () => context.go('/account'),
                  onLogout:
                      () => ref.read(authControllerProvider.notifier).logout(),
                ),
                if (AppConfig.useFixtures)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 6,
                    ),
                    color: ScwmsColors.warningBg,
                    child: const Row(
                      children: [
                        Icon(
                          Icons.science_outlined,
                          size: 16,
                          color: ScwmsColors.warningFg,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Isolated Development Fixture Mode — Not connected to live Spring Boot API.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: ScwmsColors.warningFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScwmsSidebar extends StatelessWidget {
  const _ScwmsSidebar({
    required this.user,
    required this.currentPath,
    required this.collapsed,
    required this.width,
    required this.onNavigate,
    required this.onLogout,
  });

  final UserProfile user;
  final String currentPath;
  final bool collapsed;
  final double width;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;

  List<_NavItem> _visibleItems() {
    return _allNavItems.where((item) {
      if (item.path == '/reports') {
        return user.hasPermission('REPORT_INVENTORY') ||
            user.hasPermission('REPORT_PROCUREMENT') ||
            user.hasPermission('REPORT_SALES');
      }
      if (item.requiredPermission == null) return true;
      return user.hasPermission(item.requiredPermission!);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleItems();
    const sections = [
      'OVERVIEW',
      'PROCUREMENT',
      'WAREHOUSE',
      'SALES',
      'MANAGEMENT',
    ];

    return Container(
      width: width,
      color: ScwmsColors.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Brand header
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 16 : 20,
              vertical: 18,
            ),
            child: Row(
              mainAxisAlignment:
                  collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ScwmsColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.warehouse_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                if (!collapsed) ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SCWMS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        Text(
                          'Supply Chain & Warehouse',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Grouped navigation
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: collapsed ? 10 : 12,
                vertical: 4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final section in sections) ...[
                    Builder(
                      builder: (context) {
                        final items =
                            visible.where((i) => i.section == section).toList();
                        if (items.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!collapsed)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  14,
                                  10,
                                  6,
                                ),
                                child: Text(
                                  section,
                                  style: const TextStyle(
                                    color: ScwmsColors.sidebarSection,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              )
                            else
                              const SizedBox(height: 10),
                            for (final item in items)
                              _SidebarTile(
                                label: item.label,
                                icon: item.icon,
                                collapsed: collapsed,
                                selected: _isSelected(item.path),
                                onTap: () => onNavigate(item.path),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Bottom Account section
          const Divider(color: Color(0xFF1E293B), height: 1),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 10 : 12,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!collapsed)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(10, 4, 10, 6),
                    child: Text(
                      'ACCOUNT',
                      style: TextStyle(
                        color: ScwmsColors.sidebarSection,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                _SidebarTile(
                  label: 'My Account',
                  icon: Icons.account_circle_outlined,
                  collapsed: collapsed,
                  selected: currentPath == '/account',
                  onTap: () => onNavigate('/account'),
                ),
                _SidebarTile(
                  label: 'Logout',
                  icon: Icons.logout_outlined,
                  collapsed: collapsed,
                  selected: false,
                  onTap: onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isSelected(String path) {
    if (path == '/inventory') {
      return currentPath == '/inventory';
    }
    return currentPath == path || currentPath.startsWith('$path/');
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.label,
    required this.icon,
    required this.collapsed,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool collapsed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg =
        selected
            ? ScwmsColors.primary.withValues(alpha: 0.22)
            : Colors.transparent;
    final fg = selected ? Colors.white : ScwmsColors.sidebarText;

    final tile = Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: Colors.white.withValues(alpha: 0.06),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 0 : 12,
              vertical: 10,
            ),
            child: Row(
              mainAxisAlignment:
                  collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
              children: [
                Icon(icon, size: 19, color: fg),
                if (!collapsed) ...[
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: collapsed ? Tooltip(message: label, child: tile) : tile,
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({
    required this.user,
    required this.breadcrumbSection,
    required this.breadcrumbPage,
    required this.showMenuButton,
    required this.onAccount,
    required this.onLogout,
  });

  final UserProfile user;
  final String breadcrumbSection;
  final String breadcrumbPage;
  final bool showMenuButton;
  final VoidCallback onAccount;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: ScwmsColors.surface,
        border: Border(bottom: BorderSide(color: ScwmsColors.border)),
      ),
      child: Row(
        children: [
          if (showMenuButton) ...[
            Builder(
              builder:
                  (ctx) => IconButton(
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                    tooltip: 'Open navigation',
                  ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Row(
              children: [
                Text(
                  breadcrumbSection,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: ScwmsColors.textSecondary,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '/',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: ScwmsColors.textSecondary,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    breadcrumbPage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: ScwmsColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Account menu',
            offset: const Offset(0, 48),
            onSelected: (value) {
              if (value == 'account') onAccount();
              if (value == 'logout') onLogout();
            },
            itemBuilder:
                (context) => const [
                  PopupMenuItem(value: 'account', child: Text('My Account')),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'logout', child: Text('Sign Out')),
                ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: ScwmsColors.primaryTint,
                  child: Text(
                    ScwmsFormatters.initials(user.fullName),
                    style: const TextStyle(
                      color: ScwmsColors.primaryDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: ScwmsColors.textPrimary,
                      ),
                    ),
                    Text(
                      user.role.displayLabel,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: ScwmsColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: ScwmsColors.textSecondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
