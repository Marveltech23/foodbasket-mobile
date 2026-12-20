import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';
import '../widgets/product_detail_sheet.dart';

class ShopScreen extends StatefulWidget {
  final AppState state;

  const ShopScreen({super.key, required this.state});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.state.shopSearchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final query = state.shopSearchQuery.trim().toLowerCase();
    final filtered = state.products.where((p) {
      if (state.shopCategoryFilter != null && p.categoryId != state.shopCategoryFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay = '${p.name} ${p.localName ?? ''} ${p.description}'.toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: TextField(
            controller: _searchController,
            onChanged: state.setShopSearchQuery,
            decoration: InputDecoration(
              hintText: 'Search yam, rice, garri, palm oil, crayfish...',
              prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.inkMuted),
              suffixIcon: state.shopSearchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        state.setShopSearchQuery('');
                      },
                      icon: const Icon(Icons.close, size: 18),
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _CategoryChip(
                label: 'All (${state.products.length})',
                selected: state.shopCategoryFilter == null,
                onTap: () => state.setShopCategoryFilter(null),
              ),
              ...state.categories.map(
                (c) => _CategoryChip(
                  label: c.name,
                  selected: state.shopCategoryFilter == c.id,
                  onTap: () => state.setShopCategoryFilter(c.id),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.brand,
            onRefresh: state.refreshCatalog,
            child: filtered.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(32),
                    children: [
                      const SizedBox(height: 40),
                      const Icon(Icons.search_off, size: 36, color: AppColors.inkMuted),
                      const SizedBox(height: 10),
                      const Text(
                        'No foodstuffs match your search',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'You can send us any Nigerian foodstuff on the Custom List tab and we will source it fresh for you.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: FilledButton(
                          onPressed: () => state.setTab(2),
                          child: const Text('Send Custom Shopping List'),
                        ),
                      ),
                    ],
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.75,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final prod = filtered[index];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => showProductDetailSheet(context, state, prod),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 4 / 3,
                                child: CachedNetworkImage(
                                  imageUrl: prod.image,
                                  fit: BoxFit.cover,
                                  placeholder: (_, _) => Container(color: AppColors.subtle),
                                  errorWidget: (_, _, _) => Container(color: AppColors.subtle),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            prod.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.ink,
                                              height: 1.25,
                                            ),
                                          ),
                                          if (prod.variants.length > 1)
                                            Text(
                                              '${prod.variants.length} sizes',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.inkMuted,
                                              ),
                                            ),
                                        ],
                                      ),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            SecurityUtils.formatNaira(prod.lowestPrice),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.all(5),
                                            decoration: BoxDecoration(
                                              color: AppColors.brand,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: const Icon(Icons.add, size: 16, color: Colors.white),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.brand,
        backgroundColor: AppColors.surface,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? Colors.white : AppColors.inkSecondary,
        ),
        side: BorderSide(color: selected ? AppColors.brand : AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        showCheckmark: false,
      ),
    );
  }
}
