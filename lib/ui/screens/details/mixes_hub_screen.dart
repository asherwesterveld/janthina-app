import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugin/janthina_plugin_client.dart' show MixHubSection;
import '../../../core/providers/app_providers.dart';
import '../../../l10n/l10n.dart';
import '../../theme/adaptive_layout.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/media_context_menu.dart';
import 'smart_mix_screen.dart';

/// Categorized browse hub for all auto-generated mixes (By Mood, From Your Library,
/// Kids, and Seasonal when the Christmas window is active).
class MixesHubScreen extends ConsumerWidget {
  const MixesHubScreen({super.key, this.kidsOnly = false});

  final bool kidsOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = l10nOf(context);
    final liquidGlass = watchLiquidGlassUi(ref);
    final hubAsync = ref.watch(mixHubProvider);
    final scheme = Theme.of(context).colorScheme;
    final hasTrack = ref.watch(
      playbackProvider.select((s) => s.currentTrack != null),
    );

    return Scaffold(
      extendBodyBehindAppBar: liquidGlass,
      appBar: buildLiquidGlassAppBar(
        context,
        liquidGlass: liquidGlass,
        title: Text(kidsOnly ? l10n.mixesHubKidsTitle : l10n.mixesHubTitle),
        actions: [
          LiquidGlassIconButton(
            enabled: liquidGlass,
            tooltip: l10n.mixesHubRefreshTooltip,
            icon: Icons.refresh_rounded,
            onPressed: () => ref.invalidate(mixHubProvider),
          ),
        ],
      ),
      body: hubAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l10n.mixesHubLoadError('$e'))),
        data: (hub) {
          if (hub == null || hub.sections.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.mixesHubPluginRequired,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            );
          }

          final sections = kidsOnly
              ? hub.sections
                    .map(
                      (section) => MixHubSection(
                        id: section.id,
                        title: section.title,
                        mixes: section.mixes
                            .where((mix) => mix.id.startsWith('kids-'))
                            .toList(),
                      ),
                    )
                    .where((section) => section.mixes.isNotEmpty)
                    .toList()
              : hub.sections;
          if (sections.isEmpty) {
            return Center(child: Text(l10n.mixesHubNoKidsMixes));
          }
          return Builder(
            builder: (bodyContext) => ListView.builder(
              padding: EdgeInsets.only(
                top: liquidGlass ? MediaQuery.paddingOf(bodyContext).top : 0,
                bottom:
                    (hasTrack ? 120 : 32) +
                    MediaQuery.paddingOf(bodyContext).bottom,
              ),
              itemCount: sections.length,
            itemBuilder: (context, sIdx) {
              final section = sections[sIdx];
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Text(
                        section.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        final isTablet = AdaptiveLayout.of(context).isTablet;
                        final textScale = MediaQuery.textScalerOf(context)
                            .scale(1.0)
                            .clamp(1.0, 2.5);
                        final cardWidth = isTablet ? 144.0 : 112.0;
                        final rowHeight =
                            cardWidth + (isTablet ? 60.0 : 56.0) * textScale;
                        return SizedBox(
                          height: rowHeight,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: section.mixes.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) {
                              final mix = section.mixes[i];
                              final artUrl = mix.artworkUrl;
                              void openMenu() {
                                unawaited(
                                  showMediaContextMenu(
                                    context,
                                    ref,
                                    MediaMenuTarget.autoMix(
                                      route: (id: mix.id, recommendation: true),
                                      title: mix.title,
                                      subtitle: mix.subtitle,
                                      artworkUrl: artUrl,
                                    ),
                                  ),
                                );
                              }

                              return SizedBox(
                                width: cardWidth,
                                child: Semantics(
                                  button: true,
                                  label: mix.title,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => unawaited(
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) => SmartMixScreen(
                                            mixType: mix.id,
                                            recommendation: true,
                                            title: mix.title,
                                            subtitle: mix.subtitle,
                                            accentColor: scheme.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    onLongPress: openMenu,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        AspectRatio(
                                          aspectRatio: 1,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: ArtworkImage(
                                              url: artUrl,
                                              size: cardWidth,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          mix.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          mix.subtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: scheme.onSurfaceVariant,
                                            height: 1.15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
            ),
          );
        },
      ),
    );
  }
}
