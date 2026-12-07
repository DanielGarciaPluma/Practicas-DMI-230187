import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum MediaKind { movie, tv }

class MediaItem {
  const MediaItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.originalTitle,
    required this.poster,
    required this.backdrop,
    required this.overview,
    required this.rating,
    required this.date,
  });

  final int id;
  final MediaKind kind;
  final String title, originalTitle, poster, backdrop, overview, date;
  final double rating;

  factory MediaItem.fromJson(Map<String, dynamic> json, MediaKind kind) =>
      MediaItem(
        id: json['id'] as int,
        kind: kind,
        title: (json['title'] ?? json['name'] ?? '') as String,
        originalTitle:
            (json['original_title'] ?? json['original_name'] ?? '') as String,
        poster: (json['poster_path'] ?? '') as String,
        backdrop: (json['backdrop_path'] ?? '') as String,
        overview: (json['overview'] ?? '') as String,
        rating: (json['vote_average'] as num?)?.toDouble() ?? 0,
        date: (json['release_date'] ?? json['first_air_date'] ?? '') as String,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'original_title': originalTitle,
    'poster_path': poster,
    'backdrop_path': backdrop,
    'overview': overview,
    'vote_average': rating,
    'release_date': date,
    'kind': kind.name,
  };
}

class CinemaService {
  CinemaService({Dio? dio})
    : dio = dio ?? Dio(BaseOptions(baseUrl: 'https://api.themoviedb.org/3'));

  final Dio dio;
  final Map<String, Future<MediaCardInfo>> _cardCache = {};

  Future<MediaCardInfo> cardInfo(MediaItem item, String language) {
    final key = '${item.kind.name}:${item.id}:$language';
    return _cardCache.putIfAbsent(key, () async {
      try {
        final endpoint = item.kind == MediaKind.movie
            ? 'release_dates'
            : 'content_ratings';
        final data = await get(
          '/${item.kind.name}/${item.id}',
          language,
          parameters: {'append_to_response': endpoint},
        );
        final localized = MediaItem.fromJson(data, item.kind);
        return MediaCardInfo(
          title: localized.title.isEmpty ? item.title : localized.title,
          originalTitle: localized.originalTitle.isEmpty
              ? item.originalTitle
              : localized.originalTitle,
          certification: mediaCertification(data, item.kind, language),
        );
      } catch (_) {
        _cardCache.remove(key);
        rethrow;
      }
    });
  }

  Future<Map<String, dynamic>> get(
    String path,
    String language, {
    Map<String, dynamic> parameters = const {},
  }) async {
    final key = dotenv.env['THE_MOVIEDB_KEY']?.trim() ?? '';
    if (key.isEmpty || key == 'tu_clave_de_tmdb') {
      throw StateError('Configura THE_MOVIEDB_KEY en el archivo .env');
    }
    final response = await dio.get<Map<String, dynamic>>(
      path,
      queryParameters: {'api_key': key, 'language': language, ...parameters},
    );
    if (response.data == null) {
      throw StateError('TMDB devolvió una respuesta vacía');
    }
    return response.data!;
  }

  Future<List<MediaItem>> list(
    MediaKind kind,
    String category,
    String language, {
    int page = 1,
    String? query,
  }) async {
    final path = query == null
        ? '/${kind.name}/$category'
        : '/search/${kind.name}';
    final parameters = <String, dynamic>{'page': page};
    if (query != null) parameters['query'] = query;
    final data = await get(path, language, parameters: parameters);
    return (data['results'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map((item) => MediaItem.fromJson(item, kind))
        .toList();
  }

  Future<Map<String, dynamic>> details(MediaItem item, String language) => get(
    '/${item.kind.name}/${item.id}',
    language,
    parameters: {
      'append_to_response':
          'credits,videos,similar,release_dates,content_ratings',
    },
  );
}

class MediaCardInfo {
  const MediaCardInfo({
    required this.title,
    required this.originalTitle,
    required this.certification,
  });
  final String title, originalTitle, certification;
}

String mediaCertification(
  Map<String, dynamic> data,
  MediaKind kind,
  String language,
) {
  final region = language.split('-').last;
  final container = kind == MediaKind.movie
      ? data['release_dates']
      : data['content_ratings'];
  final results =
      ((container as Map<String, dynamic>?)?['results'] as List<dynamic>?) ??
      [];
  for (final entry in results.cast<Map<String, dynamic>>()) {
    if (entry['iso_3166_1'] != region) continue;
    if (kind == MediaKind.tv) return (entry['rating'] as String?) ?? '';
    final releases = (entry['release_dates'] as List<dynamic>?) ?? [];
    for (final release in releases.cast<Map<String, dynamic>>()) {
      final value = release['certification'] as String? ?? '';
      if (value.isNotEmpty) return value;
    }
  }
  return '';
}

class CinemaStorage {
  Future<String?> language() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('cinema_language');
  }

  Future<void> saveLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('cinema_language', language)) {
      throw StateError('No se pudo guardar el idioma');
    }
  }

  Future<List<MediaItem>> favorites() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('cinema_favorites') ?? [];
    return saved.map((entry) {
      final json = jsonDecode(entry) as Map<String, dynamic>;
      return MediaItem.fromJson(
        json,
        MediaKind.values.byName(json['kind'] as String),
      );
    }).toList();
  }

  Future<List<MediaItem>> toggle(MediaItem item) async {
    final items = await favorites();
    final index = items.indexWhere(
      (e) => e.id == item.id && e.kind == item.kind,
    );
    if (index >= 0) {
      items.removeAt(index);
    } else {
      items.add(item);
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList(
      'cinema_favorites',
      items.map((item) => jsonEncode(item.toJson())).toList(),
    )) {
      throw StateError('No se pudieron guardar los favoritos');
    }
    return items;
  }
}
