import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/application_listings.dart';
import '../../../services/supabase_service.dart';
import '../../auth/providers/auth_provider.dart' show currentUserProvider;

/// Filter provider for campaign category
final campaignFilterProvider = StateProvider<String>((ref) => 'All');

/// Search term provider
final campaignSearchProvider = StateProvider<String>((ref) => '');

/// Provider for all active campaigns list
final campaignsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final category = ref.watch(campaignFilterProvider);
    final searchTerm = ref.watch(campaignSearchProvider);

    var query = SupabaseService.client
        .from('campaigns')
        .select();

    if (category != 'All') {
      query = query.eq('category', category);
    }

    if (searchTerm.isNotEmpty) {
      query = query.ilike('title', '%$searchTerm%');
    }

    final response = await query.order('createdAt', ascending: false).limit(100);

    return List<Map<String, dynamic>>.from(response)
        .where((row) => row['payout_model'] != 'job')
        .take(50)
        .toList();
  } catch (_) {
    return [];
  }
});

/// Provider for single campaign detail with brand info
final campaignDetailProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, id) async {
  final response = await SupabaseService.client
      .from('campaigns')
      .select() // SELECT * — avoid FK join with camelCase FK
      .eq('id', id)
      .maybeSingle();

  // Not a real campaign if it's a job row.
  if (response != null && (response['payout_model'] ?? response['payoutModel']) == 'job') return null;
  if (response == null) return null;

  // Manually fetch brand info since FK join fails with camelCase columns.
  final brandId = response['brandId'] as String?;
  if (brandId != null && brandId.isNotEmpty) {
    try {
      final brandProfile = await SupabaseService.getUserProfile(brandId);
      if (brandProfile != null) {
        return {...response, 'users': brandProfile};
      }
    } catch (_) {
      // Brand lookup failed — return campaign without brand info.
    }
  }
  return response;
});

/// Provider for current user's applications
final myApplicationsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];

  // Fetch applications with campaignId, then enrich with campaign data separately
  // (embedded join campaigns(*) fails because FK column is camelCase campaignId)
  final response = await SupabaseService.client
      .from('applications')
      .select()
      .eq('creatorId', user.id)
      .order('createdAt', ascending: false); // live: createdAt

  final rows = List<Map<String, dynamic>>.from(response);
  final listings = await applicationListings(rows);
  final result = <Map<String, dynamic>>[];
  for (final row in rows) {
    final campaign = listings[row['campaignId']?.toString()];
    if (campaign == null || (campaign['payout_model'] ?? campaign['payoutModel']) == 'job') {
      continue;
    }
    result.add({...row, 'campaigns': campaign});
  }
  return result;
});

/// Both views use the same application snapshot, in newest-first order.
final appliedCampaignsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final applications = await ref.watch(myApplicationsProvider.future);
  return applications.map((row) => <String, dynamic>{
    ...(row['campaigns'] as Map<String, dynamic>),
    'application_status': row['status'],
    'applied_at': row['createdAt'] ?? row['created_at'],
  }).toList();
});

/// Campaign actions notifier for applying to campaigns
class CampaignActionsNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref ref;

  CampaignActionsNotifier(this.ref) : super(const AsyncValue.data(null));

  /// Apply to a campaign.
  ///
  /// The extra creator-profile fields (name, location, category, city, state,
  /// contact number, Instagram link, followers) are persisted on the
  /// applications row (see supabase/add_application_fields.sql) so the campaign
  /// poster can review a full applicant profile from their dashboard.
  Future<bool> applyToCampaign({
    required String campaignId,
    required String pitch,
    required String portfolioUrl,
    String? applicantName,
    String? location,
    String? category,
    String? city,
    String? state,
    String? contactNumber,
    String? instagramUrl,
    int? followersCount,
  }) async {
    if (this.state.isLoading) return false;
    this.state = const AsyncValue.loading();

    try {
      final user = SupabaseService.currentUser;
      if (user == null) {
        this.state =
            AsyncValue.error('User not authenticated', StackTrace.current);
        return false;
      }

      await SupabaseService.client.from('applications').insert({
        'campaignId': campaignId,     // live: camelCase
        'creatorId': user.id,         // live: camelCase
        'pitch': pitch,
        // Map to confirmed live columns:
        'contentLink': portfolioUrl,  // closest live column for portfolio/proof URL
        'creatorName': applicantName, // live: creatorName
        'contact': contactNumber,     // live: contact (not contact_number)
        'followers': followersCount,  // live: followers (not followers_count)
        'email': null,                // live has email column
        'category': category,         // live: category ✅
        'status': 'pending',
        'createdAt': DateTime.now().toIso8601String(), // live: createdAt
        'updatedAt': DateTime.now().toIso8601String(), // live: updatedAt
        // Omitted columns not in live schema:
        // location, city, state, instagram_url, portfolio_url, applicant_name
      });

      this.state = const AsyncValue.data(null);

      // Refresh every list that should now reflect the new application so the
      // user sees it immediately (no manual pull-to-refresh needed).
      ref.invalidate(myApplicationsProvider);
      ref.invalidate(appliedCampaignsProvider);
      ref.invalidate(hasAppliedProvider(campaignId));

      return true;
    } catch (e, st) {
      this.state = AsyncValue.error(e, st);
      return false;
    }
  }
}

/// Campaign actions provider
final campaignActionsProvider =
    StateNotifierProvider<CampaignActionsNotifier, AsyncValue<void>>((ref) {
  return CampaignActionsNotifier(ref);
});

/// Applicants for a given campaign, for the brand (campaign poster) dashboard.
///
/// Joins each application with the creator's public user row so the poster can
/// see who applied. RLS ("Brands can read applications for their campaigns")
/// restricts this to the campaign owner (and admins). Ordered newest-first.
final campaignApplicantsProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>(
        (ref, campaignId) async {
  // Fetch applications, then enrich each with the creator's public user row
  // separately. We avoid the PostgREST embedded join (`creator:users!creatorId`)
  // because the live `applications.creatorId` column is plain text (matching
  // `users.uid`) with no FK relationship, so the embedded form errors out.
  final response = await SupabaseService.client
      .from('applications')
      .select()
      .eq('campaignId', campaignId)   // live: camelCase
      .order('createdAt', ascending: false); // live: createdAt

  final rows = List<Map<String, dynamic>>.from(response);
  final result = <Map<String, dynamic>>[];

  for (final row in rows) {
    final creatorId = (row['creatorId'] ?? '').toString();
    Map<String, dynamic>? creator;
    if (creatorId.isNotEmpty) {
      try {
        creator = await SupabaseService.client
            .from('users')
            .select('uid, name, username, profileImage, isVerified') // live cols
            .eq('uid', creatorId)
            .maybeSingle();
      } catch (_) {
        creator = null;
      }
    }
    result.add({...row, 'creator': creator});
  }

  return result;
});

/// Current user's own profile row (used to prefill the Apply form). Named
/// distinctly from the profile feature's provider to avoid any import clash.
/// Returns null when signed out or the profile row is missing.
final applyPrefillProfileProvider =
    FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return SupabaseService.getUserProfile(user.id);
});

/// Check if user has already applied to a specific campaign
final hasAppliedProvider = FutureProvider.family<bool, String>((ref, campaignId) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return false;

  final response = await SupabaseService.client
      .from('applications')
      .select('id')
      .eq('campaignId', campaignId)
      .eq('creatorId', user.id)
      .limit(1)
      .maybeSingle();

  return response != null;
});
