import 'package:flutter_test/flutter_test.dart';
import 'package:tabattal/core/network/tafsir_download_service.dart';
import 'package:tabattal/features/quran_reader/data/datasources/quran_local_data_source.dart';
import 'package:tabattal/features/quran_reader/data/datasources/quran_remote_data_source.dart';

class _SlowFakeLocalDS extends Fake implements QuranLocalDataSource {
  @override
  Future<Set<int>> getDownloadedChapters(int resourceId) async => {};

  @override
  Future<double> getTafsirDownloadProgress(int resourceId) async => 0.0;

  @override
  Future<void> insertTafsirs(List<Map<String, dynamic>> rows) async {}

  @override
  Future<void> markChapterCompleted(int resourceId, int chapterId) async {}

  @override
  Future<void> markTafsirAsCompleted(int resourceId) async {}
}

class _CountingFakeRemoteDS extends Fake implements QuranRemoteDataSource {
  int requests = 0;

  @override
  Future<Map<String, dynamic>> getTafsirByChapter(
    int resourceId,
    int chapterId, {
    int page = 1,
    int perPage = 50,
  }) async {
    requests++;
    await Future.delayed(const Duration(milliseconds: 40));
    return {
      'tafsirs': [
        {'verse_key': '$chapterId:1', 'text': 'sample'},
      ],
      'pagination': {'next_page': null},
    };
  }
}

void main() {
  test('TafsirDownloadService stops fetching further chapters when subscription is cancelled', () async {
    final remote = _CountingFakeRemoteDS();
    final service = TafsirDownloadService(
      localDataSource: _SlowFakeLocalDS(),
      remoteDataSource: remote,
    );

    final sub = service.downloadTafsir(16).listen((_) {});
    await Future.delayed(const Duration(milliseconds: 70));
    await sub.cancel();

    final countAtCancel = remote.requests;
    await Future.delayed(const Duration(milliseconds: 250));

    expect(remote.requests, lessThanOrEqualTo(countAtCancel + 2));
    expect(remote.requests, lessThan(20));
  });
}
