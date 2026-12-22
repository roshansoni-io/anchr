/*
 *
 *  * Copyright (c) 2024 Mindful (https://github.com/akaMrNagar/Mindful)
 *  * Author : Pawan Nagar (https://github.com/akaMrNagar)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/config/navigation/app_routes.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/ui/common/floating_pill_nav.dart';
import 'package:mindful/ui/common/navbar_item.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/controllers/tab_controller_provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

export 'package:mindful/ui/common/navbar_item.dart';

/// Global Scaffold navigation bar and tab bar used throughout the app for consistent ui/ux
class ScaffoldShell extends StatefulWidget {
  const ScaffoldShell({
    super.key,
    this.initialTab,
    this.canGoBack = true,
    this.appBarExpandedHeight = 200,
    this.bodyPadding = const EdgeInsets.symmetric(horizontal: 12),
    required this.items,
  });

  final int? initialTab;
  final bool canGoBack;
  final double appBarExpandedHeight;
  final EdgeInsets bodyPadding;
  final List<NavbarItem> items;

  @override
  State<ScaffoldShell> createState() => _ScaffoldShellState();
}

class _ScaffoldShellState extends State<ScaffoldShell>
    with SingleTickerProviderStateMixin {
  final _isBottomNavVisible = ValueNotifier<bool>(true);
  late final ValueNotifier<int> _liveTabIndex;
  late final TabController _tabController;
  late final List<ValueNotifier<double>> _tabAppBarOffsets;
  late final List<double> _tabWholeOffsets;

  late final bool _haveMultiTabs = widget.items.length > 1;
  int _selectedTabIndex = 0;
  final List<int> _tabHistory = [];
  bool _isNavigatingBack = false;
  DateTime? _lastBackPressedAt;

  @override
  void initState() {
    super.initState();

    /// Resolve initial tab index
    _selectedTabIndex = (widget.initialTab ?? 0) % widget.items.length;
    _liveTabIndex = ValueNotifier<int>(_selectedTabIndex);
    _tabAppBarOffsets = List.generate(
      widget.items.length,
      (_) => ValueNotifier<double>(0),
    );
    _tabWholeOffsets = List<double>.filled(widget.items.length, 0);

    /// Handle tab controller
    _tabController = TabController(
      length: widget.items.length,
      initialIndex: _selectedTabIndex,
      vsync: this,
    );

    _tabController.addListener(_onTabChanged);
    _tabController.animation?.addListener(_onTabAnimationChanged);
  }

  void _onTabChanged() {
    if (!mounted || _selectedTabIndex == _tabController.index) return;
    if (!_isNavigatingBack &&
        (_tabHistory.isEmpty || _tabHistory.last != _selectedTabIndex)) {
      _tabHistory.add(_selectedTabIndex);
      if (_tabHistory.length > 20) _tabHistory.removeAt(0);
    }
    _isNavigatingBack = false;
    _selectedTabIndex = _tabController.index;
    _liveTabIndex.value = _tabController.index;
    _isBottomNavVisible.value = true;
  }

  void _onTabAnimationChanged() {
    if (!mounted) return;
    final nextIndex = _tabController.indexIsChanging
        ? _tabController.index
        : (_tabController.animation?.value ?? _tabController.index.toDouble())
            .round()
            .clamp(0, widget.items.length - 1);
    if (_liveTabIndex.value == nextIndex) return;
    _liveTabIndex.value = nextIndex;
  }

  @override
  void dispose() {
    _tabController.animation?.removeListener(_onTabAnimationChanged);
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _liveTabIndex.dispose();
    _isBottomNavVisible.dispose();
    for (final offset in _tabAppBarOffsets) {
      offset.dispose();
    }
    super.dispose();
  }

  void _handleRootBackPress() {
    final rootTabIndex = (widget.initialTab ?? 0) % widget.items.length;

    while (_tabHistory.isNotEmpty) {
      final prevIndex = _tabHistory.removeLast();
      if (prevIndex != _selectedTabIndex) {
        _isNavigatingBack = true;
        _tabController.animateTo(
          prevIndex,
          duration: AppConstants.defaultAnimDuration,
          curve: AppConstants.defaultCurve,
        );
        return;
      }
    }

    if (_selectedTabIndex != rootTabIndex) {
      _isNavigatingBack = true;
      _tabController.animateTo(
        rootTabIndex,
        duration: AppConstants.defaultAnimDuration,
        curve: AppConstants.defaultCurve,
      );
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressedAt != null &&
        now.difference(_lastBackPressedAt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPressedAt = now;
    context.showSnackAlert(context.locale.press_back_again_to_exit);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: widget.canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || widget.canGoBack) return;
        _handleRootBackPress();
      },
      child: Scaffold(
        floatingActionButton: ValueListenableBuilder<int>(
          valueListenable: _liveTabIndex,
          builder: (context, index, _) =>
              widget.items[index].fab ?? const SizedBox.shrink(),
        ),
        floatingActionButtonAnimator: FloatingActionButtonAnimator.scaling,
        extendBody: true,
        extendBodyBehindAppBar: true,
        bottomNavigationBar: _haveMultiTabs ? _bottomNavBar() : null,
        body: TabBarView(
          controller: _tabController,
          physics: const BouncingScrollPhysics(),
          children: List.generate(
            widget.items.length,
            (i) {
              final tabView = NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollUpdateNotification) {
                    /// Add app bar offset if current scroll offset is from body
                    final currentOffset = notification.metrics.pixels +
                        (notification.depth == 1
                            ? _tabAppBarOffsets[i].value
                            : 0);

                    /// Show/Hide bottom bar for the active tab only
                    if (i == _liveTabIndex.value) {
                      if (currentOffset >= widget.appBarExpandedHeight &&
                          (currentOffset >= _tabWholeOffsets[i] + 1)) {
                        _isBottomNavVisible.value = false;
                      } else if (currentOffset <= _tabWholeOffsets[i] - 1) {
                        _isBottomNavVisible.value = true;
                      }
                    }

                    /// Cache offset for whole screen
                    if (currentOffset != 0) {
                      _tabWholeOffsets[i] = currentOffset;
                    }

                    /// Cache offset for just the app bar only
                    if (notification.depth == 0 && currentOffset != 0) {
                      _tabAppBarOffsets[i].value = currentOffset;
                    }
                  }
                  return false;
                },
                child: NestedScrollView(
                  physics: const BouncingScrollPhysics(),
                  headerSliverBuilder: (_, innerBoxIsScrolled) =>
                      [_sliverAppBar(i, innerBoxIsScrolled)],
                  body: TabControllerProvider(
                    controller: _tabController,
                    child: Padding(
                      padding: widget.bodyPadding,
                      child: widget.items[i].sliverBody,
                    ),
                  ),
                ),
              );

              return _haveMultiTabs
                  ? _KeepAliveTab(child: RepaintBoundary(child: tabView))
                  : tabView;
            },
          ),
        ),
      ),
    );
  }

  Widget _sliverAppBar(
    int tabIndex,
    bool innerBoxIsScrolled,
  ) {
    final navItem = widget.items[tabIndex];
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return AnimatedBuilder(
      animation: _tabAppBarOffsets[tabIndex],
      builder: (context, constraints) {
        // Calculate the scroll percentage
        final percentage = (_tabAppBarOffsets[tabIndex].value /
                (widget.appBarExpandedHeight - kToolbarHeight))
            .clamp(0.0, 1.0);

        // Interpolate the color for the AppBar
        final appBarColor = Color.lerp(
          Theme.of(context).colorScheme.surface,
          Theme.of(context).colorScheme.secondaryContainer,
          percentage,
        );

        // Interpolate left padding for the AppBar's title
        final leftPadding = widget.canGoBack ? 44 * percentage : 0.0;

        return SliverAppBar(
          expandedHeight: widget.appBarExpandedHeight,
          collapsedHeight: kToolbarHeight,
          pinned: !_haveMultiTabs,
          stretch: true,
          primary: true,
          backgroundColor: _haveMultiTabs
              ? Theme.of(context).colorScheme.surface
              : appBarColor,
          surfaceTintColor:
              _haveMultiTabs ? Theme.of(context).colorScheme.surfaceTint : null,
          automaticallyImplyLeading: false,
          actions: [
            ...navItem.actions ?? [],
            widget.bodyPadding.right.hBox,
          ],
          leading: widget.canGoBack
              ? IconButton(
                  icon: Icon(
                    FluentIcons.chevron_left_24_filled,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                  ),
                  onPressed: () => context.popOrPushReplace(AppRoutes.homePath),
                )
              : null,
          flexibleSpace: FlexibleSpaceBar(
            expandedTitleScale: 1.75,
            background: innerBoxIsScrolled ? null : navItem.appBarBg,
            collapseMode: CollapseMode.parallax,
            titlePadding: EdgeInsets.only(
              bottom: 13,
              left: isRtl ? 0 : widget.bodyPadding.left + leftPadding,
              right: isRtl ? widget.bodyPadding.right + leftPadding : 0,
            ),
            title: navItem.titleBuilder?.call(1 - percentage) ??
                AppBarTitle(titleText: navItem.titleText!),
          ),
        );
      },
    );
  }

  Widget _bottomNavBar() {
    return ValueListenableBuilder<bool>(
      valueListenable: _isBottomNavVisible,
      builder: (context, isVisible, child) => IgnorePointer(
        ignoring: !isVisible,
        child: AnimatedSlide(
          offset: isVisible ? Offset.zero : const Offset(0, 1.25),
          duration: AppConstants.defaultAnimDuration,
          curve: AppConstants.defaultCurve,
          child: AnimatedOpacity(
            opacity: isVisible ? 1 : 0,
            duration: AppConstants.defaultAnimDuration,
            curve: AppConstants.defaultCurve,
            child: child,
          ),
        ),
      ),
      child: RepaintBoundary(
        child: FloatingPillNav(
          items: widget.items,
          selectedIndex: _selectedTabIndex,
          tabController: _tabController,
          onDestinationSelected: (index) => _tabController.animateTo(
            index,
            duration: AppConstants.defaultAnimDuration,
            curve: AppConstants.defaultCurve,
          ),
        ),
      ),
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class AppBarTitle extends StatelessWidget {
  const AppBarTitle({
    super.key,
    required this.titleText,
  });

  final String titleText;

  @override
  Widget build(BuildContext context) {
    return Skeleton.leaf(
      child: StyledText(
        titleText.isEmpty ? "Title" : titleText,
        fontSize: 24,
        maxLines: 2,
        fontWeight: FontWeight.w600,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
