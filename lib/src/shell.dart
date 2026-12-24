/// Responsive app shell: phone bottom NavigationBar, tablet/desktop
/// NavigationRail (extended >=1280) with track switcher. Content width is
/// capped per screen; desktop gets genuinely different layouts, not a
/// stretched phone UI.
library;

import "package:flutter/material.dart";

import "design.dart";
import "lesson_screens.dart";
import "logic.dart";
import "screens.dart";
import "store.dart";
import "study_screens.dart";

class AppShell extends StatefulWidget {
  final AppState state;
  const AppShell({super.key, required this.state});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  AppState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    final info = trackInfo(track);
    final titles = [
      s.appName,
      "${s.mm ? info.nameMm : info.nameEn} · ${s.lessons}",
      "${s.mm ? info.nameMm : info.nameEn} · ${s.practice}",
      "${s.mm ? info.nameMm : info.nameEn} · ${s.mock}",
      s.more,
    ];
    final destinations = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home, s.home),
      (Icons.menu_book_outlined, Icons.menu_book, s.lessonsShort),
      (Icons.fitness_center_outlined, Icons.fitness_center, s.practiceShort),
      (Icons.assignment_outlined, Icons.assignment, s.mockShort),
      (Icons.more_horiz, Icons.more_horiz, s.more),
    ];

    final body = IndexedStack(
      index: _tab,
      children: [
        HomeScreen(state: state),
        KeyedSubtree(
          key: ValueKey("lessons-$track"),
          child: LessonListScreen(
            state: state,
            track: track,
            embedded: true,
            onOpenLicence: () => _push(LicenceScreen(state: state)),
          ),
        ),
        KeyedSubtree(
          key: ValueKey("practice-$track"),
          child: PracticeScreen(state: state, track: track, embedded: true),
        ),
        KeyedSubtree(
          key: ValueKey("mock-$track"),
          child: MockListScreen(state: state, track: track, embedded: true),
        ),
        KeyedSubtree(
          key: ValueKey("more-$track"),
          child: MoreScreen(state: state),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final phone = isPhoneWidth(width);
        final extended = width >= Breakpoints.railExtended;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              titles[_tab],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.workspace_premium_outlined),
                tooltip: s.licence,
                onPressed: () => _push(LicenceScreen(state: state)),
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: s.settings,
                onPressed: () => _push(SettingsScreen(state: state)),
              ),
            ],
          ),
          body: phone
              ? body
              : Row(
                  children: [
                    NavigationRail(
                      extended: extended,
                      selectedIndex: _tab,
                      onDestinationSelected: (i) => setState(() => _tab = i),
                      leading: Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AppMark(size: 44),
                            if (extended) ...[
                              const SizedBox(height: 10),
                              Text(
                                s.appName,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 14),
                              for (final t in kTracks)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: _RailTrackChip(
                                    state: state,
                                    trackId: t.id,
                                    label: s.mm ? t.nameMm : t.nameEn,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                      destinations: [
                        for (final d in destinations)
                          NavigationRailDestination(
                            icon: Icon(d.$1),
                            selectedIcon: Icon(d.$2),
                            label: Text(d.$3),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                ),
          bottomNavigationBar: phone
              ? NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    for (final d in destinations)
                      NavigationDestination(
                        icon: Icon(d.$1),
                        selectedIcon: Icon(d.$2),
                        label: d.$3,
                      ),
                  ],
                )
              : null,
        );
      },
    );
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class _RailTrackChip extends StatelessWidget {
  final AppState state;
  final String trackId;
  final String label;
  const _RailTrackChip({
    required this.state,
    required this.trackId,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final selected = state.selectedTrack == trackId;
    final palette = context.paletteFor(trackId);
    return SizedBox(
      width: 196,
      child: Material(
        color: selected ? palette.container : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => state.setSelectedTrack(trackId),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: palette.identity,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 18, color: palette.identity),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal track switcher chips (home / more).
class TrackSwitcher extends StatelessWidget {
  final AppState state;
  const TrackSwitcher({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in kTracks) ...[
            Builder(
              builder: (context) {
                final selected = state.selectedTrack == t.id;
                final palette = context.paletteFor(t.id);
                return ChoiceChip(
                  avatar: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: palette.identity,
                      shape: BoxShape.circle,
                    ),
                  ),
                  label: Text(s.mm ? "${t.nameMm} · ${t.nameEn}" : t.nameEn),
                  selected: selected,
                  selectedColor: palette.container,
                  side: BorderSide(
                    color: selected
                        ? palette.identity
                        : Theme.of(context).colorScheme.outlineVariant,
                    width: selected ? 1.6 : 1,
                  ),
                  showCheckmark: false,
                  onSelected: (_) => state.setSelectedTrack(t.id),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
