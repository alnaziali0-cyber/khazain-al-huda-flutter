import 'package:flutter_test/flutter_test.dart';
import 'package:khazain_al_huda/core/open_library_repository.dart';

void main() {
  group('Open Library metadata parsing', () {
    test('parses Arabic bibliographic metadata and constructs a safe work URL', () {
      final book = OpenLibraryBook.fromJson({
        'key': '/works/OL123456W',
        'title': 'رواية عربية تجريبية',
        'author_name': ['كاتب تجريبي'],
        'first_publish_year': 1950,
        'language': ['ara'],
      });

      expect(book.title, 'رواية عربية تجريبية');
      expect(book.authorLine, 'كاتب تجريبي');
      expect(book.firstPublishYear, 1950);
      expect(book.hasArabicLanguageMetadata, isTrue);
      expect(book.sourceUri?.toString(), 'https://openlibrary.org/works/OL123456W');
    });

    test('rejects external paths and malformed work identifiers', () {
      final book = OpenLibraryBook.fromJson({
        'key': 'https://example.com/book',
        'title': 'عنوان غير موثوق',
      });
      expect(book.sourceUri, isNull);
    });
  });
}
