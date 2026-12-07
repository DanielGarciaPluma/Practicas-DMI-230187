import 'dart:async';

import 'package:cinemapedia/cinema/cinema_service.dart';
import 'package:cinemapedia/cinema/language.dart';
import 'package:cinemapedia/presentation/screens/movies/home_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> mediaJson(int id, {String? title, String? name}) => {
  'id': id,
  'title': ?title,
  'name': ?name,
  'poster_path': null,
  'vote_average': 7.5,
};

void main() {
  setUp(() {
    dotenv.loadFromString(envString: 'THE_MOVIEDB_KEY=test-key');
    SharedPreferences.setMockInitialValues({});
    selectedLanguage.value = 'es-MX';
  });

  test('requests the selected media category and page', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          expect(options.path, '/tv/popular');
          expect(options.queryParameters['page'], 2);
          expect(options.queryParameters['language'], 'de-DE');
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'results': [mediaJson(42, name: 'Serie')],
              },
            ),
          );
        },
      ),
    );
    final items = await CinemaService(
      dio: dio,
    ).list(MediaKind.tv, 'popular', 'de-DE', page: 2);
    expect(items.single.title, 'Serie');
    expect(items.single.kind, MediaKind.tv);
    expect(items.single.poster, isEmpty);
  });

  test(
    'favorites persist and distinguish movies from shows with the same id',
    () async {
      final storage = CinemaStorage();
      final movie = MediaItem.fromJson(
        mediaJson(1, title: 'Movie'),
        MediaKind.movie,
      );
      final show = MediaItem.fromJson(mediaJson(1, name: 'Show'), MediaKind.tv);
      await storage.toggle(movie);
      await storage.toggle(show);
      expect(await storage.favorites(), hasLength(2));
      await storage.toggle(movie);
      final saved = await storage.favorites();
      expect(saved.single.kind, MediaKind.tv);
      expect(saved.single.title, 'Show');
    },
  );

  test('language is saved between reads', () async {
    final storage = CinemaStorage();
    await storage.saveLanguage('ar-EG');
    expect(await CinemaStorage().language(), 'ar-EG');
  });

  test(
    'card details use the correct region and cache by media and language',
    () async {
      var requests = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests++;
            final isMovie = options.path.startsWith('/movie/');
            expect(
              options.queryParameters['append_to_response'],
              isMovie ? 'release_dates' : 'content_ratings',
            );
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'id': 42,
                  if (isMovie) 'title': 'Traducida' else 'name': 'Traducida',
                  if (isMovie)
                    'original_title': 'Original'
                  else
                    'original_name': 'Original',
                  if (isMovie)
                    'release_dates': {
                      'results': [
                        {
                          'iso_3166_1': 'MX',
                          'release_dates': [
                            {'certification': 'B'},
                          ],
                        },
                      ],
                    }
                  else
                    'content_ratings': {
                      'results': [
                        {'iso_3166_1': 'US', 'rating': 'TV-14'},
                      ],
                    },
                },
              ),
            );
          },
        ),
      );
      final service = CinemaService(dio: dio);
      final movie = MediaItem.fromJson(
        mediaJson(42, title: 'Vieja'),
        MediaKind.movie,
      );
      final show = MediaItem.fromJson(
        mediaJson(42, name: 'Serie'),
        MediaKind.tv,
      );
      final info = await service.cardInfo(movie, 'es-MX');
      expect(info.title, 'Traducida');
      expect(info.originalTitle, 'Original');
      expect(info.certification, 'B');
      await service.cardInfo(movie, 'es-MX');
      expect((await service.cardInfo(show, 'en-US')).certification, 'TV-14');
      expect((await service.cardInfo(movie, 'en-US')).certification, isEmpty);
      expect(requests, 3);
    },
  );

  testWidgets('media card displays rating titles and classification', (
    tester,
  ) async {
    final item = MediaItem.fromJson({
      ...mediaJson(4, title: 'Película'),
      'original_title': 'Original title',
    }, MediaKind.movie);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 160,
            height: 300,
            child: MediaCard(
              item: item,
              language: 'es-MX',
              service: CardService(),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Película traducida'), findsOneWidget);
    expect(find.text('Original title'), findsOneWidget);
    expect(find.text('7.5'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  test('failed card lookup can be retried', () async {
    var requests = 0;
    final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          if (requests == 1) {
            handler.reject(DioException(requestOptions: options));
          } else {
            handler.resolve(
              Response(
                requestOptions: options,
                data: mediaJson(4, title: 'Título'),
              ),
            );
          }
        },
      ),
    );
    final service = CinemaService(dio: dio);
    final item = MediaItem.fromJson(
      mediaJson(4, title: 'Título'),
      MediaKind.movie,
    );
    await expectLater(
      service.cardInfo(item, 'es-MX'),
      throwsA(isA<DioException>()),
    );
    expect((await service.cardInfo(item, 'es-MX')).title, 'Título');
    expect(requests, 2);
  });

  test('missing API key produces an explicit error', () async {
    dotenv.loadFromString(envString: 'OTHER=value');
    expect(
      CinemaService().list(MediaKind.movie, 'popular', 'es-MX'),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('empty favorites show a message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaGrid(
            items: const [],
            onTap: (_) {},
            language: 'es-MX',
            service: CinemaService(),
          ),
        ),
      ),
    );
    expect(find.text('No hay resultados'), findsOneWidget);
  });

  testWidgets('search can retry after an error', (tester) async {
    final service = RetryService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchResults(
            service: service,
            kind: MediaKind.movie,
            language: 'es-MX',
            query: 'cine',
            onTap: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('No hay resultados'), findsOneWidget);
    expect(service.calls, 2);
  });

  testWidgets('carousel advances and opens the selected item', (tester) async {
    final first = MediaItem.fromJson({
      ...mediaJson(1, title: 'Primera'),
      'backdrop_path': '/first.jpg',
      'original_title': 'First',
    }, MediaKind.movie);
    final second = MediaItem.fromJson({
      ...mediaJson(2, title: 'Segunda'),
      'backdrop_path': '/second.jpg',
      'original_title': 'Second',
    }, MediaKind.movie);
    MediaItem? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FeaturedCarousel(
            items: [first, second],
            language: 'es-MX',
            onTap: (item) => opened = item,
          ),
        ),
      ),
    );
    expect(find.text('Primera'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('7.5'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.tap(find.byTooltip('Siguiente'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    await tester.tap(find.text('Segunda'));
    expect(opened?.id, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'carousel arrows move one step or jump to their end on double tap',
    (tester) async {
      final items = List.generate(
        4,
        (index) => MediaItem.fromJson({
          ...mediaJson(index, title: 'Título $index'),
          'backdrop_path': '/$index.jpg',
        }, MediaKind.movie),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeaturedCarousel(
              items: items,
              language: 'es-MX',
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Título 1'), findsOneWidget);
      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byTooltip('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Título 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byTooltip('Anterior'));
      await tester.pumpAndSettle();
      expect(find.text('Título 0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('language picker displays flags and returns the selection', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await showModalBottomSheet<String>(
                  context: context,
                  builder: (_) => const LanguagePicker(language: 'es-MX'),
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('🇲🇽'), findsOneWidget);
    await tester.tap(find.textContaining('🇩🇪'));
    await tester.pumpAndSettle();
    expect(selected, 'de-DE');
  });

  testWidgets('cast shows names and a placeholder for missing photos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CastRow(
            actors: [
              {'name': 'Actor', 'character': 'Personaje', 'profile_path': null},
            ],
          ),
        ),
      ),
    );
    expect(find.text('Actor'), findsOneWidget);
    expect(find.text('Personaje'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
  });

  testWidgets('switching media does not reuse the previous catalogue', (
    tester,
  ) async {
    final service = SwitchingService();
    await tester.pumpWidget(MaterialApp(home: HomeScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Series').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Explorar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CategoryBrowser), findsOneWidget);
    await tester.tap(find.text('Favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('No hay resultados'), findsOneWidget);
    await tester.tap(find.text('Inicio'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    service.shows.complete([]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'language selection updates the screen and reloads the catalogue',
    (tester) async {
      final service = SwitchingService();
      await tester.pumpWidget(MaterialApp(home: HomeScreen(service: service)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Idioma'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('🇺🇸'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Favorites'), findsOneWidget);
      expect(service.requests, contains('movie:en-US'));
      expect(find.byType(Drawer), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('category switch hides old results while new category loads', (
    tester,
  ) async {
    final service = CategoryService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoryBrowser(
            service: service,
            kind: MediaKind.movie,
            language: 'es-MX',
            categories: const ['now_playing', 'popular'],
            labels: const ['now', 'popular'],
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Primera'), findsOneWidget);
    await tester.tap(find.text('Populares'));
    await tester.pump();
    expect(find.text('Primera'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    service.popular.complete([
      MediaItem.fromJson(mediaJson(2, title: 'Segunda'), MediaKind.movie),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
  });
}

class SwitchingService extends CinemaService {
  final shows = Completer<List<MediaItem>>();
  final requests = <String>[];
  @override
  Future<List<MediaItem>> list(
    MediaKind kind,
    String category,
    String language, {
    int page = 1,
    String? query,
  }) {
    requests.add('${kind.name}:$language');
    return kind == MediaKind.movie ? Future.value([]) : shows.future;
  }
}

class CategoryService extends CinemaService {
  final popular = Completer<List<MediaItem>>();
  @override
  Future<MediaCardInfo> cardInfo(MediaItem item, String language) async =>
      MediaCardInfo(
        title: item.title,
        originalTitle: item.originalTitle,
        certification: '',
      );
  @override
  Future<List<MediaItem>> list(
    MediaKind kind,
    String category,
    String language, {
    int page = 1,
    String? query,
  }) {
    if (category == 'popular') return popular.future;
    return Future.value([
      MediaItem.fromJson(mediaJson(1, title: 'Primera'), kind),
    ]);
  }
}

class CardService extends CinemaService {
  @override
  Future<MediaCardInfo> cardInfo(MediaItem item, String language) async =>
      MediaCardInfo(
        title: 'Película traducida',
        originalTitle: item.originalTitle,
        certification: 'B',
      );
}

class RetryService extends CinemaService {
  int calls = 0;

  @override
  Future<List<MediaItem>> list(
    MediaKind kind,
    String category,
    String language, {
    int page = 1,
    String? query,
  }) async {
    calls++;
    if (calls == 1) throw StateError('offline');
    return [];
  }
}
