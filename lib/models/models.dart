class AbujaDistrict {
  final String id;
  final String name;
  final String zone;
  final String estimatedHours;
  final double lat;
  final double lng;

  const AbujaDistrict({
    required this.id,
    required this.name,
    required this.zone,
    required this.estimatedHours,
    required this.lat,
    required this.lng,
  });
}

class CategoryModel {
  final String id;
  final String name;
  final String slug;
  final String description;
  final String image;
  final int itemCount;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.image,
    this.itemCount = 0,
  });

  factory CategoryModel.fromDb(Map<String, dynamic> row) {
    return CategoryModel(
      id: (row['id'] ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      slug: (row['slug'] ?? row['id'] ?? '').toString(),
      description: (row['description'] ?? '').toString(),
      image: (row['image'] ?? '').toString(),
      itemCount: int.tryParse('${row['item_count'] ?? 0}') ?? 0,
    );
  }
}

class ProductVariantModel {
  final String id;
  final String name;
  final String unit;
  final double unitAmount;
  final int price;
  final bool inStock;

  const ProductVariantModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.unitAmount,
    required this.price,
    required this.inStock,
  });

  factory ProductVariantModel.fromDb(Map<String, dynamic> row) {
    return ProductVariantModel(
      id: (row['id'] ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      unit: (row['unit'] ?? 'pack').toString(),
      unitAmount: double.tryParse('${row['unit_amount'] ?? 1}') ?? 1,
      price: (num.tryParse('${row['price'] ?? 0}') ?? 0).round(),
      inStock: row['in_stock'] != false,
    );
  }
}

class ProductModel {
  final String id;
  final String name;
  final String? localName;
  final String categoryId;
  final String description;
  final String? storageTips;
  final String? sourcingOrigin;
  final String image;
  final List<ProductVariantModel> variants;
  final bool isPopular;
  final bool inStock;

  const ProductModel({
    required this.id,
    required this.name,
    this.localName,
    required this.categoryId,
    required this.description,
    this.storageTips,
    this.sourcingOrigin,
    required this.image,
    required this.variants,
    this.isPopular = false,
    this.inStock = true,
  });

  int get lowestPrice {
    if (variants.isEmpty) return 0;
    return variants.map((v) => v.price).reduce((a, b) => a < b ? a : b);
  }

  factory ProductModel.fromDb(Map<String, dynamic> row) {
    final rawVars = (row['product_variants'] as List<dynamic>? ?? [])
        .map((v) => ProductVariantModel.fromDb(Map<String, dynamic>.from(v as Map)))
        .toList()
      ..sort((a, b) => a.price.compareTo(b.price));

    return ProductModel(
      id: (row['id'] ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      localName: row['local_name']?.toString(),
      categoryId: (row['category_id'] ?? row['category'] ?? '').toString(),
      description: (row['description'] ?? '').toString(),
      storageTips: row['storage_tips']?.toString(),
      sourcingOrigin: row['sourcing_origin']?.toString(),
      image: (row['image'] ?? '').toString(),
      variants: rawVars,
      isPopular: row['is_popular'] == true,
      inStock: row['in_stock'] != false,
    );
  }
}

class CartItemModel {
  final String productId;
  final String variantId;
  final String productName;
  final String variantName;
  final String unit;
  final int unitPrice;
  final int quantity;
  final String image;
  final String? specialInstructions;

  const CartItemModel({
    required this.productId,
    required this.variantId,
    required this.productName,
    required this.variantName,
    required this.unit,
    required this.unitPrice,
    required this.quantity,
    required this.image,
    this.specialInstructions,
  });

  int get lineSubtotal => unitPrice * quantity;

  CartItemModel copyWith({int? quantity, String? specialInstructions}) {
    return CartItemModel(
      productId: productId,
      variantId: variantId,
      productName: productName,
      variantName: variantName,
      unit: unit,
      unitPrice: unitPrice,
      quantity: quantity ?? this.quantity,
      image: image,
      specialInstructions: specialInstructions ?? this.specialInstructions,
    );
  }

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'variantId': variantId,
        'productName': productName,
        'variantName': variantName,
        'unit': unit,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'image': image,
        'specialInstructions': specialInstructions,
      };

