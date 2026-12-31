// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

enum JellyfinSort {
  name('Titre', 'SortName', 'Ascending'),
  added('Ajoutés récemment', 'DateCreated,SortName', 'Descending,Ascending'),
  released(
    'Sortis récemment',
    'ProductionYear,PremiereDate,SortName',
    'Descending,Descending,Ascending',
  ),
  rating('Mieux notés', 'CommunityRating,SortName', 'Descending,Ascending');

  const JellyfinSort(this.label, this.fields, this.order);
  final String label;
  final String fields;
  final String order;
}

enum JellyfinStatus {
  unplayed('Non vus', 'IsUnplayed'),
  resumable('En cours', 'IsResumable'),
  played('Déjà vus', 'IsPlayed');

  const JellyfinStatus(this.label, this.filter);
  final String label;
  final String filter;
}

enum JellyfinType {
  movie('Films', 'Movie'),
  series('Séries', 'Series'),
  episode('Épisodes', 'Episode'),
  album('Albums', 'MusicAlbum'),
  song('Titres', 'Audio');

  const JellyfinType(this.label, this.value);
  final String label;
  final String value;
}

/// Filtres d'une bibliothèque ou d'une recherche.
class JellyfinFilter {
  const JellyfinFilter({
    this.type,
    this.genre,
    this.decade,
    this.status,
    this.favorite = false,
    this.sort = JellyfinSort.name,
  });

  final JellyfinType? type;
  final String? genre;

  /// Première année : 1990 pour les années 90.
  final int? decade;
  final JellyfinStatus? status;
  final bool favorite;
  final JellyfinSort sort;

  /// Vrai si au moins un filtre réduit la liste.
  bool get isActive =>
      type != null ||
      genre != null ||
      decade != null ||
      status != null ||
      favorite;

  /// Des fonctions, pour distinguer « inchangé » de « remis à null ».
  JellyfinFilter copyWith({
    JellyfinType? Function()? type,
    String? Function()? genre,
    int? Function()? decade,
    JellyfinStatus? Function()? status,
    bool? favorite,
    JellyfinSort? sort,
  }) =>
      JellyfinFilter(
        type: type == null ? this.type : type(),
        genre: genre == null ? this.genre : genre(),
        decade: decade == null ? this.decade : decade(),
        status: status == null ? this.status : status(),
        favorite: favorite ?? this.favorite,
        sort: sort ?? this.sort,
      );

  Map<String, String> toQuery() {
    final filters = [
      if (status != null) status!.filter,
      if (favorite) 'IsFavorite',
    ];
    return {
      if (genre != null) 'genres': genre!,
      if (decade != null)
        'years': [for (var y = decade!; y < decade! + 10; y++) y].join(','),
      if (filters.isNotEmpty) 'filters': filters.join(','),
      'sortBy': sort.fields,
      'sortOrder': sort.order,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is JellyfinFilter &&
      other.type == type &&
      other.genre == genre &&
      other.decade == decade &&
      other.status == status &&
      other.favorite == favorite &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(type, genre, decade, status, favorite, sort);
}
