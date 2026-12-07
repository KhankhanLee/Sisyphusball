import 'package:flutter/material.dart';

import '../../copy.dart';
import '../../data/models.dart';
import '../../story/story_library.dart';
import '../../story/story_script.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/panel.dart';

/// Every chapter: open ones to read (or read again), locked ones with what
/// it takes to open them.
class StoryListScreen extends StatelessWidget {
  const StoryListScreen({
    super.key,
    required this.library,
    required this.standing,
    required this.onRead,
    required this.onBack,
  });

  final StoryLibrary library;
  final Standing standing;
  final void Function(Chapter chapter) onRead;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Panel(maxWidth: 460, children: [
        Text(Copy.story, style: TextStyles.heading),
        const SizedBox(height: 4),
        Text(Copy.storySubtitle, textAlign: TextAlign.center, style: TextStyles.small),
        const SizedBox(height: 6),
        for (final (i, c) in library.chapters.indexed)
          _ChapterRow(
            number: i + 1,
            chapter: c,
            open: library.isOpen(c, standing),
            read: library.isRead(c),
            onRead: () => onRead(c),
          ),
        GameButton(Copy.back, onPressed: onBack),
      ]);
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow(
      {required this.number, required this.chapter, required this.open, required this.read, required this.onRead});

  final int number;
  final Chapter chapter;
  final bool open, read;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: open ? onRead : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: open ? const Color(0x0FFFFFFF) : const Color(0x06FFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: open && !read ? Palette.accent : Palette.hairline),
          ),
          child: Row(children: [
            SizedBox(
              width: 30,
              child: Text('$number',
                  style: TextStyle(fontWeight: FontWeight.w800, color: open ? Palette.accent : Palette.muted)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(open ? chapter.title : Copy.lockedChapter,
                    style: TextStyle(fontWeight: FontWeight.w800, color: open ? Palette.ink : Palette.muted)),
                if (!open) Text(_rule(chapter.unlock), style: TextStyles.small),
              ]),
            ),
            if (open && !read)
              Text(Copy.newChapter, style: TextStyle(color: Palette.accent, fontWeight: FontWeight.w700))
            else
              Icon(open ? Icons.menu_book : Icons.lock_outline, size: 18, color: Palette.muted),
          ]),
        ),
      );
}

/// What it takes to open a chapter, in the player's language.
String _rule(Unlock u) => switch (u) {
      RunsUnlock(:final runs) => Copy.unlockRule(runs: runs),
      BestUnlock(:final meters) => Copy.unlockRule(best: meters),
      TotalUnlock(:final meters) => Copy.unlockRule(total: meters),
      FeatUnlock(:final featId) => Copy.unlockRule(feat: featId),
      StartUnlock() => Copy.unlockRule(),
    };
