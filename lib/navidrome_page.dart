// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'gamepad.dart';
import 'l10n.dart';
import 'media_widgets.dart';
import 'models.dart';
import 'navidrome.dart';
import 'player_service.dart';
import 'playlist_dialogs.dart';
import 'shell.dart';
import 'themes.dart';

enum _Section {
  recent,
  all,
  favorites,
  artists,
  playlists;

  String get label => switch (this) {
        recent => tr.recent,
        all => tr.albums,
        favorites => tr.favorites,
        artists => tr.artists,
        playlists => tr.playlists,
      };
}

void _openEntry(
  BuildContext context,
  NavidromeClient client,
  PlayerService player,
  MusicEntry entry,
) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => entry.type == MusicType.artist
        ? ThemedScaffold(
            appBar: AppBar(
              title: Text(entry.name),
              actions: [
                StarButton(client: client, id: entry.id, type: entry.type),
              ],
            ),
            body: _EntryGrid(
              client: client,
              player: player,
              load: (_) => client.artistAlbums(entry.id),
            ),
          )
        : _SongsPage(client: client, player: player, entry: entry),
  ));
}

class _EntryGrid extends StatelessWidget {
  const _EntryGrid({
    super.key,
    required this.client,
    required this.player,
    required this.load,
    this.pageSize,
  });

  final NavidromeClient client;
  final PlayerService player;
  final Future<List<MusicEntry>> Function(int offset) load;
  final int? pageSize;

  @override
  Widget build(BuildContext context) => PagedGrid<MusicEntry>(
        load: load,
        pageSize: pageSize,
        aspectRatio: 0.76,
        itemBuilder: (context, items, index) {
          final entry = items[index];
          return PadHandler(
            onCommand: (command) {
              if (command != PadCommand.favorite ||
                  entry.type == MusicType.playlist) {
                return false;
              }
              toggleStar(context, client, entry.id, entry.type);
              return true;
            },
            child: MediaCard(
              title: entry.name,
              subtitle: entry.subtitle,
              cover: entry.cover,
              icon: switch (entry.type) {
                MusicType.album => Icons.album_outlined,
                MusicType.artist => Icons.person_outline,
                MusicType.playlist => Icons.queue_music,
              },
              onTap: () => _openEntry(context, client, player, entry),
            ),
          );
        },
      );
}

class NavidromePage extends StatefulWidget {
  const NavidromePage({
    super.key,
    required this.client,
    required this.player,
    required this.onLogout,
  });

  final NavidromeClient client;
  final PlayerService player;
  final VoidCallback onLogout;

  @override
  State<NavidromePage> createState() => _NavidromePageState();
}

class _NavidromePageState extends State<NavidromePage> {
  _Section _section = _Section.recent;
  String _query = '';
  int _version = 0;

  NavidromeClient get client => widget.client;

  @override
  Widget build(BuildContext context) {
    final paged = _section.index <= _Section.all.index;
    return ThemedScaffold(
      appBar: AppBar(
        leading: HomeLogo.of(context),
        title: const Text('Navidrome'),
        actions: [
          IconButton(
            tooltip: tr.refresh,
            onPressed: () => setState(() => _version++),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: tr.signOut,
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(children: [
        SearchField(onSubmit: (value) => setState(() => _query = value)),
        if (_query.isEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(children: [
              for (final section in _Section.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(section.label),
                    selected: section == _section,
                    onSelected: (_) => setState(() => _section = section),
                  ),
                ),
            ]),
          ),
        if (_query.isEmpty && _section == _Section.playlists)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.icon(
              onPressed: () => createPlaylist(context, client),
              icon: const Icon(Icons.add),
              label: Text(tr.newPlaylist),
            ),
          ),
        Expanded(
          child: _query.isNotEmpty
              ? _MixedResults(
                  key: ValueKey((_query, _version)),
                  client: client,
                  player: widget.player,
                  load: () => client.search(_query),
                )
              : _section == _Section.favorites
                  ? _MixedResults(
                      key: ValueKey((_section, _version)),
                      client: client,
                      player: widget.player,
                      load: client.favorites,
                      playAll: true,
                    )
                  : ListenableBuilder(
                      listenable: client,
                      builder: (_, __) => _EntryGrid(
                        key: ValueKey((
                          _section,
                          _version,
                          _section == _Section.playlists
                              ? client.playlistRevision
                              : 0,
                        )),
                        client: client,
                        player: widget.player,
                        pageSize: paged ? NavidromeClient.pageSize : null,
                        load: (offset) => switch (_section) {
                          _Section.all =>
                            client.albums('alphabeticalByName', offset),
                          _Section.artists => client.artists(),
                          _Section.playlists => client.playlists(),
                          _ => client.albums('newest', offset),
                        },
                      ),
                    ),
        ),
      ]),
    );
  }
}

/// Artistes, albums et titres : recherche ou favoris.
class _MixedResults extends StatefulWidget {
  const _MixedResults({
    super.key,
    required this.client,
    required this.player,
    required this.load,
    this.playAll = false,
  });

  final NavidromeClient client;
  final PlayerService player;
  final Future<(List<MusicEntry>, List<Channel>)> Function() load;
  final bool playAll;

