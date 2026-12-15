import 'package:equatable/equatable.dart';

abstract class QuranEvent extends Equatable {
  const QuranEvent();

  @override
  List<Object> get props => [];
}

class LoadSurah extends QuranEvent {
  final int surahId;

  const LoadSurah(this.surahId);

  @override
  List<Object> get props => [surahId];
}

class LoadPage extends QuranEvent {
  final int pageNumber;

  const LoadPage(this.pageNumber);

  @override
  List<Object> get props => [pageNumber];
}

class FetchTafsir extends QuranEvent {
  final String verseKey;
  final int? resourceId;
  final String? languageCode;

  const FetchTafsir(this.verseKey, {this.resourceId, this.languageCode});

  @override
  List<Object> get props => [verseKey, resourceId ?? 16, languageCode ?? ''];
}

class FetchTranslation extends QuranEvent {
  final String verseKey;
  final int? resourceId;
  final String? languageCode;

  const FetchTranslation(this.verseKey, {this.resourceId, this.languageCode});

  @override
  List<Object> get props => [verseKey, resourceId ?? 0, languageCode ?? ''];
}

class DownloadTafsir extends QuranEvent {
  final int resourceId;

  const DownloadTafsir(this.resourceId);

  @override
  List<Object> get props => [resourceId];
}
