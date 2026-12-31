// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'jellyfin.dart';
import 'jellyfin_browser.dart';
import 'media_widgets.dart';
import 'player_page.dart';
import 'player_service.dart';
import 'shell.dart';
import 'themes.dart';

IconData _icon(JellyfinItem item) => switch (item.type) {
      'Movie' => Icons.movie_outlined,
      'MusicAlbum' || 'Audio' => Icons.album_outlined,
      _ => item.isFolder ? Icons.folder_outlined : Icons.play_circle_outline,
    };

void _open(
  BuildContext context,
  JellyfinClient client,
  PlayerService player,
  JellyfinItem item,
  List<JellyfinItem> siblings,
) {
  if (!item.isPlayable) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          item.isLibrary
              ? _LibraryPage(client: client, player: player, library: item)
              : _FolderPage(client: client, player: player, folder: item),
    ));
    return;
  }
  final queue = [
    for (final s in siblings)
      if (s.isPlayable) client.toChannel(s),
  ];
  player.play(
    client.toChannel(item),
    queue,
    label: item.isEpisode ? item.subtitle : 'Dans cette liste',
  );
  if (item.isAudio) return;
  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
    builder: (_) => PlayerPage(player: player),
  ));
}

class _ItemCard extends StatelessWidget {
  const _ItemCard(this.client, this.player, this.item, this.items);

  final JellyfinClient client;
  final PlayerService player;
  final JellyfinItem item;

  /// Éléments voisins, pour enchaîner la lecture.
  final List<JellyfinItem> items;

  @override
  Widget build(BuildContext context) {
    return MediaCard(
      title: item.name,
      subtitle: item.subtitle,
      cover: client.image(item),
      icon: _icon(item),
      progress: item.progress,
      done: item.played,
      onTap: () => _open(context, client, player, item, items),
    );
  }
}

class JellyfinPage extends StatefulWidget {
  const JellyfinPage({
    super.key,
    required this.client,
    required this.player,
    required this.onLogout,
  });

  final JellyfinClient client;
  final PlayerService player;
  final VoidCallback onLogout;

  @override
  State<JellyfinPage> createState() => _JellyfinPageState();
}

class _JellyfinPageState extends State<JellyfinPage> {
  late Future<List<List<JellyfinItem>>> _home = _load();
  String _query = '';

  JellyfinClient get client => widget.client;

  Future<List<List<JellyfinItem>>> _load() => Future.wait([
        client.views(),
        client.resume(),
        client.nextUp(),
      ]);

  void _refresh() => setState(() {
        _home = _load();
      });

  @override
  Widget build(BuildContext context) {
    return ThemedScaffold(
      appBar: AppBar(
        leading: HomeLogo.of(context),
        title: const Text('Jellyfin'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(children: [
        SearchField(onSubmit: (value) => setState(() => _query = value)),
        Expanded(
          child: _query.isEmpty
              ? _buildHome()
              : JellyfinBrowser(
                  client: client,
                  query: _query,
                  itemBuilder: (item, items) =>
                      _ItemCard(client, widget.player, item, items),
                ),
        ),
      ]),
    );
  }

  Widget _buildHome() => FutureBuilder<List<List<JellyfinItem>>>(
        future: _home,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorRetry(
              message: describeError(snapshot.error!),
              onRetry: _refresh,
            );
          }
          final [views, resume, nextUp] = snapshot.data!;
          final featured = [...resume, ...nextUp];
          return ListView(children: [
            if (featured.isNotEmpty)
              _Hero(
                client: client,
                item: featured.first,
                onPlay: () => _open(
                  context,
                  client,
                  widget.player,
                  featured.first,
                  [featured.first],
                ),
              ),
            _row('Bibliothèques', views, 170),
            _row('Reprendre', resume, 260),
            _row('À suivre', nextUp, 260),
          ]);
        },
      );

  Widget _row(String title, List<JellyfinItem> items, double height) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      SizedBox(
        height: height,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: items.length,
          itemBuilder: (_, index) => SizedBox(
            width: 170,
            child: _ItemCard(client, widget.player, items[index], items),
          ),
        ),
      ),
    ]);
  }
}

/// Grande bannière de l'élément à reprendre.
class _Hero extends StatelessWidget {
  const _Hero({required this.client, required this.item, required this.onPlay});

  final JellyfinClient client;
  final JellyfinItem item;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final started = item.progress > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 220,
          child: Stack(fit: StackFit.expand, children: [
            Image.network(
              client.backdrop(item),
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.4),
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            // Le texte blanc reste lisible sur toutes les images.
            const TextShade(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(color: Colors.white),
                  ),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onPlay,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(started ? 'Reprendre' : 'Lire'),
                  ),
                ],
              ),
            ),
            if (started)
              Align(
                alignment: Alignment.bottomCenter,
                child: LinearProgressIndicator(value: item.progress),
              ),
          ]),
        ),
      ),
    );
  }
}

class _LibraryPage extends StatefulWidget {
  const _LibraryPage({
    required this.client,
    required this.player,
    required this.library,
  });

  final JellyfinClient client;
  final PlayerService player;
  final JellyfinItem library;

  @override
  State<_LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<_LibraryPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(title: Text(widget.library.name)),
        body: Column(children: [
          SearchField(onSubmit: (value) => setState(() => _query = value)),
          Expanded(
            child: JellyfinBrowser(
              client: widget.client,
              library: widget.library,
              query: _query,
              itemBuilder: (item, items) =>
                  _ItemCard(widget.client, widget.player, item, items),
            ),
          ),
        ]),
      );
}

class _FolderPage extends StatelessWidget {
  const _FolderPage({
    required this.client,
    required this.player,
    required this.folder,
  });

  final JellyfinClient client;
  final PlayerService player;
  final JellyfinItem folder;

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(title: Text(folder.name)),
        body: PagedGrid<JellyfinItem>(
          pageSize: JellyfinClient.pageSize,
          load: (offset) => client.children(folder, offset),
          itemBuilder: (_, items, index) =>
              _ItemCard(client, player, items[index], items),
        ),
      );
}
