class UnaniSubscriptionModel {
  final String id;
  final String planName;
  final double price;
  final String
  billingCycle; // 'Monthly', 'Quarterly', 'Half Yearly', 'Yearly', 'Lifetime'
  final String description;
  final List<String> features;
  final bool isPopular;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? billingSuffix;
  final String? frequency;

  const UnaniSubscriptionModel({
    required this.id,
    required this.planName,
    required this.price,
    required this.billingCycle,
    required this.description,
    required this.features,
    required this.isPopular,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.billingSuffix,
    this.frequency,
  });

  factory UnaniSubscriptionModel.fromJson(Map<String, dynamic> json) {
    return UnaniSubscriptionModel(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      planName: json['title']?.toString() ?? json['planName']?.toString() ?? '',
      price: (json['price'] is num)
          ? (json['price'] as num).toDouble()
          : (double.tryParse(json['price']?.toString() ?? '0') ?? 0.0),
      billingCycle:
          json['billingSuffix']?.toString() ??
          json['frequency']?.toString() ??
          json['billingCycle']?.toString() ??
          'Monthly',
      description: json['description']?.toString() ?? '',
      features: json['features'] != null
          ? List<String>.from(json['features'].map((x) => x.toString()))
          : [],
      isPopular: json['isMostPopular'] == true || json['isPopular'] == true,
      isActive: json['status'] == 'Active' || json['isActive'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      billingSuffix: json['billingSuffix']?.toString(),
      frequency: json['frequency']?.toString(),
    );
  }

  Map<String, dynamic> toApiJson({String? billingSuffixOverride}) {
    return {
      'title': planName,
      'frequency': frequency ?? billingCycle,
      'billingSuffix': billingSuffixOverride ?? billingSuffix ?? '/month',
      'price': price,
      'description': description,
      'isMostPopular': isPopular,
      'status': isActive ? 'Active' : 'Inactive',
      'features': features,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      '_id': id,
      'title': planName,
      'planName': planName,
      'price': price,
      'frequency': frequency ?? billingCycle,
      'billingSuffix': billingSuffix ?? billingCycle,
      'billingCycle': billingCycle,
      'description': description,
      'features': features,
      'isMostPopular': isPopular,
      'isPopular': isPopular,
      'status': isActive ? 'Active' : 'Inactive',
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  UnaniSubscriptionModel copyWith({
    String? id,
    String? planName,
    double? price,
    String? billingCycle,
    String? description,
    List<String>? features,
    bool? isPopular,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? billingSuffix,
    String? frequency,
  }) {
    return UnaniSubscriptionModel(
      id: id ?? this.id,
      planName: planName ?? this.planName,
      price: price ?? this.price,
      billingCycle: billingCycle ?? this.billingCycle,
      description: description ?? this.description,
      features: features ?? this.features,
      isPopular: isPopular ?? this.isPopular,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      billingSuffix: billingSuffix ?? this.billingSuffix,
      frequency: frequency ?? this.frequency,
    );
  }
}
