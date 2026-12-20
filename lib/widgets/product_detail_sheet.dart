import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/security_utils.dart';

Future<void> showProductDetailSheet(
  BuildContext context,
  AppState state,
  ProductModel product,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _ProductDetailSheetBody(state: state, product: product),
  );
}

class _ProductDetailSheetBody extends StatefulWidget {
  final AppState state;
  final ProductModel product;

  const _ProductDetailSheetBody({required this.state, required this.product});

  @override
  State<_ProductDetailSheetBody> createState() => _ProductDetailSheetBodyState();
}

class _ProductDetailSheetBodyState extends State<_ProductDetailSheetBody> {
  late ProductVariantModel _selectedVariant;
  int _quantity = 1;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedVariant = widget.product.variants.isNotEmpty
        ? widget.product.variants.first
        : const ProductVariantModel(
            id: 'default',
            name: 'Standard',
            unit: 'pack',
            unitAmount: 1,
            price: 0,
            inStock: false,
          );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final lineTotal = _selectedVariant.price * _quantity;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: CachedNetworkImage(
                    imageUrl: product.image,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => Container(color: AppColors.subtle),
                    errorWidget: (_, _, _) => Container(
                      color: AppColors.subtle,
                      alignment: Alignment.center,
                      child: const Icon(Icons.shopping_basket_outlined, color: AppColors.inkMuted, size: 32),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (product.localName != null && product.localName!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              product.localName!,
                              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    SecurityUtils.formatNaira(_selectedVariant.price),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
              if (product.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  product.description,
                  style: const TextStyle(fontSize: 14, color: AppColors.inkSecondary, height: 1.5),
                ),
              ],
              if (product.sourcingOrigin != null && product.sourcingOrigin!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.verified_outlined, size: 16, color: AppColors.brand),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        product.sourcingOrigin!,
                        style: const TextStyle(fontSize: 13, color: AppColors.inkSecondary),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              const Text(
                'Select Size / Measure',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink),
              ),
              const SizedBox(height: 8),
              ...product.variants.map((v) {
                final isSelected = v.id == _selectedVariant.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: v.inStock ? () => setState(() => _selectedVariant = v) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.brandSoft : AppColors.canvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? AppColors.brand : AppColors.line,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 18,
                            color: isSelected ? AppColors.brand : AppColors.inkMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              v.name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: v.inStock ? AppColors.ink : AppColors.inkMuted,
                              ),
                            ),
                          ),
                          Text(
                            v.inStock ? SecurityUtils.formatNaira(v.price) : 'Out of stock',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: v.inStock ? AppColors.ink : AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              TextField(
                controller: _noteController,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Shopper Note (Optional)',
                  hintText: 'e.g. Pick firm tubers, well-dried, separate peppers...',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.subtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                          icon: const Icon(Icons.remove, size: 18),
                          tooltip: 'Decrease quantity',
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '$_quantity',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _quantity < 500 ? () => setState(() => _quantity++) : null,
                          icon: const Icon(Icons.add, size: 18),
                          tooltip: 'Increase quantity',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _selectedVariant.inStock && _selectedVariant.price > 0
                          ? () async {
                              await widget.state.addToCart(
                                product,
                                _selectedVariant,
                                quantity: _quantity,
                                specialInstructions: _noteController.text.trim().isEmpty
                                    ? null
                                    : _noteController.text.trim(),
                              );
                              if (!context.mounted) return;
                              Navigator.of(context).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Added $_quantity × ${product.name} to basket'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          : null,
                      child: Text('Add · ${SecurityUtils.formatNaira(lineTotal)}'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
