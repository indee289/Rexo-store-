import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../services/supabase_service.dart';
import '../../auth/providers/auth_provider.dart' show currentUserProvider;

/// Provider for selected category filter
final selectedCategoryProvider = StateProvider<String>((ref) => 'All');

/// Provider for featured campaigns (active, ordered by newest)
final featuredCampaignsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(currentUserProvider);
  final response = await SupabaseService.client
      .from('campaigns')
      .select()
      .eq('status', 'active')
      .order('createdAt', ascending: false)
      .limit(200);

  return response.where((row) =>
      (row['payout_model'] ?? row['payoutModel']) != 'job' &&
      (row['id'] ?? '').toString().isNotEmpty).toList();
});

/// Provider for trending creators (ordered by followers desc)
final trendingCreatorsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final response = await SupabaseService.client
        .from('creator_profiles')
        .select('*, users!inner(name, profileImage, username, isVerified)') // live columns
        .order('followers', ascending: false)
        .limit(10);

    final results = List<Map<String, dynamic>>.from(response);

    // Fallback: if no creator_profiles exist, fetch users with role='creator'
    // and normalize shape to match the primary query's nested structure
    if (results.isEmpty) {
      final fallback = await SupabaseService.client
          .from('users')
          .select()
          .eq('role', 'creator')
          .order('createdAt', ascending: false)
          .limit(10);
      final fallbackRows = List<Map<String, dynamic>>.from(fallback);
      return fallbackRows.map((row) => <String, dynamic>{
        'users': {
          'name': row['name'],
          'profileImage': row['profileImage'],  // live: profileImage
          'username': row['username'],           // live: username
          'isVerified': row['isVerified'],
        },
        'followers': 0,
        'user_id': row['id'],
      }).toList();
    }

    return results;
  } catch (_) {
    return [];
  }
});

/// Provider for campaigns filtered by category
final filteredCampaignsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, category) async {
  var query = SupabaseService.client
      .from('campaigns')
      .select()
      .eq('status', 'active');

  if (category != 'All') {
    query = query.eq('category', category);
  }

  final response = await query.order('createdAt', ascending: false).limit(40);

  return List<Map<String, dynamic>>.from(response)
      .where((row) => row['payout_model'] != 'job')
      .take(20)
      .toList();
});

/// Provider for recent campaigns (all active, paginated)
final recentCampaignsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final category = ref.watch(selectedCategoryProvider);

  var query = SupabaseService.client
      .from('campaigns')
      .select()
      .eq('status', 'active');

  if (category != 'All') {
    query = query.eq('category', category);
  }

  final response = await query.order('createdAt', ascending: false).limit(40);

  return List<Map<String, dynamic>>.from(response)
      .where((row) => row['payout_model'] != 'job')
      .take(20)
      .toList();
});

/// Provider for current user profile data (for greeting)
final homeUserProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = SupabaseService.currentUser;
  if (user == null) return null;

  return await SupabaseService.getUserProfile(user.id);
});


/// Notifier that persists bookmarked campaign ids to SharedPreferences.
class SavedCampaignsNotifier extends AsyncNotifier<Set<String>> {
  String get storageKey => 'saved_campaigns';

  @override
  Future<Set<String>> build() async {
    final id = ref.watch(currentUserProvider)?.id;
    if (id == null) return <String>{};
    final prefs = await SharedPreferences.getInstance();
    final key = '$storageKey:$id';
    // Claim the pre-upgrade device list once, without copying it to later users.
    final legacy = prefs.getStringList('saved_campaigns');
    if (storageKey == 'saved_campaigns' && legacy != null && !prefs.containsKey(key) &&
        ref.read(currentUserProvider)?.id == id) {
      if (await prefs.setStringList(key, legacy)) {
        await prefs.remove('saved_campaigns');
      }
    }
    return (prefs.getStringList(key) ?? const <String>[]).toSet();
  }

  Future<bool> toggle(String campaignId) async {
    final id = ref.read(currentUserProvider)?.id;
    if (id == null || state.isLoading || state.hasError) return false;
    final previous = state.requireValue;
    final next = {...previous};
    if (!next.add(campaignId)) next.remove(campaignId);
    state = AsyncData(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (await prefs.setStringList('$storageKey:$id', next.toList())) {
        return true;
      }
    } catch (_) {
      // Restore only if this write still describes the visible state.
    }
    if (identical(state.valueOrNull, next)) state = AsyncData(previous);
    return false;
  }

  bool isSaved(String campaignId) {
    return state.valueOrNull?.contains(campaignId) ?? false;
  }
}

final savedCampaignsProvider =
    AsyncNotifierProvider<SavedCampaignsNotifier, Set<String>>(
        SavedCampaignsNotifier.new);
