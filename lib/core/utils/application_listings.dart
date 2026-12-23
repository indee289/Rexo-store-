import '../../services/supabase_service.dart';

/// Resolve the shared campaign/job records without requiring an embedded FK.
/// Keep the original application order in the caller. Missing rows may have
/// been deleted, while a failed request should reach the list's retry state.
Future<Map<String, Map<String, dynamic>>> applicationListings(
  List<Map<String, dynamic>> applications,
) async {
  final ids = applications
      .map((row) => row['campaignId']?.toString() ?? '')
      .where((id) => id.isNotEmpty)
      .toSet()
      .toList();
  final result = <String, Map<String, dynamic>>{};
  const pageSize = 40;
  for (var offset = 0; offset < ids.length; offset += pageSize) {
    final rows = await SupabaseService.client
        .from('campaigns')
        .select()
        .inFilter('id', ids.skip(offset).take(pageSize).toList());
    for (final row in rows) {
      result[row['id'].toString()] = row;
    }
  }
  return result;
}
