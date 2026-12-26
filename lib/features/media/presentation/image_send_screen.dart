import 'package:flutter/material.dart';

import '../../chat/domain/message.dart';
import '../../chat/presentation/outgoing_uploads.dart';
import '../../../core/written_text.dart';
import '../../../l10n/l10n.dart';

/// Preview of the picked images with an optional caption. Pops with the caption ('' for
/// none) when the user sends, or null when they back out.
class ImageSendScreen extends StatefulWidget {
  const ImageSendScreen({super.key, required this.images});

  final List<PickedImage> images;

  @override
  State<ImageSendScreen> createState() => _ImageSendScreenState();
}

class _ImageSendScreenState extends State<ImageSendScreen> {
  final _caption = TextEditingController();
  int _page = 0;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.images.length;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          n == 1
              ? context.l10n.sendPhoto
              : context.l10n.photoOfCount(_page + 1, n),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              itemCount: n,
              onPageChanged: (p) => setState(() => _page = p),
              itemBuilder: (_, i) => InteractiveViewer(
                child: Center(
                  child: Image.memory(
                    widget.images[i].bytes,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: ListenableBuilder(
                      listenable: _caption,
                      builder: (context, _) => TextField(
                        key: const Key('captionField'),
                        textDirection: writtenDirection(_caption.text),
                        controller: _caption,
                        maxLength: MessagePolicy.maxTextLength,
                        minLines: 1,
                        maxLines: 4,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: n == 1
                              ? context.l10n.addCaption
                              : context.l10n.captionFirst,
                          hintStyle: const TextStyle(color: Colors.white60),
                          counterText: '',
                          filled: true,
                          fillColor: Colors.white12,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('sendImages'),
                    tooltip: context.l10n.send,
                    onPressed: () => Navigator.pop(context, _caption.text),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
