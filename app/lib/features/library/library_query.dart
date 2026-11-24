import '../../data/models.dart';

/// Whether [book] matches a library search. An empty query matches everything.
bool bookMatchesQuery(Book book, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return book.title.toLowerCase().contains(q) ||
      book.author.toLowerCase().contains(q);
}

/// The book most recently opened, or null when nothing on the shelf has been read.
///
/// [books] may be in any order; the latest [Book.lastReadAt] wins.
Book? continueReading(Iterable<Book> books) {
  Book? best;
  for (final book in books) {
    final at = book.lastReadAt;
    if (at == null) continue;
    final bestAt = best?.lastReadAt;
    if (bestAt == null || at.isAfter(bestAt)) best = book;
  }
  return best;
}

/// Orders for the library grid.
enum LibrarySort {
  recent('Recently read'),
  added('Recently added'),
  title('Title'),
  author('Author'),
  progress('Progress');

  const LibrarySort(this.label);
  final String label;

  static LibrarySort parse(String? v) =>
      values.firstWhere((s) => s.name == v, orElse: () => recent);
}

/// [books] in [sort] order. Ties keep the most recently added first.
List<Book> sortBooks(Iterable<Book> books, LibrarySort sort) {
  int newest(Book a, Book b) {
    final c = b.createdAt.compareTo(a.createdAt);
    return c != 0 ? c : b.id.compareTo(a.id);
  }

  int text(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

  final out = List.of(books);
  out.sort((a, b) {
    final c = switch (sort) {
      // Books never opened count from when they were added, as on the server.
      LibrarySort.recent => (b.lastReadAt ?? b.createdAt).compareTo(
        a.lastReadAt ?? a.createdAt,
      ),
      LibrarySort.added => 0,
      LibrarySort.title => text(a.title, b.title),
      // Books without an author go last.
      LibrarySort.author =>
        a.author.isEmpty != b.author.isEmpty
            ? (a.author.isEmpty ? 1 : -1)
            : text(a.author, b.author),
      LibrarySort.progress => b.progress.compareTo(a.progress),
    };
    return c != 0 ? c : newest(a, b);
  });
  return out;
}

/// Which file formats the library grid shows.
enum FormatFilter {
  all('All'),
  pdf('PDF'),
  word('Word');

  const FormatFilter(this.label);
  final String label;

  bool matches(Book book) => switch (this) {
    FormatFilter.all => true,
    FormatFilter.pdf => !book.isText,
    FormatFilter.word => book.isText,
  };
}