  factory CartItemModel.fromJson(Map<String, dynamic> json) => CartItemModel(
        productId: (json['productId'] ?? '').toString(),
        variantId: (json['variantId'] ?? '').toString(),
        productName: (json['productName'] ?? '').toString(),
        variantName: (json['variantName'] ?? '').toString(),
        unit: (json['unit'] ?? '').toString(),
        unitPrice: (num.tryParse('${json['unitPrice'] ?? 0}') ?? 0).round(),
        quantity: (num.tryParse('${json['quantity'] ?? 1}') ?? 1).round().clamp(1, 500),
        image: (json['image'] ?? '').toString(),
        specialInstructions: json['specialInstructions']?.toString(),
      );
}

class CustomerProfile {
  final String name;
  final String phone;
  final String email;
  final String address;
  final String district;
  final String? landmark;

  const CustomerProfile({
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.district,
    this.landmark,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'email': email,
        'address': address,
        'district': district,
        'landmark': landmark,
      };

  factory CustomerProfile.fromJson(Map<String, dynamic> json) => CustomerProfile(
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        district: (json['district'] ?? 'Wuse 1 & 2').toString(),
        landmark: json['landmark']?.toString(),
      );
}

class OrderStatusEvent {
  final String status;
  final String timestamp;
  final String note;

  const OrderStatusEvent({
    required this.status,
    required this.timestamp,
    required this.note,
  });

  factory OrderStatusEvent.fromJson(Map<String, dynamic> json) => OrderStatusEvent(
        status: (json['status'] ?? '').toString(),
        timestamp: (json['timestamp'] ?? '').toString(),
        note: (json['note'] ?? '').toString(),
      );
}

class OrderItemModel {
  final String productName;
  final String variantName;
  final int unitPrice;
  final int quantity;
  final int subtotal;

  const OrderItemModel({
    required this.productName,
    required this.variantName,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  factory OrderItemModel.fromDb(Map<String, dynamic> row) => OrderItemModel(
        productName: (row['product_name'] ?? row['productName'] ?? '').toString(),
        variantName: (row['variant_name'] ?? row['variantName'] ?? '').toString(),
        unitPrice: (num.tryParse('${row['unit_price'] ?? row['unitPrice'] ?? 0}') ?? 0).round(),
        quantity: (num.tryParse('${row['quantity'] ?? 1}') ?? 1).round(),
        subtotal: (num.tryParse('${row['subtotal'] ?? 0}') ?? 0).round(),
      );
}

class AssignedRiderModel {
  final String name;
  final String phone;
  final String? vehicleType;
  final String? vehiclePlate;
  final String? eta;
  final String? dispatchNote;

  /// Delivery fare the customer pays this rider directly on arrival (NGN).
  final int? riderFare;

  const AssignedRiderModel({
    required this.name,
    required this.phone,
    this.vehicleType,
    this.vehiclePlate,
    this.eta,
    this.dispatchNote,
    this.riderFare,
  });

  factory AssignedRiderModel.fromJson(Map<String, dynamic> json) => AssignedRiderModel(
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        vehicleType: json['vehicleType']?.toString(),
        vehiclePlate: json['vehiclePlate']?.toString(),
        eta: json['eta']?.toString(),
        dispatchNote: json['dispatchNote']?.toString(),
        riderFare: num.tryParse('${json['riderFare'] ?? ''}')?.round(),
      );
}

class OrderModel {
  final String id;
  final String orderNumber;
  final String createdAt;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  final String deliveryAddress;
  final String district;
  final int subtotal;
  final int deliveryFee;
  final int total;
  final String paymentStatus;
  final String orderStatus;
  final String? deliveryPin;
  final bool isCustomListOrder;
  final List<OrderItemModel> items;
  final List<OrderStatusEvent> statusHistory;
  final AssignedRiderModel? assignedRider;

  /// Status-only row from the public tracker: the server leaves out personal
  /// details unless the customer's phone number is sent (migration 007).
  final bool isLimited;

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.createdAt,
    required this.customerName,
    required this.customerPhone,
    required this.customerEmail,
    required this.deliveryAddress,
    required this.district,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.paymentStatus,
    required this.orderStatus,
    this.deliveryPin,
    this.isCustomListOrder = false,
    required this.items,
    required this.statusHistory,
    this.assignedRider,
    this.isLimited = false,
  });

