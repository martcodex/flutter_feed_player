import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/episode_playback_strategy.dart';
import '../core/player_factory.dart';
import '../models/playable_models.dart';
import '../widgets/player_seek_bar.dart';
import 'episode_player_controller.dart';
import 'episode_player_view.dart';

/// Default episode chrome: top bar, side actions, bottom meta/seek, boost badge.
///
/// Respects [EpisodePlayerController.showChrome] with fade animation.
/// While scrubbing, clears chrome and keeps only the seek bar + time.
class EpisodePlayerChrome extends StatefulWidget {
  const EpisodePlayerChrome({
    super.key,
    required this.slot,
    this.onBack,
    this.onShare,
    this.onOpenEpisodeList,
    this.showTopBar = true,
    this.showSideActions = true,
    this.showBottomChrome = true,
    this.showCenterPlay = true,
    this.showBoostBadge = true,
  });

  final EpisodePlayerSlot slot;
  final VoidCallback? onBack;
  final VoidCallback? onShare;
  final VoidCallback? onOpenEpisodeList;
  final bool showTopBar;
  final bool showSideActions;
  final bool showBottomChrome;
  final bool showCenterPlay;
  final bool showBoostBadge;

  @override
  State<EpisodePlayerChrome> createState() => _EpisodePlayerChromeState();
}

class _EpisodePlayerChromeState extends State<EpisodePlayerChrome> {
  bool _scrubbing = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.slot.isActive) return const SizedBox.shrink();

    final slot = widget.slot;
    final c = slot.controller;
    final ep = slot.episode;
    final series = slot.series;
    final topPad = MediaQuery.paddingOf(context).top;
    final showUi = c.showChrome && !_scrubbing;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_scrubbing && widget.showCenterPlay && _showPausedPlay(c))
          EpisodeCenterControl(
            isPlaying: false,
            onPressed: c.togglePlayPause,
          ),
        AnimatedOpacity(
          opacity: showUi ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: IgnorePointer(
            ignoring: !showUi,
            child: Stack(
              children: [
                if (widget.showCenterPlay && _showPauseWhilePlaying(c))
                  EpisodeCenterControl(
                    isPlaying: true,
                    onPressed: c.togglePlayPause,
                  ),
                if (widget.showTopBar)
                  EpisodeTopBar(
                    topPad: topPad,
                    label: ep.displayLabel,
                    speed: c.playbackSpeed,
                    quality: c.quality,
                    onBack: widget.onBack ?? () => Navigator.maybePop(context),
                    onSpeed: () => showEpisodeSpeedSheet(context, c),
                    onQuality: c.qualityOptionsFor(ep).length > 1
                        ? () => showEpisodeQualitySheet(context, c, ep)
                        : null,
                  ),
                if (widget.showSideActions)
                  EpisodeSideActions(
                    onEpisodes: widget.onOpenEpisodeList ??
                        () => showEpisodeListSheet(context),
                    onShare: widget.onShare,
                  ),
              ],
            ),
          ),
        ),
        if (widget.showBottomChrome && (c.showChrome || _scrubbing))
          EpisodeBottomChrome(
            title: series.title,
            episodeTitle: ep.title.isNotEmpty ? ep.title : ep.displayLabel,
            description:
                ep.description.isNotEmpty ? ep.description : series.description,
            seekController: slot.player,
            onSeekStart: c.revealChrome,
            onScrubbingChanged: (v) => setState(() => _scrubbing = v),
          ),
        if (widget.showBoostBadge && c.isBoosting && !_scrubbing)
          const EpisodeBoostBadge(),
      ],
    );
  }
}

/// Large center play / pause control.
class EpisodeCenterControl extends StatelessWidget {
  const EpisodeCenterControl({
    super.key,
    required this.isPlaying,
    required this.onPressed,
    this.size = 72,
    this.color = Colors.white70,
  });

  final bool isPlaying;
  final VoidCallback onPressed;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: Icon(
          isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          color: color,
          size: size,
        ),
      ),
    );
  }
}

bool _centerReady(EpisodePlayerController c) {
  return c.videoFrameReady && !c.hasPlaybackError;
}

bool _showPausedPlay(EpisodePlayerController c) {
  return c.showCenterPlay && _centerReady(c);
}

bool _showPauseWhilePlaying(EpisodePlayerController c) {
  return c.showCenterPause && c.isPlaying && _centerReady(c);
}

/// Large center play glyph (non-interactive). Prefer [EpisodeCenterControl].
class EpisodeCenterPlayIcon extends StatelessWidget {
  const EpisodeCenterPlayIcon({
    super.key,
    this.size = 72,
    this.color = Colors.white70,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Icon(Icons.play_arrow_rounded, color: color, size: size),
      ),
    );
  }
}

/// "2.0x" badge while long-press boosting.
class EpisodeBoostBadge extends StatelessWidget {
  const EpisodeBoostBadge({
    super.key,
    this.label = '2.0x',
    this.top = 120,
  });

  final String label;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// Back / title / quality / speed row.
class EpisodeTopBar extends StatelessWidget {
  const EpisodeTopBar({
    super.key,
    required this.topPad,
    required this.label,
    required this.speed,
    required this.onBack,
    required this.onSpeed,
    this.quality,
    this.onQuality,
  });

  final double topPad;
  final String label;
  final double speed;
  final VoidCallback onBack;
  final VoidCallback onSpeed;

