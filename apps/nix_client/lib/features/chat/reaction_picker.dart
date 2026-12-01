import 'package:flutter/material.dart';

import '../emoji/nix_emoji_picker.dart';

/// Seletor de reações: delega ao componente unificado [NixEmojiPicker],
/// ancorado próximo à mensagem e limitado à janela.
Future<String?> showReactionPicker(BuildContext context, {Rect? anchor}) =>
    showNixEmojiPopover(context, anchor: anchor ?? globalRectOf(context));
