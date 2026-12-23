import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rexo_marketplace/core/icons/app_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/cached_image.dart';
import '../../../core/widgets/glass/glass.dart';
import '../../admin/providers/is_admin_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../campaigns/screens/my_campaigns_screen.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_completeness.dart';
import 'edit_profile_screen.dart';

/// A single scrollable profile with a shared header for the two grids.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _saved = false;

  void _edit() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
  }

  Future<void> _refresh() async {
    try {
      await Future.wait<dynamic>([
        ref.refresh(currentUserProfileProvider.future),
        ref.refresh(currentUserFollowersCountProvider.future),
        ref.refresh(currentUserFollowingCountProvider.future),
        ref.refresh(myCampaignsListProvider.future),
        if (_saved) ref.refresh(savedCampaignsListProvider.future),
      ]);
    } catch (_) {
      // The affected section displays a retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(currentUserProfileProvider);
    final profile = account.valueOrNull?.profile;
    final handle = (profile?['username'] ?? '').toString().trim();
    final verified = profile?['isVerified'] == true;
    final name = (profile?['name'] ?? 'Profile').toString().trim();
    final admin = ref.watch(isAdminProvider);
    final posted = ref.watch(myCampaignsListProvider);
    final items = _saved ? ref.watch(savedCampaignsListProvider) : posted;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 16,
        title: Row(children: [
          Flexible(child: Text(handle.isEmpty ? name : handle,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title2.copyWith(
                color: AppColors.textPrimary, fontWeight: FontWeight.w800,
              ))),
          if (verified) ...[
            const SizedBox(width: 5),
            const Icon(Icons.verified, color: Color(0xFF1687DB), size: 19,
                semanticLabel: 'Verified'),
          ],
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu),
            tooltip: 'Profile menu',
            onSelected: (value) {
              if (value == 'logout') {
                _confirmLogout(context, ref);
              } else {
                context.push(value);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: '/linked-accounts', child: Text('Linked accounts')),
              PopupMenuItem(value: 'logout', child: Text('Log out')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (profile == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: account.isLoading
                    ? const Center(child: GlassLoader())
                    : GlassErrorState(
                        title: 'Could not load profile',
                        onRetry: () => ref.invalidate(currentUserProfileProvider),
                      ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        _Avatar(imageUrl: profile['profileImage']?.toString(), name: name),
                        AppSpacing.gapSm,
                        _stat('Posts', posted.whenData((list) => list.length)),
                        _stat('Followers', ref.watch(currentUserFollowersCountProvider)),
                        _stat('Following', ref.watch(currentUserFollowingCountProvider)),
                      ]),
                      AppSpacing.gapMd,
                      Text(name, style: AppTextStyles.headline.copyWith(
                        fontWeight: FontWeight.w700, color: AppColors.textPrimary,
                      )),
                      Text(_role((profile['role'] ?? 'creator').toString()),
                          style: AppTextStyles.subheadline.copyWith(color: AppColors.textSecondary)),
                      if ((profile['bio'] ?? '').toString().trim().isNotEmpty) ...[
                        AppSpacing.gapXs,
                        Text(profile['bio'].toString().trim(),
                            style: AppTextStyles.subheadline.copyWith(
                              height: 1.36, color: AppColors.textPrimary,
                            )),
                      ],
                      AppSpacing.gapMd,
                      Row(children: [
                        Expanded(child: _action('Edit profile', _edit)),
                        AppSpacing.gapSm,
                        Expanded(child: _action('Share profile', () => _shareProfile(context, handle))),
                        AppSpacing.gapSm,
                        Tooltip(
                          message: 'Linked accounts',
                          child: _action('', () => context.push('/linked-accounts')),
                        ),
                      ]),
                      if (ProfileCompleteness.percent(profile) < 100)
                        TextButton(
                          onPressed: _edit,
                          child: Text('Complete profile · ${ProfileCompleteness.percent(profile)}%'),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Wrap(spacing: 12, runSpacing: 10, children: [
                          _shortcut('Wallet', AppIcons.wallet_1, '/wallet'),
                          _shortcut('Campaigns', AppIcons.volume_high, '/my-campaigns'),
                          if (admin) _shortcut('Admin', AppIcons.shield_tick, '/admin'),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(children: [
                  _tab(false, 'My campaigns', Icons.grid_on),
                  _tab(true, 'Saved', Icons.bookmark_border),
                ]),
              )),
              items.when(
                loading: () => const SliverToBoxAdapter(
                  child: Padding(padding: EdgeInsets.all(32), child: Center(child: GlassLoader())),
                ),
                error: (_, __) => SliverToBoxAdapter(
                  child: GlassErrorState(
                    compact: true,
                    title: _saved ? 'Could not load saved campaigns' : 'Could not load campaigns',
                    onRetry: () => ref.invalidate(_saved ? savedCampaignsListProvider : myCampaignsListProvider),
                  ),
                ),
                data: (rows) {
                  if (rows.isEmpty) {
                    return SliverToBoxAdapter(child: CampaignEmptyState(
                      inline: true,
                      icon: _saved ? Icons.bookmark_border : AppIcons.volume_high,
                      title: _saved ? 'No saved campaigns' : 'No campaigns yet',
                      message: _saved
                          ? 'Tap the bookmark on a campaign to save it here.'
                          : 'Campaigns you post will appear here.',
                    ));
                  }
                  return SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, crossAxisSpacing: 2,
                      mainAxisSpacing: 2, childAspectRatio: 0.8,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, index) => _CampaignTile(campaign: rows[index]),
                      childCount: rows.length,
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _role(String role) => role.isEmpty ? 'Creator' : role[0].toUpperCase() + role.substring(1).toLowerCase();

  Widget _stat(String label, AsyncValue<int> number) {
    final n = number.valueOrNull;
    final value = n == null ? '—' : n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M'
        : n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}K' : '$n';
    return Expanded(child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(value,
            style: AppTextStyles.title3.copyWith(fontWeight: FontWeight.w800))),
        AppSpacing.gapXs,
        FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1,
            style: AppTextStyles.footnote.copyWith(color: AppColors.textPrimary))),
      ]),
    ));
  }

  Widget _action(String label, VoidCallback onTap) {
    return Material(
      color: const Color(0xFFF0F1F3),
      borderRadius: AppRadius.allSm,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: SizedBox(
        height: 44,
        width: label.isEmpty ? 44 : double.infinity,
        child: Center(child: label.isEmpty
            ? const Icon(AppIcons.user_add, size: 20, semanticLabel: 'Linked accounts')
            : Padding(padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(label,
                  style: AppTextStyles.subheadline.copyWith(fontWeight: FontWeight.w600))))),
      )),
    );
  }

  Widget _shortcut(String label, IconData icon, String path) {
    return InkWell(
      onTap: () => context.push(path),
      borderRadius: AppRadius.allSm,
      child: SizedBox(width: 78, child: Column(children: [
        Container(
          height: 60, width: 60,
          decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: AppColors.systemGray4)),
          child: Icon(icon, size: 26, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: AppTextStyles.caption1)),
      ])),
    );
  }

  Widget _tab(bool saved, String label, IconData icon) {
    final active = saved == _saved;
    return Expanded(child: Semantics(
      selected: active, button: true,
      child: InkWell(
        onTap: () => setState(() => _saved = saved),
        child: Container(
          alignment: Alignment.center,
          height: 50,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(
            color: active ? AppColors.textPrimary : AppColors.border,
            width: active ? 2 : 1,
          ))),
          child: FittedBox(fit: BoxFit.scaleDown, child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: active ? AppColors.textPrimary : AppColors.textSecondary),
              AppSpacing.gapSm,
              Text(label, style: AppTextStyles.footnote.copyWith(
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              )),
            ],
          )),
        ),
      ),
    ));
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showGlassConfirm(
      context: context,
      title: 'Log out',
      message: 'Are you sure you want to log out of Campster?',
      icon: AppIcons.logout,
      confirmLabel: 'Log out',
      cancelLabel: 'Cancel',
      destructive: true,
    );
    if (ok && mounted) {
      await ref.read(authProvider.notifier).signOut();
    }
  }

  void _shareProfile(BuildContext context, String handle) {
    if (handle.isEmpty) {
      showGlassSnackBar(
        context,
        message: 'Set a username first to share your profile',
        tone: GlassToastTone.warning,
      );
      return;
    }
    // The old link pointed at a domain that does not exist (rexo.app), so it
    // opened nothing. Share a real, working message through the OS share sheet.
    Share.share('Check out @$handle on Campster — influencer marketing, '
        'made simple.');
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.imageUrl, required this.name});

  final String? imageUrl;
  final String name;

  static const double _size = 76;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.primaryGradient,
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
        ),
        child: SizedBox(
          width: _size,
          height: _size,
          child: ClipOval(
            child: (imageUrl != null && imageUrl!.isNotEmpty)
                ? CachedImage(
                    imageUrl: imageUrl,
                    width: _size,
                    height: _size,
                    fit: BoxFit.cover,
                    errorBuilder: (_) => _InitialFallback(name: name),
                    placeholderBuilder: (_) => _InitialFallback(name: name),
                  )
                : _InitialFallback(name: name),
          ),
        ),
      ),
    );
  }
}