  /// Current rendition label, e.g. `720p` or `Auto`. Hidden when null.
  final String? quality;

  /// Opens the quality sheet. Hidden when null (single-URL clips).
  final VoidCallback? onQuality;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: topPad + 8,
      left: 8,
      right: 8,
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          ),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (quality != null && onQuality != null)
            TextButton(
              onPressed: onQuality,
              child: Text(
                quality!,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          TextButton(
            onPressed: onSpeed,
            child: Text(
              '${speed}x',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Right-side episode list / share.
class EpisodeSideActions extends StatelessWidget {
  const EpisodeSideActions({
    super.key,
    this.onEpisodes,
    this.onShare,
  });

  final VoidCallback? onEpisodes;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 10,
      bottom: 220,
      child: Column(
        children: [
          EpisodeCircleIcon(icon: Icons.list_rounded, onTap: onEpisodes),
          const SizedBox(height: 18),
          EpisodeCircleIcon(icon: Icons.ios_share_rounded, onTap: onShare),
        ],
      ),
    );
  }
}

/// Circular icon button used by [EpisodeSideActions].
class EpisodeCircleIcon extends StatelessWidget {
  const EpisodeCircleIcon({super.key, required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}

/// Bottom series / episode meta + seek bar.
///
/// While scrubbing, meta is hidden so only the seek bar + time remain.
class EpisodeBottomChrome extends StatefulWidget {
  const EpisodeBottomChrome({
    super.key,
    required this.title,
    required this.episodeTitle,
    required this.description,
    required this.seekController,
    this.onSeekStart,
    this.belowMeta,
    this.onScrubbingChanged,
  });

  final String title;
  final String episodeTitle;
  final String description;
  final VideoPlayerController? seekController;
  final VoidCallback? onSeekStart;

  /// Optional content rendered under the episode meta (above the seek bar).
  final Widget? belowMeta;
  final ValueChanged<bool>? onScrubbingChanged;

  @override
  State<EpisodeBottomChrome> createState() => _EpisodeBottomChromeState();
}

class _EpisodeBottomChromeState extends State<EpisodeBottomChrome> {
  bool _scrubbing = false;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final desc = widget.description.length > 90
        ? '${widget.description.substring(0, 90)}…'
        : widget.description;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          _scrubbing ? 16 : 40,
          16,
          14 + bottom,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black87.withValues(alpha: _scrubbing ? 0.55 : 1),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_scrubbing) ...[
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.episodeTitle,
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        desc,
                        style: const TextStyle(
                            color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.belowMeta != null) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 48),
                  child: widget.belowMeta!,
                ),
              ],
              const SizedBox(height: 10),
            ],
            PlayerSeekBar(
              controller: widget.seekController,
              onSeekStart: widget.onSeekStart,
              onScrubbingChanged: (v) {
                setState(() => _scrubbing = v);
                widget.onScrubbingChanged?.call(v);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Modal speed picker; applies selection via [EpisodePlayerController.setSpeed].
Future<void> showEpisodeSpeedSheet(
  BuildContext context,
  EpisodePlayerController controller,
) async {
  final selected = await showModalBottomSheet<double>(
    context: context,
    backgroundColor: const Color(0xFF1C1C1E),
    builder: (ctx) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Playback speed',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            for (final s in EpisodePlaybackStrategy.speedOptions)
              ListTile(
                title: Text(
                  '${s}x',
                  style: TextStyle(
                    color: s == controller.playbackSpeed
                        ? Colors.amber
                        : Colors.white,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, s),
              ),
          ],
        ),
      );
    },
  );
  if (selected != null) {
    await controller.setSpeed(selected);
  }
}

/// Modal quality picker; applies selection via [EpisodePlayerController.setQuality].
Future<void> showEpisodeQualitySheet(
  BuildContext context,
  EpisodePlayerController controller,
  EpisodeItem episode,
) async {
  final options = controller.qualityOptionsFor(episode);
  if (options.length < 2) return;
  final selected = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xFF1C1C1E),
    builder: (ctx) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Quality',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
            for (final q in options)
              ListTile(
                title: Text(
                  q,
                  style: TextStyle(
                    color: PlayerFactory.sameQuality(q, controller.quality)
                        ? Colors.amber
                        : Colors.white,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, q),
              ),
          ],
        ),
      );
    },
  );
  if (selected != null) {
    await controller.setQuality(selected);
  }
}

/// Modal episode list; jumps via [EpisodePlayerScope.animateToEpisode].
Future<void> showEpisodeListSheet(BuildContext context) async {
  final scope = EpisodePlayerScope.of(context);
  final c = scope.controller;
  final selected = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: const Color(0xFF1C1C1E),
    isScrollControlled: true,
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        builder: (_, scroll) {
          return ListView.builder(
            controller: scroll,
            itemCount: c.episodes.length,
            itemBuilder: (_, i) {
              final ep = c.episodes[i];
              final active = i == c.currentIndex;
              return ListTile(
                title: Text(
                  ep.displayLabel,
                  style: TextStyle(
                    color: active ? Colors.amber : Colors.white,
                  ),
                ),
                subtitle: ep.title.isEmpty
                    ? null
                    : Text(
                        ep.title,
                        style: const TextStyle(color: Colors.white54),
                      ),
                onTap: () => Navigator.pop(ctx, i),
              );
            },
          );
        },
      );
    },
  );
  if (selected != null && selected != c.currentIndex) {
    await scope.animateToEpisode(selected);
  }
}