  /// Keeps the personal details [prev] already has when this row is limited.
  OrderModel mergedWith(OrderModel? prev) {
    if (!isLimited || prev == null) return this;
    return OrderModel(
      id: id,
      orderNumber: orderNumber,
      createdAt: createdAt,
      customerName: prev.customerName,
      customerPhone: prev.customerPhone,
      customerEmail: prev.customerEmail,
      deliveryAddress: prev.deliveryAddress,
      district: district.isNotEmpty ? district : prev.district,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      total: total,
      paymentStatus: paymentStatus,
      orderStatus: orderStatus,
      deliveryPin: prev.deliveryPin,
      isCustomListOrder: isCustomListOrder,
      items: items,
      statusHistory: statusHistory,
      assignedRider: prev.assignedRider,
      isLimited: prev.isLimited,
    );
  }

  factory OrderModel.fromDb(Map<String, dynamic> row) {
    final rawItems = (row['order_items'] as List<dynamic>? ?? [])
        .map((e) => OrderItemModel.fromDb(Map<String, dynamic>.from(e as Map)))
        .toList();
    final rawHistory = (row['status_history'] as List<dynamic>? ?? [])
        .map((e) => OrderStatusEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final rawRider = row['assigned_rider'];
    return OrderModel(
      id: (row['id'] ?? '').toString(),
      orderNumber: (row['order_number'] ?? '').toString(),
      createdAt: (row['created_at'] ?? '').toString(),
      customerName: (row['customer_name'] ?? '').toString(),
      customerPhone: (row['customer_phone'] ?? '').toString(),
      customerEmail: (row['customer_email'] ?? '').toString(),
      deliveryAddress: (row['delivery_address'] ?? '').toString(),
      district: (row['district'] ?? '').toString(),
      subtotal: (num.tryParse('${row['subtotal'] ?? 0}') ?? 0).round(),
      deliveryFee: (num.tryParse('${row['delivery_fee'] ?? 0}') ?? 0).round(),
      total: (num.tryParse('${row['total'] ?? 0}') ?? 0).round(),
      paymentStatus: (row['payment_status'] ?? 'pending').toString(),
      orderStatus: (row['order_status'] ?? 'order_received').toString(),
      deliveryPin: row['delivery_pin']?.toString(),
      isCustomListOrder: row['is_custom_list_order'] == true,
      items: rawItems,
      statusHistory: rawHistory,
      assignedRider: rawRider is Map && (rawRider['name'] ?? '').toString().isNotEmpty
          ? AssignedRiderModel.fromJson(Map<String, dynamic>.from(rawRider))
          : null,
      isLimited: row['limited'] == true,
    );
  }
}

class QuotationLineItemModel {
  final String foodstuffName;
  final String quantityQuoted;
  final String unit;
  final int unitPrice;
  final int itemSubtotal;
  final String? staffComment;

  const QuotationLineItemModel({
    required this.foodstuffName,
    required this.quantityQuoted,
    required this.unit,
    required this.unitPrice,
    required this.itemSubtotal,
    this.staffComment,
  });

  factory QuotationLineItemModel.fromJson(Map<String, dynamic> json) => QuotationLineItemModel(
        foodstuffName: (json['foodstuffName'] ?? json['foodstuff_name'] ?? '').toString(),
        quantityQuoted: (json['quantityQuoted'] ?? json['quantity_quoted'] ?? '1').toString(),
        unit: (json['unit'] ?? '').toString(),
        unitPrice: (num.tryParse('${json['unitPrice'] ?? json['unit_price'] ?? 0}') ?? 0).round(),
        itemSubtotal: (num.tryParse('${json['itemSubtotal'] ?? json['item_subtotal'] ?? 0}') ?? 0).round(),
        staffComment: (json['staffComment'] ?? json['staff_comment'])?.toString(),
      );
}

class CustomQuotationModel {
  final String id;
  final String quotationNumber;
  final String requestId;
  final String status;
  final int itemsSubtotal;
  final int deliveryFee;
  final int totalPayable;
  final String? staffNotes;
  final List<QuotationLineItemModel> items;

