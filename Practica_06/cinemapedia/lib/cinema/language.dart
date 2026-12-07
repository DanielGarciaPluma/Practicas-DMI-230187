import 'package:flutter/material.dart';

const languages = {
  'es-MX': 'Español (México)',
  'en-US': 'English (US)',
  'de-DE': 'Deutsch',
  'zh-CN': '中文',
  'ar-EG': 'العربية',
};

const languageFlags = {
  'es-MX': '🇲🇽',
  'en-US': '🇺🇸',
  'de-DE': '🇩🇪',
  'zh-CN': '🇨🇳',
  'ar-EG': '🇪🇬',
};

final selectedLanguage = ValueNotifier<String>('es-MX');

const _words = <String, List<String>>{
  'home': ['Inicio', 'Home', 'Start', '首页', 'الرئيسية'],
  'browse': ['Explorar', 'Explore', 'Entdecken', '探索', 'استكشف'],
  'favorites': ['Favoritos', 'Favorites', 'Favoriten', '收藏', 'المفضلة'],
  'movies': ['Películas', 'Movies', 'Filme', '电影', 'أفلام'],
  'tv': ['Series', 'TV shows', 'Serien', '剧集', 'مسلسلات'],
  'language': ['Idioma', 'Language', 'Sprache', '语言', 'اللغة'],
  'search': ['Buscar títulos', 'Search titles', 'Titel suchen', '搜索', 'بحث'],
  'now': ['En cartelera', 'Now playing', 'Im Kino', '正在热映', 'يعرض الآن'],
  'airing': ['En emisión', 'On the air', 'Im Fernsehen', '正在播出', 'يعرض الآن'],
  'popular': ['Populares', 'Popular', 'Beliebt', '热门', 'الشائع'],
  'top': [
    'Mejor valoradas',
    'Top rated',
    'Bestbewertet',
    '高分',
    'الأعلى تقييماً',
  ],
  'upcoming': ['Próximamente', 'Upcoming', 'Demnächst', '即将上映', 'قريباً'],
  'cast': ['Reparto', 'Cast', 'Besetzung', '演员', 'الممثلون'],
  'similar': ['Similares', 'Similar', 'Ähnliches', '类似作品', 'مشابه'],
  'seasons': ['Temporadas', 'Seasons', 'Staffeln', '季', 'المواسم'],
  'episodes': ['episodios', 'episodes', 'Episoden', '集', 'حلقات'],
  'trailer': [
    'Ver tráiler',
    'Watch trailer',
    'Trailer ansehen',
    '观看预告',
    'شاهد الإعلان',
  ],
  'videos': ['Videos', 'Videos', 'Videos', '视频', 'فيديو'],
  'previous': ['Anterior', 'Previous', 'Zurück', '上一张', 'السابق'],
  'next': ['Siguiente', 'Next', 'Weiter', '下一张', 'التالي'],
  'empty': [
    'No hay resultados',
    'No results',
    'Keine Ergebnisse',
    '没有结果',
    'لا توجد نتائج',
  ],
  'error': [
    'No se pudo cargar',
    'Could not load',
    'Laden fehlgeschlagen',
    '加载失败',
    'تعذر التحميل',
  ],
  'retry': ['Reintentar', 'Retry', 'Erneut versuchen', '重试', 'إعادة المحاولة'],
  'more': ['Cargar más', 'Load more', 'Mehr laden', '加载更多', 'تحميل المزيد'],
  'about': ['Proyecto de', 'Project by', 'Projekt von', '项目作者', 'مشروع'],
  'synopsis': ['Sinopsis', 'Overview', 'Handlung', '简介', 'القصة'],
  'classification': [
    'Clasificación',
    'Certification',
    'Freigabe',
    '分级',
    'التصنيف',
  ],
  'unrated': ['Sin clasificar', 'Unrated', 'Keine Freigabe', '未分级', 'غير مصنف'],
};

String tr(String key, String language) {
  final index = languages.keys.toList().indexOf(language);
  return _words[key]![index < 0 ? 0 : index];
}
