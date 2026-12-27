import 'package:equatable/equatable.dart';

class BookmarkState extends Equatable {
  final List<String> bookmarkedVerseKeys;
  final Set<String>? _bookmarkedKeySet;

  const BookmarkState({this.bookmarkedVerseKeys = const []})
    : _bookmarkedKeySet = null;

  const BookmarkState._(this.bookmarkedVerseKeys, this._bookmarkedKeySet);

  factory BookmarkState.fromList(List<String> keys) => BookmarkState._(
    List<String>.unmodifiable(keys),
    Set<String>.unmodifiable(keys),
  );

  bool isBookmarked(String verseKey) =>
      _bookmarkedKeySet?.contains(verseKey) ??
      bookmarkedVerseKeys.contains(verseKey);

  @override
  List<Object> get props => [bookmarkedVerseKeys];
}
