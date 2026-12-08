# Cinemapedia

Práctica 06 de Carlos Daniel Garcia Pluma — matrícula 230187.

Aplicación Flutter para explorar películas y series de TMDB. Incluye categorías,
búsqueda, información y reparto, clasificación cuando está disponible, tráilers,
temporadas y episodios, y favoritos almacenados en el dispositivo. El idioma
del catálogo y de los controles puede cambiarse desde el menú.
Las tarjetas muestran el título localizado, el título original, la puntuación
y la clasificación de la región seleccionada cuando TMDB la proporciona.
En el carrusel, un toque en las flechas cambia de elemento y dos toques llevan
al principio o al final.

## Ejecución

1. Instala Flutter y ejecuta `flutter pub get`.
2. Crea un archivo `.env` en esta carpeta con tu propia clave de TMDB:

   ```text
   THE_MOVIEDB_KEY=tu_clave_de_tmdb
   ```

3. Ejecuta `flutter run`. Para analizar y probar, usa `flutter analyze` y
   `flutter test`.

El archivo `.env` no debe subirse al repositorio. La clave incluida en una
aplicación cliente puede ser extraída; utiliza una clave adecuada para pruebas
y revisa las condiciones de uso de TMDB. Se necesita conexión a internet.

Este producto utiliza la API de TMDB, pero no está respaldado ni certificado
por TMDB.
