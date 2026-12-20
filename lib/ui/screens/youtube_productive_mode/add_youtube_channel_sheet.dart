/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'dart:async';

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/core/extensions/ext_num.dart';
import 'package:mindful/core/services/youtube_search_service.dart';
import 'package:mindful/core/utils/widget_utils.dart';
import 'package:mindful/models/youtube_channel.dart';
import 'package:mindful/providers/restrictions/wellbeing_provider.dart';
import 'package:mindful/ui/common/default_list_tile.dart';
import 'package:mindful/ui/common/filter_pill.dart';
import 'package:mindful/ui/common/styled_text.dart';

/// Opens the searchable picker sheet used to add allowlisted YouTube channels.
Future<void> showAddYoutubeChannelSheet(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colorScheme.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(
        color: colorScheme.outlineVariant.withValues(alpha: 0.35),
      ),
    ),
    builder: (_) => const _AddYoutubeChannelSheet(),
  );
}

enum _AddChannelTab { search, manual }

enum _SearchSortMode { relevance, subscribers }

class _AddYoutubeChannelSheet extends ConsumerStatefulWidget {
  const _AddYoutubeChannelSheet();

  @override
  ConsumerState<_AddYoutubeChannelSheet> createState() =>
      _AddYoutubeChannelSheetState();
}

