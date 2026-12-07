import 'dart:async';

import 'package:cinemapedia/cinema/cinema_service.dart';
import 'package:cinemapedia/cinema/language.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeScreen extends StatefulWidget {
  static const name = 'home-screen';
  const HomeScreen({super.key, this.service});
  final CinemaService? service;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final CinemaService service;
  final storage = CinemaStorage();
  MediaKind kind = MediaKind.movie;
  int tab = 0;
  List<MediaItem> favorites = [];
  late Future<List<List<MediaItem>>> catalogue;
  bool languageChanged = false;

  String get language => selectedLanguage.value;
  String label(String key) => tr(key, language);
  List<String> get categories => kind == MediaKind.movie
      ? ['now_playing', 'popular', 'top_rated', 'upcoming']
      : ['on_the_air', 'popular', 'top_rated'];
  List<String> get categoryLabels => kind == MediaKind.movie
      ? ['now', 'popular', 'top', 'upcoming']
      : ['airing', 'popular', 'top'];

  @override
  void initState() {
    super.initState();
    service = widget.service ?? CinemaService();
    reload();
    loadFavorites();
    loadLanguage();
  }

  Future<void> loadLanguage() async {
    try {
      final saved = await storage.language();
      if (mounted &&
          !languageChanged &&
          saved != null &&
          languages.containsKey(saved) &&
          saved != language) {
        setState(() {
          selectedLanguage.value = saved;
          reload();
        });
      }
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  Future<void> changeLanguage(String language) async {
    if (language == this.language) return;
    languageChanged = true;
    setState(() {
      selectedLanguage.value = language;
      reload();
    });
    try {
      await storage.saveLanguage(language);
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  void reload() {
    catalogue = Future.wait(
      categories.map((c) => service.list(kind, c, language)),
    );
  }

  Future<void> loadFavorites() async {
    try {
      final items = await storage.favorites();
      if (mounted) setState(() => favorites = items);
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  void showError(Object error) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('${label('error')}: $error')));

  Future<void> toggle(MediaItem item) async {
    try {
      final items = await storage.toggle(item);
      if (mounted) setState(() => favorites = items);
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  Future<void> open(MediaItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailScreen(
          item: item,
          service: service,
          storage: storage,
          language: language,
        ),
      ),
    );
    await loadFavorites();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'CINEMAPEDIA',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5),
        ),
        actions: [
          IconButton(
            tooltip: label('search'),
            icon: const Icon(Icons.search),
            onPressed: () async {
              final item = await showSearch<MediaItem?>(
                context: context,
                delegate: CinemaSearch(service, kind, language),
              );
              if (item != null && mounted) await open(item);
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image(
                      image: AssetImage('assets/icon/cinemapedia.png'),
                      width: 64,
                      height: 64,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'CINEMAPEDIA',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text('Carlos Daniel Garcia Pluma\n230187'),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.movie_outlined),
                title: Text(label('movies')),
                selected: kind == MediaKind.movie,
                onTap: () {
                  setState(() {
                    kind = MediaKind.movie;
                    reload();
                  });
                  Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.tv),
                title: Text(label('tv')),
                selected: kind == MediaKind.tv,
                onTap: () {
                  setState(() {
                    kind = MediaKind.tv;
                    reload();
                  });
                  Navigator.pop(context);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(label('language')),
                subtitle: Text(
                  '${languageFlags[language]}  ${languages[language]}',
                ),
                onTap: () async {
                  final choice = await showModalBottomSheet<String>(
                    context: context,
                    builder: (_) => LanguagePicker(language: language),
                  );
                  if (choice != null && mounted && context.mounted) {
                    Navigator.pop(context);
                    await changeLanguage(choice);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      body: tab == 2
          ? MediaGrid(
              items: favorites.where((e) => e.kind == kind).toList(),
              onTap: open,
              language: language,
              service: service,
            )
          : tab == 1
          ? CategoryBrowser(
              key: ValueKey('${kind.name}-$language'),
              service: service,
              kind: kind,
              language: language,
              categories: categories,
              labels: categoryLabels,
              onTap: open,
            )
          : FutureBuilder<List<List<MediaItem>>>(
              key: ValueKey('${kind.name}-$language'),
              future: catalogue,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorPanel(
                    error: snapshot.error!,
                    language: language,
                    retry: () => setState(reload),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final groups = snapshot.data!;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Text(
                      kind == MediaKind.movie ? label('movies') : label('tv'),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    FeaturedCarousel(
                      key: ValueKey('${kind.name}-$language'),
                      items: groups.first,
                      language: language,
                      onTap: open,
                    ),
                    ...List.generate(
                      groups.length,
                      (index) => MediaRow(
                        title: label(categoryLabels[index]),
                        items: groups[index],
                        onTap: open,
                        language: language,
                        service: service,
                      ),
                    ),
                  ],
                );
              },
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            label: label('home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view),
            label: label('browse'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.favorite_outline),
            label: label('favorites'),
          ),
        ],
      ),
    );
  }
}

class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key, required this.language});
  final String language;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(tr('language', language)),
        ),
        ...languages.entries.map(
          (entry) => ListTile(
            leading: Icon(
              entry.key == language
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: Text('${languageFlags[entry.key]}  ${entry.value}'),
            selected: entry.key == language,
            onTap: () => Navigator.pop(context, entry.key),
          ),
        ),
      ],
    ),
  );
}

