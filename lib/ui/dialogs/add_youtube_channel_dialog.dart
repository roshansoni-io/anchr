/*
 *
 *  * Copyright (c) 2026 anchr (https://github.com/roshansoni-io/anchr)
 *  * Author : Roshan Soni (https://github.com/roshansoni-io)
 *  *
 *  * This source code is licensed under the GPL-2.0 license license found in the
 *  * LICENSE file in the root directory of this source tree.
 *
 */

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';
import 'package:mindful/config/app_constants.dart';
import 'package:mindful/core/extensions/ext_build_context.dart';
import 'package:mindful/models/youtube_channel.dart';
import 'package:mindful/ui/common/styled_text.dart';
import 'package:mindful/ui/transitions/default_hero.dart';
import 'package:mindful/ui/transitions/hero_page_route.dart';

/// Opens a hero-animated dialog to add an allowlisted YouTube channel.
Future<YoutubeChannel?> showAddYoutubeChannelDialog({
  required BuildContext context,
  required Object heroTag,
}) {
  return Navigator.of(context).push<YoutubeChannel>(
    HeroPageRoute(
      builder: (_) => _AddYoutubeChannelDialog(heroTag: heroTag),
    ),
  );
}

class _AddYoutubeChannelDialog extends StatefulWidget {
  const _AddYoutubeChannelDialog({required this.heroTag});

  final Object heroTag;

  @override
  State<_AddYoutubeChannelDialog> createState() =>
      _AddYoutubeChannelDialogState();
}

class _AddYoutubeChannelDialogState extends State<_AddYoutubeChannelDialog> {
  final _handleController = TextEditingController();
  final _nameController = TextEditingController();
  final _handleFocusNode = FocusNode();
  String? _handleError;

  @override
  void initState() {
    super.initState();
    Future.delayed(AppConstants.defaultAnimDuration * 1.75, () {
      if (mounted) _handleFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _handleFocusNode.dispose();
    _handleController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final handle = YoutubeChannel.normalizeHandle(_handleController.text);
    if (handle.isEmpty) {
      setState(() => _handleError = context.locale.youtube_add_channel_handle_error);
      return;
    }
    Navigator.maybePop(
      context,
      YoutubeChannel(handle: handle, name: _nameController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: bottomInset),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(24),
          alignment: Alignment.center,
          child: DefaultHero(
            tag: widget.heroTag,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: AlertDialog(
                scrollable: true,
                icon: const Icon(FluentIcons.person_20_filled),
                title: StyledText(
                  context.locale.youtube_add_channel_dialog_title,
                  fontSize: 16,
                ),
                insetPadding: EdgeInsets.zero,
                content: SizedBox(
                  width: MediaQuery.of(context).size.width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _handleController,
                        focusNode: _handleFocusNode,
                        textInputAction: TextInputAction.next,
                        onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          labelText:
                              context.locale.youtube_add_channel_handle_label,
                          hintText:
                              context.locale.youtube_add_channel_handle_hint,
                          helperText:
                              context.locale.youtube_add_channel_dialog_info,
                          helperMaxLines: 6,
                          errorText: _handleError,
                          prefixIcon: const Icon(FluentIcons.mention_20_regular),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onChanged: (_) {
                          if (_handleError != null) {
                            setState(() => _handleError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameController,
                        textInputAction: TextInputAction.done,
                        onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          labelText:
                              context.locale.youtube_add_channel_name_label,
                          hintText:
                              context.locale.youtube_add_channel_name_hint,
                          prefixIcon: const Icon(FluentIcons.person_20_regular),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onSubmitted: (_) => _submit(),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: Text(context.locale.dialog_button_cancel),
                  ),
                  TextButton(
                    onPressed: _submit,
                    child: Text(context.locale.youtube_add_channel_button),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
