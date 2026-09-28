/// Metadata describing server-side pagination response.
class PaginationMeta {
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const PaginationMeta({
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.totalPages = 1,
  });

  factory PaginationMeta.fromJson(dynamic json, {int defaultLimit = 20, int fallbackTotal = 0}) {
    if (json is Map<String, dynamic>) {
      final page = json['page'] is int
          ? json['page'] as int
          : int.tryParse(json['page']?.toString() ?? '1') ?? 1;
      final limit = json['limit'] is int
          ? json['limit'] as int
          : int.tryParse(json['limit']?.toString() ?? defaultLimit.toString()) ?? defaultLimit;
      final total = json['total'] is int
          ? json['total'] as int
          : (json['totalItems'] is int
              ? json['totalItems'] as int
              : int.tryParse(json['total']?.toString() ?? json['totalItems']?.toString() ?? fallbackTotal.toString()) ?? fallbackTotal);
      final totalPages = json['totalPages'] is int
          ? json['totalPages'] as int
          : (json['pages'] is int
              ? json['pages'] as int
              : int.tryParse(json['totalPages']?.toString() ?? json['pages']?.toString() ?? '1') ?? 1);

      final calculatedPages = totalPages > 0 ? totalPages : (limit > 0 ? (total / limit).ceil() : 1);

      return PaginationMeta(
        page: page > 0 ? page : 1,
        limit: limit > 0 ? limit : defaultLimit,
        total: total >= 0 ? total : fallbackTotal,
        totalPages: calculatedPages > 0 ? calculatedPages : 1,
      );
    }
    final calcPages = defaultLimit > 0 && fallbackTotal > 0 ? (fallbackTotal / defaultLimit).ceil() : 1;
    return PaginationMeta(page: 1, limit: defaultLimit, total: fallbackTotal, totalPages: calcPages > 0 ? calcPages : 1);
  }

  Map<String, dynamic> toJson() {
    return {
      'page': page,
      'limit': limit,
      'total': total,
      'totalPages': totalPages,
    };
  }
}

/// Generic container for paginated API responses
class PaginatedResponse<T> {
  final List<T> data;
  final PaginationMeta pagination;

  const PaginatedResponse({
    required this.data,
    required this.pagination,
  });
}