class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({
    super.key,
    required this.items,
    required this.language,
    required this.onTap,
  });
  final List<MediaItem> items;
  final String language;
  final ValueChanged<MediaItem> onTap;

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  final controller = PageController();
  Timer? timer;
  int page = 0;
  List<MediaItem> get items =>
      widget.items.where((item) => item.backdrop.isNotEmpty).take(6).toList();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (items.length > 1 && controller.hasClients) {
        goTo((page + 1) % items.length);
      }
    });
  }

  @override
  void didUpdateWidget(covariant FeaturedCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (page >= items.length) {
      page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && items.isNotEmpty && controller.hasClients) {
          controller.jumpToPage(0);
        }
      });
    }
  }

  void goTo(int index) {
    controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = items;
    if (slides.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: Stack(
            children: [
              PageView.builder(
                controller: controller,
                itemCount: slides.length,
                onPageChanged: (value) => setState(() => page = value),
                itemBuilder: (_, index) => InkWell(
                  onTap: () => widget.onTap(slides[index]),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          'https://image.tmdb.org/t/p/w780${slides[index].backdrop}',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: Color(0xFF292C34),
                            child: Icon(Icons.broken_image_outlined),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black87],
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: 18,
                          end: 18,
                          bottom: 14,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    color: Colors.amber,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    slides[index].rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                slides[index].title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (slides[index].originalTitle.isNotEmpty)
                                Text(
                                  slides[index].originalTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (slides.length > 1) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: CarouselArrow(
                    label: tr('previous', widget.language),
                    icon: Icons.chevron_left,
                    onTap: () =>
                        goTo((page - 1 + slides.length) % slides.length),
                    onDoubleTap: () => goTo(0),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: CarouselArrow(
                    label: tr('next', widget.language),
                    icon: Icons.chevron_right,
                    onTap: () => goTo((page + 1) % slides.length),
                    onDoubleTap: () => goTo(slides.length - 1),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (slides.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                slides.length,
                (index) => Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index == page
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class CarouselArrow extends StatelessWidget {
  const CarouselArrow({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    required this.onDoubleTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap, onDoubleTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: Colors.white),
        ),
      ),
    ),
  );
}

class Poster extends StatelessWidget {
  const Poster({super.key, required this.item});
  final MediaItem item;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: item.poster.isEmpty
        ? const ColoredBox(
            color: Color(0xFF292C34),
            child: Center(child: Icon(Icons.movie_outlined, size: 42)),
          )
        : Image.network(
            'https://image.tmdb.org/t/p/w342${item.poster}',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFF292C34),
              child: Icon(Icons.broken_image_outlined),
            ),
          ),
  );
}

class MediaRow extends StatelessWidget {
  const MediaRow({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
    required this.service,
    required this.language,
  });
  final String title;
  final List<MediaItem> items;
  final ValueChanged<MediaItem> onTap;
  final CinemaService service;
  final String language;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 300,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, index) {
              final item = items[index];
              return SizedBox(
                width: 130,
                child: MediaCard(
                  item: item,
                  language: language,
                  service: service,
                  onTap: () => onTap(item),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class MediaGrid extends StatelessWidget {
  const MediaGrid({
    super.key,
    required this.items,
    required this.onTap,
    required this.language,
    required this.service,
  });
  final List<MediaItem> items;
  final ValueChanged<MediaItem> onTap;
  final String language;
  final CinemaService service;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Center(child: Text(tr('empty', language)));
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisExtent: 305,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) => MediaCard(
        item: items[index],
        language: language,
        service: service,
        onTap: () => onTap(items[index]),
      ),
    );
  }
}

class MediaCard extends StatefulWidget {
  const MediaCard({
    super.key,
    required this.item,
    required this.language,
    required this.service,
    required this.onTap,
  });
  final MediaItem item;
  final String language;
  final CinemaService service;
  final VoidCallback onTap;

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  late Future<MediaCardInfo> info;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant MediaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id ||
        oldWidget.item.kind != widget.item.kind ||
        oldWidget.language != widget.language ||
        oldWidget.service != widget.service) {
      load();
    }
  }

  void load() => info = widget.service.cardInfo(widget.item, widget.language);

  @override
  Widget build(BuildContext context) => FutureBuilder<MediaCardInfo>(
    key: ValueKey(
      '${widget.item.kind.name}-${widget.item.id}-${widget.language}',
    ),
    future: info,
    builder: (context, snapshot) {
      final title = snapshot.data?.title ?? widget.item.title;
      final original =
          snapshot.data?.originalTitle ?? widget.item.originalTitle;
      return InkWell(
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: Poster(item: widget.item),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(Icons.star, color: Colors.amber, size: 16),
                const SizedBox(width: 3),
                Text(widget.item.rating.toStringAsFixed(1)),
                const SizedBox(width: 6),
                Expanded(
                  child: snapshot.hasError
                      ? InkWell(
                          onTap: () => setState(load),
                          child: Tooltip(
                            message:
                                '${tr('error', widget.language)}: ${snapshot.error}',
                            child: Text(
                              tr('retry', widget.language),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                      : Text(
                          snapshot.connectionState != ConnectionState.done
                              ? '…'
                              : snapshot.data!.certification.isEmpty
                              ? tr('unrated', widget.language)
                              : snapshot.data!.certification,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                ),
              ],
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              original.isEmpty ? '—' : original,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    },
  );
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({
    super.key,
    required this.error,
    required this.language,
    required this.retry,
  });
  final Object error;
  final String language;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${tr('error', language)}\n$error', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: retry, child: Text(tr('retry', language))),
        ],
      ),
    ),
  );
}

class CategoryBrowser extends StatefulWidget {
  const CategoryBrowser({
    super.key,
    required this.service,
    required this.kind,
    required this.language,
    required this.categories,
    required this.labels,
    required this.onTap,
  });
  final CinemaService service;
  final MediaKind kind;
  final String language;
  final List<String> categories, labels;
  final ValueChanged<MediaItem> onTap;
  @override
  State<CategoryBrowser> createState() => _CategoryBrowserState();
}

class _CategoryBrowserState extends State<CategoryBrowser> {
  int category = 0, page = 1;
  late Future<List<MediaItem>> results;
  List<MediaItem> items = [];
  @override
  void initState() {
    super.initState();
    load(reset: true);
  }

  void load({bool reset = false}) {
    if (reset) {
      page = 1;
      items = [];
    }
    results = widget.service.list(
      widget.kind,
      widget.categories[category],
      widget.language,
      page: page,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: List.generate(
            widget.categories.length,
            (i) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(tr(widget.labels[i], widget.language)),
                selected: i == category,
                onSelected: (_) => setState(() {
                  category = i;
                  load(reset: true);
                }),
              ),
            ),
          ),
        ),
      ),
      Expanded(
        child: FutureBuilder<List<MediaItem>>(
          key: ValueKey(
            '${widget.kind.name}-${widget.language}-$category-$page',
          ),
          future: results,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorPanel(
                error: snapshot.error!,
                language: widget.language,
                retry: () => setState(load),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = [...items, ...snapshot.data!];
            return Column(
              children: [
                Expanded(
                  child: MediaGrid(
                    items: all,
                    onTap: widget.onTap,
                    language: widget.language,
                    service: widget.service,
                  ),
                ),
                if (snapshot.data!.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      items = all;
                      page++;
                      load();
                    }),
                    child: Text(tr('more', widget.language)),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

class CinemaSearch extends SearchDelegate<MediaItem?> {
  CinemaSearch(this.service, this.kind, this.language);
  final CinemaService service;
  final MediaKind kind;
  final String language;
  @override
  String? get searchFieldLabel => tr('search', language);
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const BackButtonIcon(),
  );
  @override
  Widget buildResults(BuildContext context) => _results();
  @override
  Widget buildSuggestions(BuildContext context) => _results();
  Widget _results() {
    if (query.trim().isEmpty) {
      return Center(child: Text(tr('search', language)));
    }
    return SearchResults(
      key: ValueKey('${kind.name}-$language-${query.trim()}'),
      service: service,
      kind: kind,
      language: language,
      query: query.trim(),
      onTap: (context, item) => close(context, item),
    );
  }
}

class SearchResults extends StatefulWidget {
  const SearchResults({
    super.key,
    required this.service,
    required this.kind,
    required this.language,
    required this.query,
    required this.onTap,
  });
  final CinemaService service;
  final MediaKind kind;
  final String language, query;
  final void Function(BuildContext, MediaItem) onTap;

  @override
  State<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<SearchResults> {
  late Future<List<MediaItem>> results;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    results = widget.service.list(
      widget.kind,
      '',
      widget.language,
      query: widget.query,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: results,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorPanel(
            error: snapshot.error!,
            language: widget.language,
            retry: () => setState(load),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return MediaGrid(
          items: snapshot.data!,
          language: widget.language,
          service: widget.service,
          onTap: (item) => widget.onTap(context, item),
        );
      },
    );
  }
}

class DetailScreen extends StatefulWidget {
  const DetailScreen({
    super.key,
    required this.item,
    required this.service,
    required this.storage,
    required this.language,
  });
  final MediaItem item;
  final CinemaService service;
  final CinemaStorage storage;
  final String language;
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<Map<String, dynamic>> details;
  bool favorite = false;
  String label(String key) => tr(key, widget.language);
  @override
  void initState() {
    super.initState();
    details = widget.service.details(widget.item, widget.language);
    loadFavorite();
  }

  Future<void> loadFavorite() async {
    try {
      final list = await widget.storage.favorites();
      if (mounted) {
        setState(
          () => favorite = list.any(
            (e) => e.id == widget.item.id && e.kind == widget.item.kind,
          ),
        );
      }
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  void showError(Object error) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('${label('error')}: $error')));
  Future<void> toggle() async {
    try {
      await widget.storage.toggle(widget.item);
      await loadFavorite();
    } catch (error) {
      if (mounted) showError(error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.item.title),
      actions: [
        IconButton(
          onPressed: toggle,
          icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
        ),
      ],
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: details,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorPanel(
            error: snapshot.error!,
            language: widget.language,
            retry: () => setState(
              () => details = widget.service.details(
                widget.item,
                widget.language,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        final item = MediaItem.fromJson(data, widget.item.kind);
        final credits =
            ((data['credits'] as Map<String, dynamic>?)?['cast']
                as List<dynamic>?) ??
            [];
        final videos =
            ((data['videos'] as Map<String, dynamic>?)?['results']
                as List<dynamic>?) ??
            [];
        final trailers = videos.whereType<Map<String, dynamic>>().where(
          (v) =>
              v['site'] == 'YouTube' &&
              v['type'] == 'Trailer' &&
              v['key'] is String,
        );
        final similar =
            (((data['similar'] as Map<String, dynamic>?)?['results']
                        as List<dynamic>?) ??
                    [])
                .cast<Map<String, dynamic>>()
                .map((e) => MediaItem.fromJson(e, item.kind))
                .toList();
        final genres = ((data['genres'] as List<dynamic>?) ?? [])
            .cast<Map<String, dynamic>>()
            .map((e) => (e['name'] as String?) ?? '')
            .where((name) => name.isNotEmpty);
        final rating = mediaCertification(data, item.kind, widget.language);
        final seasons = (data['seasons'] as List<dynamic>?) ?? [];
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 115, height: 174, child: Poster(item: item)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '★ ${item.rating.toStringAsFixed(1)}  •  ${item.date}',
                      ),
                      if (rating.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('${label('classification')}: $rating'),
                        ),
                      if (item.kind == MediaKind.tv)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${data['number_of_seasons'] ?? 0} ${label('seasons')} · ${data['number_of_episodes'] ?? 0} ${label('episodes')}',
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        item.overview.isEmpty ? label('empty') : item.overview,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (genres.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: genres
                      .map((genre) => Chip(label: Text(genre)))
                      .toList(),
                ),
              ),
            if (credits.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                label('cast'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              CastRow(
                actors: credits.cast<Map<String, dynamic>>().take(10).toList(),
              ),
            ],
            if (trailers.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                label('videos'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text((trailers.first['name'] as String?) ?? label('trailer')),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final uri = Uri.https('www.youtube.com', '/watch', {
                    'v': trailers.first['key'] as String,
                  });
                  try {
                    if (!await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    )) {
                      throw StateError('No se pudo abrir $uri');
                    }
                  } catch (error) {
                    if (context.mounted) showError(error);
                  }
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          'https://img.youtube.com/vi/${trailers.first['key']}/hqdefault.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const ColoredBox(color: Color(0xFF292C34)),
                        ),
                        const Center(
                          child: Icon(
                            Icons.play_circle_fill,
                            color: Colors.white,
                            size: 64,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (item.kind == MediaKind.tv && seasons.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                label('seasons'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              ...seasons.cast<Map<String, dynamic>>().map(
                (season) => SeasonTile(
                  season: season,
                  showId: item.id,
                  service: widget.service,
                  language: widget.language,
                ),
              ),
            ],
            if (similar.isNotEmpty)
              MediaRow(
                title: label('similar'),
                items: similar,
                language: widget.language,
                service: widget.service,
                onTap: (next) => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => DetailScreen(
                      item: next,
                      service: widget.service,
                      storage: widget.storage,
                      language: widget.language,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class CastRow extends StatelessWidget {
  const CastRow({super.key, required this.actors});
  final List<Map<String, dynamic>> actors;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 218,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: actors.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (_, index) {
        final actor = actors[index];
        final path = actor['profile_path'] as String?;
        final name = (actor['name'] as String?) ?? '';
        final character = (actor['character'] as String?) ?? '';
        return SizedBox(
          width: 110,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 110,
                height: 150,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: path == null || path.isEmpty
                      ? const ColoredBox(
                          color: Color(0xFF292C34),
                          child: Icon(Icons.person_outline, size: 42),
                        )
                      : Image.network(
                          'https://image.tmdb.org/t/p/w185$path',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: Color(0xFF292C34),
                            child: Icon(Icons.person_outline, size: 42),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (character.isNotEmpty)
                Text(character, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        );
      },
    ),
  );
}

class SeasonTile extends StatefulWidget {
  const SeasonTile({
    super.key,
    required this.season,
    required this.showId,
    required this.service,
    required this.language,
  });
  final Map<String, dynamic> season;
  final int showId;
  final CinemaService service;
  final String language;
  @override
  State<SeasonTile> createState() => _SeasonTileState();
}

class _SeasonTileState extends State<SeasonTile> {
  Future<Map<String, dynamic>>? episodes;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text((widget.season['name'] as String?) ?? ''),
    subtitle: Text(
      '${widget.season['episode_count'] ?? 0} ${tr('episodes', widget.language)}',
    ),
    onExpansionChanged: (expanded) {
      if (expanded && episodes == null) {
        setState(
          () => episodes = widget.service.get(
            '/tv/${widget.showId}/season/${widget.season['season_number']}',
            widget.language,
          ),
        );
      }
    },
    children: [
      if (episodes != null)
        FutureBuilder<Map<String, dynamic>>(
          future: episodes,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorPanel(
                error: snapshot.error!,
                language: widget.language,
                retry: () => setState(() {
                  episodes = widget.service.get(
                    '/tv/${widget.showId}/season/${widget.season['season_number']}',
                    widget.language,
                  );
                }),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              );
            }
            final list = (snapshot.data!['episodes'] as List<dynamic>?) ?? [];
            if (list.isEmpty) return Text(tr('empty', widget.language));
            return Column(
              children: list
                  .cast<Map<String, dynamic>>()
                  .map(
                    (episode) => ListTile(
                      title: Text(
                        '${episode['episode_number']}. ${episode['name'] ?? ''}',
                      ),
                      subtitle: Text(
                        (episode['overview'] as String?) ?? '',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
    ],
  );
}