  const CustomQuotationModel({
    required this.id,
    required this.quotationNumber,
    required this.requestId,
    required this.status,
    required this.itemsSubtotal,
    required this.deliveryFee,
    required this.totalPayable,
    this.staffNotes,
    required this.items,
  });

  factory CustomQuotationModel.fromDb(Map<String, dynamic> row) {
    final rawItems = (row['items'] as List<dynamic>? ?? [])
        .map((e) => QuotationLineItemModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return CustomQuotationModel(
      id: (row['id'] ?? '').toString(),
      quotationNumber: (row['quotation_number'] ?? '').toString(),
      requestId: (row['request_id'] ?? '').toString(),
      status: (row['status'] ?? 'awaiting_customer_approval').toString(),
      itemsSubtotal: (num.tryParse('${row['items_subtotal'] ?? 0}') ?? 0).round(),
      // Delivery is paid to the rider on arrival: a quote still awaiting
      // approval is charged for foodstuffs only (server migration 006).
      deliveryFee: (row['status'] ?? 'awaiting_customer_approval') == 'awaiting_customer_approval'
          ? 0
          : (num.tryParse('${row['delivery_fee'] ?? 0}') ?? 0).round(),
      totalPayable: (row['status'] ?? 'awaiting_customer_approval') == 'awaiting_customer_approval'
          ? (num.tryParse('${row['items_subtotal'] ?? 0}') ?? 0).round()
          : (num.tryParse('${row['total_payable'] ?? 0}') ?? 0).round(),
      staffNotes: row['staff_notes']?.toString(),
      items: rawItems,
    );
  }
}

class CustomShoppingRequestModel {
  final String id;
  final String requestNumber;
  final String createdAt;
  final String customerName;
  final String phone;
  final String email;
  final String deliveryAddress;
  final String district;
  final String status;
  final String? linkedOrderNumber;
  final String? additionalInstructions;
  final List<Map<String, dynamic>> items;
  final CustomQuotationModel? quotation;

  /// Status-only row from the public tracker (see [OrderModel.isLimited]).
  final bool isLimited;

  const CustomShoppingRequestModel({
    required this.id,
    required this.requestNumber,
    required this.createdAt,
    required this.customerName,
    required this.phone,
    required this.email,
    required this.deliveryAddress,
    required this.district,
    required this.status,
    this.linkedOrderNumber,
    this.additionalInstructions,
    required this.items,
    this.quotation,
    this.isLimited = false,
  });

  /// Keeps the personal details [prev] already has when this row is limited.
  CustomShoppingRequestModel mergedWith(CustomShoppingRequestModel? prev) {
    if (!isLimited || prev == null) return this;
    return CustomShoppingRequestModel(
      id: id,
      requestNumber: requestNumber,
      createdAt: createdAt,
      customerName: prev.customerName,
      phone: prev.phone,
      email: prev.email,
      deliveryAddress: prev.deliveryAddress,
      district: district.isNotEmpty ? district : prev.district,
      status: status,
      linkedOrderNumber: linkedOrderNumber,
      additionalInstructions: prev.additionalInstructions,
      items: items,
      quotation: quotation,
      isLimited: prev.isLimited,
    );
  }

  factory CustomShoppingRequestModel.fromDb(Map<String, dynamic> row) {
    final quotes = (row['custom_quotations'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    quotes.sort((a, b) => '${b['created_at'] ?? ''}'.compareTo('${a['created_at'] ?? ''}'));
    return CustomShoppingRequestModel(
      id: (row['id'] ?? '').toString(),
      requestNumber: (row['request_number'] ?? '').toString(),
      createdAt: (row['created_at'] ?? '').toString(),
      customerName: (row['customer_name'] ?? '').toString(),
      phone: (row['phone'] ?? '').toString(),
      email: (row['email'] ?? '').toString(),
      deliveryAddress: (row['delivery_address'] ?? '').toString(),
      district: (row['district'] ?? '').toString(),
      status: (row['status'] ?? 'submitted').toString(),
      linkedOrderNumber: row['linked_order_number']?.toString(),
      additionalInstructions: row['additional_instructions']?.toString(),
      items: (row['items'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      quotation: quotes.isNotEmpty ? CustomQuotationModel.fromDb(quotes.first) : null,
      isLimited: row['limited'] == true,
    );
  }
}
