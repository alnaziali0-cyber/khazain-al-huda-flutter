import 'package:dio/dio.dart';

/// Low-volume, user-initiated Arabic book discovery through Open Library.
/// This endpoint supplies bibliographic metadata, not an entitlement to fetch,
/// bundle, cache or redistribute the underlying book text or scans.
class OpenLibraryRepository {
  OpenLibraryRepository({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://openlibrary.org',
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 18),
              headers: {
                'Accept': 'application/json',
                'User-Agent': _userAgent,
              },
              responseType: ResponseType.json,
            ));

  static const String _contact = String.fromEnvironment(
    'OPEN_LIBRARY_CONTACT',
    defaultValue: '',
  );
  static String get _userAgent => _contact.trim().isEmpty
      ? 'KhazainAlHuda/0.3'
      : 'KhazainAlHuda/0.3 ($_contact)';

  final Dio _dio;
  DateTime? _lastRequestAt;

  Future<OpenLibrarySearchResult> searchArabicBooks(String query) async {
    final term = query.trim();
    if (term.isEmpty) {
      throw ArgumentError.value(query, 'query', 'يجب إدخال كلمة للبحث.');
    }

    // Open Library requests are intentionally human-triggered and throttled.
    final now = DateTime.now();
    final previous = _lastRequestAt;
    if (previous != null) {
      final elapsed = now.difference(previous);
      if (elapsed < const Duration(seconds: 1)) {
        await Future<void>.delayed(const Duration(seconds: 1) - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();

    final response = await _dio.get<dynamic>(
      '/search.json',
      queryParameters: {
        'q': '$term language:ara',
        'fields': 'key,title,author_name,first_publish_year,language',
        'limit': 20,
      },
    );
    final payload = response.data;
    if (payload is! Map) {
      throw const FormatException('صيغة فهرس Open Library غير متوقعة.');
    }
    final rawDocs = payload['docs'];
    if (rawDocs is! List) {
      throw const FormatException('لم يتضمن رد الفهرس قائمة نتائج.');
    }
    final docs = rawDocs
        .whereType<Map>()
        .map((item) => OpenLibraryBook.fromJson(Map<String, dynamic>.from(item)))
        .where((book) => book.title.isNotEmpty && book.sourceUri != null)
        .toList(growable: false);
    final totalRaw = payload['numFound'] ?? payload['num_found'] ?? 0;
    final total = totalRaw is num ? totalRaw.toInt() : int.tryParse('$totalRaw') ?? 0;
    return OpenLibrarySearchResult(total: total, books: docs);
  }
}

class OpenLibrarySearchResult {
  const OpenLibrarySearchResult({required this.total, required this.books});

  final int total;
  final List<OpenLibraryBook> books;
}

class OpenLibraryBook {
  const OpenLibraryBook({
    required this.key,
    required this.title,
    required this.authors,
    required this.firstPublishYear,
    required this.languages,
  });

  final String key;
  final String title;
  final List<String> authors;
  final int? firstPublishYear;
  final List<String> languages;

  Uri? get sourceUri {
    if (!RegExp(r'^/(?:works|books)/OL[0-9]+[WM]$').hasMatch(key)) {
      return null;
    }
    return Uri.https('openlibrary.org', key);
  }

  factory OpenLibraryBook.fromJson(Map<String, dynamic> json) {
    List<String> strings(dynamic value) => value is List
        ? value.whereType<String>().where((item) => item.trim().isNotEmpty).toList()
        : const <String>[];
    final year = json['first_publish_year'];
    return OpenLibraryBook(
      key: (json['key'] ?? '').toString(),
      title: (json['title'] ?? '').toString().trim(),
      authors: strings(json['author_name']),
      firstPublishYear: year is num ? year.toInt() : int.tryParse('$year'),
      languages: strings(json['language']),
    );
  }

  String get authorLine => authors.isEmpty ? 'المؤلف غير محدد في الفهرس' : authors.take(3).join('، ');
  bool get hasArabicLanguageMetadata => languages.contains('ara');
}
