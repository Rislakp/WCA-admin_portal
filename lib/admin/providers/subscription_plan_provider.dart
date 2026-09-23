import 'package:flutter/material.dart';
import 'package:homeopathy/admin/models/subscription_model.dart';
import 'package:homeopathy/services/subscription_service.dart';


class SubscriptionPlanProvider extends ChangeNotifier {
  final SubscriptionService _subscriptionService = SubscriptionService();

  List<SubscriptionPlanModel> _allPlans = [];
  List<SubscriptionPlanModel> _filteredPlans = [];

  bool _isLoading = false;
  String _searchQuery = '';
  String _billingFilter = 'All'; // 'All', 'Monthly', 'Quarterly', 'Half Yearly', 'Yearly', 'Lifetime'
  String _statusFilter = 'All';   // 'All', 'Active', 'Inactive', 'Popular'

  // Getters
  List<SubscriptionPlanModel> get plans => _filteredPlans;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String get billingFilter => _billingFilter;
  String get statusFilter => _statusFilter;

  // Load plans from GET /api/subscriptions
  Future<void> loadPlans({String? status, String? frequency}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final activeStatus = status ?? (_statusFilter == 'All' ? null : _statusFilter);
      final activeFreq = frequency ?? (_billingFilter == 'All' ? null : _billingFilter);
      _allPlans = await _subscriptionService.fetchPlans(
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

  // Create plan via API POST request & update state
  Future<SubscriptionPlanModel> createPlan({
    required String title,
    required String frequency,
    required String billingSuffix,
    required num price,
    required String description,
    required bool isMostPopular,
    required String status,
    required List<String> features,
  }) async {
    try {
      final newPlan = await _subscriptionService.createSubscriptionPlan(
        title: title,
        frequency: frequency,
        billingSuffix: billingSuffix,
        price: price,
        description: description,
        isMostPopular: isMostPopular,
        status: status,
        features: features,
      );

      addPlan(newPlan);
      return newPlan;
    } catch (e) {
      debugPrint('Error creating plan: $e');
      rethrow;
    }
  }

  // Add plan (safely avoiding duplicate insertions)
  void addPlan(SubscriptionPlanModel plan) {
    _allPlans.removeWhere((p) => p.id == plan.id);
    _allPlans.insert(0, plan);
    _applyFilters();
  }

  // Update plan via PUT /api/subscriptions/:id and update state
  Future<SubscriptionPlanModel> updatePlanApi(
      String id, Map<String, dynamic> updateData) async {
    try {
      final updated = await _subscriptionService.updateSubscriptionPlan(
        id: id,
        updateData: updateData,
      );

      final index = _allPlans.indexWhere((p) => p.id == updated.id || p.id == id);
      if (index != -1) {
        _allPlans[index] = updated;
      } else {
        _allPlans.insert(0, updated);
      }
      _applyFilters();
      return updated;
    } catch (e) {
      debugPrint('Error updating plan: $e');
      rethrow;
    }
  }

  // Delete plan via DELETE /api/subscriptions/:id and update state
  Future<bool> deletePlanApi(String id) async {
    try {
      final success = await _subscriptionService.deleteSubscriptionPlan(id: id);
      if (success) {
        deletePlan(id);
      }
      return success;
    } catch (e) {
      debugPrint('Error deleting plan: $e');
      rethrow;
    }
  }

  // Update plan
  void updatePlan(SubscriptionPlanModel updatedPlan) {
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
