import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rexo_marketplace/features/jobs/providers/jobs_provider.dart';
import 'package:rexo_marketplace/features/notifications/providers/notifications_provider.dart';

void main() {
  test('job filters share the fetched list and normalize text', () async {
    var fetches = 0;
    final container = ProviderContainer(overrides: [
      activeJobsProvider.overrideWith((ref) async {
        fetches++;
        return <Map<String, dynamic>>[
          {'id': 'one', 'category': ' Music ', 'title': 'Video editing'},
          {'id': 'two', 'category': 'Fashion', 'title': 'Photo editing'},
          {'id': 'three', 'category': 'Music', 'title': null},
        ];
      }),
    ]);
    addTearDown(container.dispose);
    await container.read(activeJobsProvider.future);
    expect(container.read(jobCategoriesProvider).requireValue,
        ['All', 'Fashion', 'Music']);
    container.read(jobCategoryFilterProvider.notifier).state = 'Music';
    container.read(jobSearchProvider.notifier).state = '  EDITING ';
    expect(container.read(availableJobsProvider).requireValue.single['id'], 'one');
    container.read(jobSearchProvider.notifier).state = '';
    expect(container.read(availableJobsProvider).requireValue, hasLength(2));
    container.read(jobCategoryFilterProvider.notifier).state = 'Removed';
    expect(container.read(availableJobsProvider).requireValue, hasLength(3));
    expect(fetches, 1);
  });

  test('notification badge counts the same rows as the inbox', () async {
    final container = ProviderContainer(overrides: [
      notificationsProvider.overrideWith((ref) async => <Map<String, dynamic>>[
        {'read': true}, {'read': false}, {'read': null},
      ]),
    ]);
    addTearDown(container.dispose);
    await container.read(notificationsProvider.future);
    expect(container.read(unreadNotificationsCountProvider), 2);
  });
}
