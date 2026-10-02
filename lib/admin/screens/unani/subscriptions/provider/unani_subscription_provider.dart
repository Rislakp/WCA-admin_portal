import 'package:flutter/material.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/models/unani_subscription_model.dart';
import 'package:homeopathy/admin/screens/unani/subscriptions/services/unani_subscription_service.dart';

class UnaniSubscriptionProvider extends ChangeNotifier {
  final UnaniSubscriptionService _UnaniSubscriptionService =
      UnaniSubscriptionService();

  List<UnaniSubscriptionModel> _allPlans = [];
  List<UnaniSubscriptionModel> _filteredPlans = [];

  bool _isLoading = false;
  String _searchQuery = '';
  String _billingFilter = 'All';
  String _statusFilter = 'All';
  // Getters
  List<UnaniSubscriptionModel> get plans => _filteredPlans;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String get billingFilter => _billingFilter;
  String get statusFilter => _statusFilter;

  // Load plans from GET /api/admin/unani/subscriptions
  Future<void> loadPlans({String? status, String? frequency}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final activeStatus =
          status ?? (_statusFilter == 'All' ? null : _statusFilter);
      final activeFreq =
          frequency ?? (_billingFilter == 'All' ? null : _billingFilter);
      _allPlans = await _UnaniSubscriptionService.fetchPlans(
        status: activeStatus,
        frequency: activeFreq,
      );
      _applyFilters();
    } catch (e) {
      debugPrint('Error loading subscription plans: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Refresh plans from GET API
  Future<void> refreshPlans() async {
    await loadPlans();
  }

  // Create plan via API POST request & auto-refresh via GET API
  Future<UnaniSubscriptionModel> createPlan({
    required String title,
    required String frequency,
    required String billingSuffix,
    required num price,
    required String description,
    required bool isMostPopular,
    required String status,
    required List<String> features,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final newPlan = await _UnaniSubscriptionService.createSubscriptionPlan(
        title: title,
        frequency: frequency,
        billingSuffix: billingSuffix,
        price: price,
        description: description,
        isMostPopular: isMostPopular,
        status: status,
        features: features,
      );

      // Re-fetch live list from GET API for sync
      _allPlans = await _UnaniSubscriptionService.fetchPlans();
      _applyFilters();
      return newPlan;
    } catch (e) {
      debugPrint('Error creating plan: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Add plan (safely avoiding duplicate insertions)
  void addPlan(UnaniSubscriptionModel plan) {
    _allPlans.removeWhere((p) => p.id == plan.id);
    _allPlans.insert(0, plan);
    _applyFilters();
  }

  // Update plan via PUT /api/admin/unani/subscriptions/:id and auto-refresh
  Future<UnaniSubscriptionModel> updatePlanApi(
    String id,
    Map<String, dynamic> updateData,
  ) async {
    _isLoading = true;
    notifyListeners();

    try {
      final updated = await _UnaniSubscriptionService.updateSubscriptionPlan(
        id: id,
        updateData: updateData,
      );

      final index = _allPlans.indexWhere(
        (p) => p.id == updated.id || p.id == id,
      );
      if (index != -1) {
        _allPlans[index] = updated;
      }
      _applyFilters();
      await loadPlans();
      return updated;
    } catch (e) {
      debugPrint('Error updating plan: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Delete plan via DELETE /api/admin/unani/subscriptions/:id and auto-refresh
  Future<bool> deletePlanApi(String id) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _UnaniSubscriptionService.deleteSubscriptionPlan(
        id: id,
      );
      if (success) {
        await loadPlans();
      }
      return success;
    } catch (e) {
      debugPrint('Error deleting plan: $e');
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Update plan
  void updatePlan(UnaniSubscriptionModel updatedPlan) {
    final index = _allPlans.indexWhere((p) => p.id == updatedPlan.id);
    if (index != -1) {
      _allPlans[index] = updatedPlan;
      _applyFilters();
    }
  }

  // Delete plan
  void deletePlan(String id) {
    _allPlans.removeWhere((p) => p.id == id);
    _applyFilters();
  }

  // Search plans
  void searchPlans(String query) {
    _searchQuery = query;
    _applyFilters();
  }

  // Filter plans
  void filterPlans(String billingCycle, String status) {
    _billingFilter = billingCycle;
    _statusFilter = status;
    _applyFilters();
  }

  // Toggle popular
  void togglePopular(String id) {
    final index = _allPlans.indexWhere((p) => p.id == id);
    if (index != -1) {
      final plan = _allPlans[index];
      _allPlans[index] = plan.copyWith(
        isPopular: !plan.isPopular,
        updatedAt: DateTime.now(),
      );
      _applyFilters();
    }
  }

  // Toggle active
  void toggleActive(String id) {
    final index = _allPlans.indexWhere((p) => p.id == id);
    if (index != -1) {
      final plan = _allPlans[index];
      _allPlans[index] = plan.copyWith(
        isActive: !plan.isActive,
        updatedAt: DateTime.now(),
      );
      _applyFilters();
    }
  }

  // Clear filters
  void clearFilters() {
    _searchQuery = '';
    _billingFilter = 'All';
    _statusFilter = 'All';
    _applyFilters();
  }

  // Internal filter logic
  void _applyFilters() {
    _filteredPlans = List.from(_allPlans);
    notifyListeners();
  }
}