class _InitialFallback extends StatelessWidget {
  const _InitialFallback({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
      child: Center(
        child: Text(
          letter,
          style: AppTextStyles.largeTitle.copyWith(
            color: AppColors.textOnPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 38,
          ),
        ),
      ),
    );
  }
}

class _CampaignTile extends StatelessWidget {
  const _CampaignTile({required this.campaign});

  final Map<String, dynamic> campaign;

  @override
  Widget build(BuildContext context) {
    final id = (campaign['id'] ?? '').toString();
    final cover = (campaign['cover_image'] ??
            campaign['coverImage'] ??
            campaign['cover_image_url'] ??
            '')
        .toString();
    final title = (campaign['title'] ?? 'Campaign').toString();

    return InkWell(
      onTap: id.isEmpty ? null : () => context.push('/campaigns/$id'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (cover.isNotEmpty)
            CachedImage(
              imageUrl: cover,
              fit: BoxFit.cover,
              errorBuilder: (_) => const ColoredBox(
                color: AppColors.surfaceAlt,
              ),
              placeholderBuilder: (_) => const ColoredBox(
                color: AppColors.surfaceAlt,
              ),
            )
          else
            const ColoredBox(color: AppColors.surfaceAlt),
          // Title always legible, regardless of the artwork behind it.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 22, 10, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withOpacity(0.78),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelSmall.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