  @override
  State<_MixedResults> createState() => _MixedResultsState();
}

class _MixedResultsState extends State<_MixedResults> {
  late final _results = widget.load();

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(List<MusicEntry>, List<Channel>)>(
        future: _results,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(describeError(snapshot.error!)));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (entries, songs) = snapshot.data!;
          if (entries.isEmpty && songs.isEmpty) {
            return Center(child: Text(tr.noResults));
          }
          return ListView(children: [
            if (widget.playAll && songs.isNotEmpty)
              _PlayAll(player: widget.player, songs: songs),
            for (final entry in entries)
              ListTile(
                leading: Icon(entry.type == MusicType.artist
                    ? Icons.person_outline
                    : Icons.album_outlined),
                title: Text(entry.name),
                subtitle: Text(entry.subtitle),
                trailing: StarButton(
                  client: widget.client,
                  id: entry.id,
                  type: entry.type,
                ),
                onTap: () =>
                    _openEntry(context, widget.client, widget.player, entry),
              ),
            for (final song in songs)
              SongTile(
                client: widget.client,
                song: song,
                queue: songs,
                player: widget.player,
              ),
          ]);
        },
      );
}

class _PlayAll extends StatelessWidget {
  const _PlayAll({
    required this.player,
    required this.songs,
    this.children = const [],
  });

  final PlayerService player;
  final List<Channel> songs;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(spacing: 12, runSpacing: 8, children: [
          FilledButton.icon(
            autofocus: true,
            onPressed: () => player.play(songs.first, songs),
            icon: const Icon(Icons.play_arrow),
            label: Text(tr.playAll),
          ),
          OutlinedButton.icon(
            onPressed: () {
              final shuffled = [...songs]..shuffle();
              player.play(shuffled.first, shuffled);
            },
            icon: const Icon(Icons.shuffle),
            label: Text(tr.shuffle),
          ),
          ...children,
        ]),
      );
}

class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.client,
    required this.song,
    required this.queue,
    required this.player,
    this.onRemove,
  });

  final NavidromeClient client;
  final Channel song;
  final List<Channel> queue;
  final PlayerService player;

  /// Retire le titre de la playlist affichée.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final selected = player.current?.mediaId == song.mediaId;
          return PadHandler(
            onCommand: (command) {
              if (command != PadCommand.favorite) return false;
              toggleStar(context, client, song.mediaId);
              return true;
            },
            child: ListTile(
              selected: selected,
              leading: Icon(selected ? Icons.graphic_eq : Icons.music_note),
              title: Text(song.title),
              subtitle: Text(
                [
                  if (song.group.isNotEmpty) song.group,
                  formatDuration(song.duration),
                ].join(' · '),
              ),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                StarButton(client: client, id: song.mediaId),
                PopupMenuButton<VoidCallback>(
                  tooltip: tr.moreActions,
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: () =>
                          addToPlaylist(context, client, [song.mediaId]),
                      child: Text(tr.addToPlaylist),
                    ),
                    if (onRemove != null)
                      PopupMenuItem(
                        value: onRemove,
                        child: Text(tr.removeFromPlaylist),
                      ),
                  ],
                ),
              ]),
              onTap: () => player.play(song, queue),
            ),
          );
        },
      );
}

String formatDuration(Duration d) {
  final seconds = '${d.inSeconds % 60}'.padLeft(2, '0');
  if (d.inHours == 0) return '${d.inMinutes}:$seconds';
  return '${d.inHours}:${'${d.inMinutes % 60}'.padLeft(2, '0')}:$seconds';
}

class _SongsPage extends StatefulWidget {
  const _SongsPage({
    required this.client,
    required this.player,
    required this.entry,
  });

  final NavidromeClient client;
  final PlayerService player;
  final MusicEntry entry;

  @override
  State<_SongsPage> createState() => _SongsPageState();
}

class _SongsPageState extends State<_SongsPage> {
  late Future<List<Channel>> _songs = client.songs(entry);
  late String _name = entry.name;

  NavidromeClient get client => widget.client;
  MusicEntry get entry => widget.entry;

  void _reload() {
    if (!mounted) return;
    setState(() {
      _songs = client.songs(entry);
    });
  }

  Future<void> _remove(int index, Channel song) async {
    await runChange(
      context,
      () => client.removeFromPlaylist(entry, index, song.mediaId),
      tr.songRemoved,
    );
    _reload();
  }

  Future<void> _rename() async {
    final name = await askName(context, tr.renamePlaylist, _name);
    if (name == null || !mounted) return;
    final done =
        await runChange(context, () => client.renamePlaylist(entry.id, name));
    if (done && mounted) setState(() => _name = name);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.deleteSourceQuestion(_name)),
        content: Text(tr.deletePlaylistDetails),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final done = await runChange(
      context,
      () => client.deletePlaylist(entry.id),
      tr.playlistDeleted,
    );
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(
          title: Text(_name),
          actions: [
            if (entry.type == MusicType.album)
              StarButton(client: client, id: entry.id, type: entry.type),
            if (entry.editable) ...[
              IconButton(
                tooltip: tr.rename,
                onPressed: _rename,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: tr.deletePlaylist,
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
        body: FutureBuilder<List<Channel>>(
          future: _songs,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorRetry(
                message: describeError(snapshot.error!),
                onRetry: _reload,
              );
            }
            final songs = snapshot.data;
            if (songs == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (songs.isEmpty) {
              return Center(
                child: Text(entry.type == MusicType.playlist
                    ? tr.playlistEmpty
                    : tr.noSongs),
              );
            }
            return ListView(children: [
              _PlayAll(player: widget.player, songs: songs, children: [
                OutlinedButton.icon(
                  onPressed: () => addToPlaylist(
                    context,
                    client,
                    [for (final s in songs) s.mediaId],
                  ),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(tr.addToPlaylist),
                ),
              ]),
              for (final (index, song) in songs.indexed)
                SongTile(
                  client: client,
                  song: song,
                  queue: songs,
                  player: widget.player,
                  onRemove: entry.editable ? () => _remove(index, song) : null,
                ),
            ]);
          },
        ),
      );
}
