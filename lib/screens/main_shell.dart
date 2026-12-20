import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import 'basket_checkout_sheet.dart';
import 'custom_list_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'shop_screen.dart';

class MainShell extends StatelessWidget {
  final AppState state;

  const MainShell({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final pages = [
          HomeScreen(state: state),
          ShopScreen(state: state),
          CustomListScreen(state: state),
          OrdersScreen(state: state),
        ];

        final orderBadgeCount = state.activeOrderCount + state.pendingQuotationCount;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Food Basket',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'Abuja · Your Market, Delivered.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: AppColors.inkMuted,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(44, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => showBasketCheckoutSheet(context, state),
                  icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                  label: Text(
                    state.cartItemCount > 0 ? '${state.cartItemCount}' : 'Basket',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1),
            ),
          ),
          body: Stack(
            children: [
              IndexedStack(index: state.currentTabIndex, children: pages),
              if (state.cartItemCount > 0 && state.currentTabIndex < 2)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Material(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(14),
                    elevation: 4,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => showBasketCheckoutSheet(context, state),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${state.cartItemCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'View Basket',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Text(
                              SecurityUtils.formatNaira(state.cartSubtotal),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: state.currentTabIndex,
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.brandSoft,
            surfaceTintColor: Colors.transparent,
            onDestinationSelected: (idx) => state.setTab(idx),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: AppColors.brand),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront, color: AppColors.brand),
                label: 'Shop',
              ),
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long, color: AppColors.brand),
                label: 'Custom List',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: orderBadgeCount > 0,
                  label: Text('$orderBadgeCount'),
                  child: const Icon(Icons.local_shipping_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: orderBadgeCount > 0,
                  label: Text('$orderBadgeCount'),
                  child: const Icon(Icons.local_shipping, color: AppColors.brand),
                ),
                label: 'Orders',
              ),
            ],
          ),
        );
      },
    );
  }
}