class _AddYoutubeChannelSheetState
    extends ConsumerState<_AddYoutubeChannelSheet> {
  static const _debounceDelay = Duration(milliseconds: 450);

  _AddChannelTab _tab = _AddChannelTab.search;
  _SearchSortMode _sortMode = _SearchSortMode.relevance;
  bool _exactHandleOnly = false;
  bool _hideAdded = false;
  bool _hasQuery = false;
  bool _isManualValid = false;

  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _handleController = TextEditingController();
  final _nameController = TextEditingController();
  final _handleFocusNode = FocusNode();

  Timer? _debounceTimer;
  int _searchToken = 0;
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _searchError;
  String _lastQuery = '';
  List<YoutubeChannelResult> _results = const [];
  String? _handleError;

  @override
  void initState() {
    super.initState();
    Future.delayed(AppConstants.defaultAnimDuration, () {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _handleFocusNode.dispose();
    _handleController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _onTabChanged(_AddChannelTab nextTab) {
    if (_tab == nextTab) return;
    setState(() => _tab = nextTab);
    Future.microtask(() {
      if (!mounted) return;
      if (nextTab == _AddChannelTab.search) {
        _searchFocusNode.requestFocus();
      } else {
        _handleFocusNode.requestFocus();
      }
    });
  }

  void _onQueryChanged(String value) {
    _debounceTimer?.cancel();
    final hasQuery = value.isNotEmpty;
    final trimmed = value.trim();

    if (trimmed.length < 2) {
      setState(() {
        _hasQuery = hasQuery;
        _searchToken++;
        _isLoading = false;
        _hasSearched = false;
        _searchError = null;
        _results = const [];
        _lastQuery = trimmed;
      });
      return;
    }

    if (hasQuery != _hasQuery) {
      setState(() => _hasQuery = hasQuery);
    }
    _debounceTimer = Timer(_debounceDelay, () => _runSearch(trimmed));
  }

  void _onHandleChanged(String value) {
    final valid = YoutubeChannel.normalizeHandle(value).isNotEmpty;
    if (valid != _isManualValid || _handleError != null) {
      setState(() {
        _isManualValid = valid;
        _handleError = null;
      });
    }
  }

  Future<void> _runSearch(String rawQuery) async {
    _debounceTimer?.cancel();
    final query = rawQuery.trim();
    if (query.length < 2) return;

    final token = ++_searchToken;
    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _searchError = null;
      _lastQuery = query;
    });

    try {
      final results = await YoutubeSearchService.searchChannels(query);
      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _searchError = context.locale.youtube_search_channel_error;
        _results = const [];
        _isLoading = false;
      });
    }
  }

  void _addFromResult(YoutubeChannelResult result) {
    ref.read(wellBeingProvider.notifier).addYoutubeChannel(
          handle: result.handle,
          name: result.name,
        );
  }

  void _submitManual() {
    final handle = YoutubeChannel.normalizeHandle(_handleController.text);
    if (handle.isEmpty) {
      setState(
        () => _handleError = context.locale.youtube_add_channel_handle_error,
      );
      return;
    }
    ref.read(wellBeingProvider.notifier).addYoutubeChannel(
          handle: handle,
          name: _nameController.text.trim(),
        );
    Navigator.of(context).pop();
  }

  String _normalizeFilterQuery(String raw) {
    final normalized = YoutubeChannel.normalizeHandle(raw);
    if (normalized.isNotEmpty) return normalized;
    return raw
        .trim()
        .replaceAll('@', '')
        .replaceAll(RegExp(r'\s+'), '')
        .toLowerCase();
  }

  List<YoutubeChannelResult> _filterAndSortResults(Set<String> addedHandles) {
    final queryHandle = _normalizeFilterQuery(_lastQuery);
    var filtered = _results.where((item) {
      if (_hideAdded && addedHandles.contains(item.handle)) return false;
      if (_exactHandleOnly && queryHandle.isNotEmpty) {
        return item.handle.contains(queryHandle);
      }
      return true;
    }).toList();

    if (_sortMode == _SearchSortMode.subscribers) {
      filtered.sort((a, b) => b.subscriberCount.compareTo(a.subscriberCount));
    } else if (_exactHandleOnly && queryHandle.isNotEmpty) {
      filtered.sort((a, b) {
        final aExact = a.handle == queryHandle ? 0 : 1;
        final bExact = b.handle == queryHandle ? 0 : 1;
        return aExact.compareTo(bExact);
      });
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final allowedChannels = ref.watch(
      wellBeingProvider.select((v) => v.allowedYoutubeChannels),
    );
    final addedHandles = allowedChannels.map((c) => c.handle).toSet();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: AnimatedSize(
        duration: AppConstants.defaultAnimDuration,
        curve: AppConstants.defaultCurve,
        alignment: Alignment.topCenter,
        child: _tab == _AddChannelTab.search
            ? DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.85,
                minChildSize: 0.5,
                maxChildSize: 0.95,
                builder: (context, scrollController) => Column(
                  children: [
                    _buildSheetHeader(context, colorScheme),
                    _buildSearchControls(context, colorScheme),
                    Expanded(
                      child: _buildSearchResults(
                        context,
                        scrollController,
                        addedHandles,
                      ),
                    ),
                  ],
                ),
              )
            : SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSheetHeader(context, colorScheme),
                      _buildManualForm(context, colorScheme),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSheetHeader(BuildContext context, ColorScheme colorScheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        12.vBox,
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        12.vBox,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: StyledText(
                  context.locale.youtube_add_channel_dialog_title,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                icon: const Icon(FluentIcons.dismiss_20_regular),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: _InsetSegmentedToggle(
            selected: _tab,
            onChanged: _onTabChanged,
            searchLabel: context.locale.youtube_add_channel_tab_search,
            manualLabel: context.locale.youtube_add_channel_tab_manual,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required ColorScheme colorScheme,
    String? hintText,
    String? labelText,
    String? errorText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    EdgeInsetsGeometry contentPadding =
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  }) {
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      errorText: errorText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colorScheme.surfaceContainerHigh,
      contentPadding: contentPadding,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _buildSearchControls(BuildContext context, ColorScheme colorScheme) {
    final sortLabel = _sortMode == _SearchSortMode.relevance
        ? context.locale.youtube_search_filter_relevance
        : context.locale.youtube_search_filter_subscribers;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            textInputAction: TextInputAction.search,
            onChanged: _onQueryChanged,
            onSubmitted: _runSearch,
            onTapOutside: (_) => _searchFocusNode.unfocus(),
            decoration: _inputDecoration(
              colorScheme: colorScheme,
              hintText: context.locale.youtube_search_channel_hint,
              prefixIcon: const Icon(FluentIcons.search_20_regular),
              suffixIcon: _hasQuery
                  ? IconButton(
                      icon: const Icon(FluentIcons.dismiss_circle_20_regular),
                      onPressed: () {
                        _searchController.clear();
                        _onQueryChanged('');
                      },
                    )
                  : null,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              PopupMenuButton<_SearchSortMode>(
                initialValue: _sortMode,
                onSelected: (mode) => setState(() => _sortMode = mode),
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: _SearchSortMode.relevance,
                    child: Text(ctx.locale.youtube_search_filter_relevance),
                  ),
                  PopupMenuItem(
                    value: _SearchSortMode.subscribers,
                    child: Text(ctx.locale.youtube_search_filter_subscribers),
                  ),
                ],
                child: FilterPill(
                  label: sortLabel,
                  icon: FluentIcons.arrow_sort_20_regular,
                  isSelected: _sortMode == _SearchSortMode.subscribers,
                ),
              ),
              Container(
                width: 1,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
              FilterPill(
                label: context.locale.youtube_search_filter_exact,
                isSelected: _exactHandleOnly,
                onPressed: () =>
                    setState(() => _exactHandleOnly = !_exactHandleOnly),
              ),
              8.hBox,
              FilterPill(
                label: context.locale.youtube_search_filter_hide_added,
                isSelected: _hideAdded,
                icon: _hideAdded
                    ? FluentIcons.eye_off_20_filled
                    : FluentIcons.eye_off_20_regular,
                onPressed: () => setState(() => _hideAdded = !_hideAdded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    ScrollController scrollController,
    Set<String> addedHandles,
  ) {
    final visibleResults = _filterAndSortResults(addedHandles);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_searchError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledText(
                _searchError!,
                fontSize: 14,
                isSubtitle: true,
                textAlign: TextAlign.center,
              ),
              12.vBox,
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => _runSearch(_searchController.text),
                    icon: const Icon(FluentIcons.arrow_clockwise_20_regular),
                    label: Text(context.locale.youtube_search_channel_retry),
                  ),
                  TextButton.icon(
                    onPressed: () => _onTabChanged(_AddChannelTab.manual),
                    icon: const Icon(FluentIcons.mention_20_regular),
                    label: Text(context.locale.youtube_add_channel_tab_manual),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasSearched) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: StyledText(
            context.locale.youtube_search_channel_prompt,
            fontSize: 14,
            isSubtitle: true,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (visibleResults.isEmpty) {
      final allHiddenAsAdded = _results.isNotEmpty && _hideAdded;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: StyledText(
            allHiddenAsAdded
                ? context.locale.youtube_search_all_added
                : context.locale.youtube_search_channel_empty,
            fontSize: 14,
            isSubtitle: true,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final bottomPad = 24 + MediaQuery.paddingOf(context).bottom;
    return ListView.builder(
      controller: scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomPad),
      itemCount: visibleResults.length,
      itemBuilder: (context, index) {
        final item = visibleResults[index];
        final isAdded = addedHandles.contains(item.handle);
        final displayName =
            item.name.isEmpty ? item.displayHandle : item.name;

        return DefaultListTile(
          position: getItemPositionInList(index, visibleResults.length),
          leading: YoutubeChannelAvatar(
            label: displayName,
            avatarUrl: item.avatarUrl,
          ),
          title: StyledText(
            displayName,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledText(
                item.displayHandle,
                fontSize: 13,
                isSubtitle: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (item.subscriberLabel.isNotEmpty)
                StyledText(
                  item.subscriberLabel,
                  fontSize: 12,
                  isSubtitle: true,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          trailing: isAdded
              ? TextButton.icon(
                  onPressed: null,
                  icon: const Icon(
                    FluentIcons.checkmark_16_filled,
                    size: 16,
                  ),
                  label: Text(context.locale.youtube_channel_added_label),
                )
              : FilledButton.tonal(
                  onPressed: () => _addFromResult(item),
                  child: Text(context.locale.youtube_add_channel_button),
                ),
        );
      },
    );
  }

  Widget _buildManualForm(BuildContext context, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _handleController,
            focusNode: _handleFocusNode,
            textInputAction: TextInputAction.next,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            onChanged: _onHandleChanged,
            decoration: _inputDecoration(
              colorScheme: colorScheme,
              labelText: context.locale.youtube_add_channel_handle_label,
              hintText: context.locale.youtube_add_channel_handle_hint,
              errorText: _handleError,
              prefixIcon: const Icon(FluentIcons.mention_20_regular),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
          16.vBox,
          TextField(
            controller: _nameController,
            textInputAction: TextInputAction.done,
            onTapOutside: (_) => FocusScope.of(context).unfocus(),
            onSubmitted: (_) {
              if (_isManualValid) _submitManual();
            },
            decoration: _inputDecoration(
              colorScheme: colorScheme,
              labelText: context.locale.youtube_add_channel_name_label,
              hintText: context.locale.youtube_add_channel_name_hint,
              prefixIcon: const Icon(FluentIcons.person_20_regular),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
          24.vBox,
          FilledButton(
            onPressed: _isManualValid ? _submitManual : null,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(context.locale.youtube_add_channel_button),
          ),
        ],
      ),
    );
  }
}

class _InsetSegmentedToggle extends StatelessWidget {
  const _InsetSegmentedToggle({
    required this.selected,
    required this.onChanged,
    required this.searchLabel,
    required this.manualLabel,
  });

  final _AddChannelTab selected;
  final ValueChanged<_AddChannelTab> onChanged;
  final String searchLabel;
  final String manualLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          _segment(
            context: context,
            colorScheme: colorScheme,
            value: _AddChannelTab.search,
            label: searchLabel,
            icon: selected == _AddChannelTab.search
                ? FluentIcons.search_20_filled
                : FluentIcons.search_20_regular,
          ),
          _segment(
            context: context,
            colorScheme: colorScheme,
            value: _AddChannelTab.manual,
            label: manualLabel,
            icon: selected == _AddChannelTab.manual
                ? FluentIcons.mention_20_filled
                : FluentIcons.mention_20_regular,
          ),
        ],
      ),
    );
  }

  Widget _segment({
    required BuildContext context,
    required ColorScheme colorScheme,
    required _AddChannelTab value,
    required String label,
    required IconData icon,
  }) {
    final isSelected = selected == value;
    final fgColor = isSelected
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;

    return Expanded(
      child: Material(
        color: isSelected ? colorScheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: fgColor),
                6.hBox,
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular YouTube channel avatar with subtle border and monogram fallback.
class YoutubeChannelAvatar extends StatelessWidget {
  const YoutubeChannelAvatar({
    super.key,
    required this.label,
    this.avatarUrl = '',
  });

  final String label;
  final String avatarUrl;

  String _initial() {
    final match = RegExp(r'[A-Za-z0-9]').firstMatch(label);
    return match?.group(0)?.toUpperCase() ?? '';
  }

  Widget _buildFallback(ColorScheme colorScheme) {
    final initial = _initial();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      color: colorScheme.surfaceContainerHighest,
      child: initial.isEmpty
          ? Icon(
              FluentIcons.person_20_regular,
              color: colorScheme.onSurfaceVariant,
            )
          : Text(
              initial,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderColor = colorScheme.onSurface.withValues(alpha: 0.12);

    Widget child;
    if (avatarUrl.isEmpty) {
      child = _buildFallback(colorScheme);
    } else {
      final cacheSize = (40 * MediaQuery.devicePixelRatioOf(context)).round();
      child = Image.network(
        avatarUrl,
        width: 40,
        height: 40,
        cacheWidth: cacheSize,
        cacheHeight: cacheSize,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildFallback(colorScheme),
      );
    }

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: ClipOval(child: child),
    );
  }
}
