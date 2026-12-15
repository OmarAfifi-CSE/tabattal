import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/error/either.dart';
import 'package:tabattal/core/error/failures.dart';
import 'package:tabattal/features/quran_reader/data/models/tafsir_model.dart';
import 'package:tabattal/features/quran_reader/data/models/translation_model.dart';
import 'package:tabattal/features/quran_reader/data/models/verse_model.dart';
import 'package:tabattal/features/quran_reader/domain/entities/download_state.dart';
import 'package:tabattal/features/quran_reader/domain/repositories/quran_repository.dart';
import 'package:tabattal/features/quran_reader/presentation/bloc/quran_bloc.dart';
import 'package:tabattal/features/quran_reader/presentation/bloc/quran_event.dart';
import 'package:tabattal/features/quran_reader/presentation/bloc/quran_state.dart';

class _FakeQuranRepo extends Fake implements QuranRepository {
  final List<StreamController<DownloadState>> controllers = [];
  int? lastRequestedPage;

  @override
  Future<Either<Failure, double>> getTafsirDownloadProgress(
    int resourceId,
  ) async => const Right(0.25);

  @override
  Stream<DownloadState> downloadTafsir(int resourceId) {
    final c = StreamController<DownloadState>();
    controllers.add(c);
    return c.stream;
  }

  @override
  Future<Either<Failure, TafsirModel>> getTafsir(
    String verseKey, {
    int resourceId = 16,
  }) async => Right(TafsirModel(id: 1, tafsirId: resourceId, text: 'sample'));

  @override
  Future<Either<Failure, TranslationModel>> getTranslation(
    String verseKey, {
    int resourceId = 20,
  }) async =>
      Right(TranslationModel(resourceId: resourceId, text: 'In the name of Allah'));

  @override
  Future<Either<Failure, List<LineData>>> getLinesByPage(int pageNumber) async {
    lastRequestedPage = pageNumber;
    return const Right([]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Restarting DownloadTafsir for the same resource keeps active tracking intact when superseded handler cleans up', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = _FakeQuranRepo();
    final bloc = QuranBloc(repository: repo);
    addTearDown(() async {
      for (final c in repo.controllers) {
        if (!c.isClosed) await c.close();
      }
      await bloc.close();
    });

    // Start first download for resource 16 and stream progress 0.4
    bloc.add(const DownloadTafsir(16));
    await Future.delayed(const Duration(milliseconds: 20));
    expect(repo.controllers, hasLength(1));
    repo.controllers[0].add(const Progressing(0.4));
    await pumpEventQueue();

    // Re-dispatch DownloadTafsir(16) -> restartable() cancels first, starts second
    bloc.add(const DownloadTafsir(16));
    await Future.delayed(const Duration(milliseconds: 20));
    expect(repo.controllers, hasLength(2));
    repo.controllers[1].add(const Progressing(0.6));
    await pumpEventQueue();

    // Now trigger FetchTafsir: if the first handler's finally wrongly cleared
    // _activeDownloadingResourceId, TafsirLoaded would fall back to progress 0.25.
    bloc.add(const FetchTafsir('1:1', resourceId: 16));
    await Future.delayed(const Duration(milliseconds: 30));

    expect(bloc.state, isA<TafsirLoaded>());
    final loaded = bloc.state as TafsirLoaded;
    expect(loaded.isDownloading, isTrue);
    expect(loaded.downloadingResourceId, 16);
    expect(loaded.downloadProgress, 0.6);
  });

  test(
    'DownloadTafsir preserves active TranslationLoaded state instead of clobbering it',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _FakeQuranRepo();
      final bloc = QuranBloc(repository: repo);
      addTearDown(() async {
        for (final c in repo.controllers) {
          if (!c.isClosed) await c.close();
        }
        await bloc.close();
      });

      bloc.add(const FetchTranslation('1:1'));
      await Future.delayed(const Duration(milliseconds: 30));
      expect(bloc.state, isA<TranslationLoaded>());

      bloc.add(const DownloadTafsir(14));
      await Future.delayed(const Duration(milliseconds: 20));
      repo.controllers.first.add(const Progressing(0.5));
      await pumpEventQueue();

      expect(bloc.state, isA<TranslationLoaded>());
    },
  );

  test(
    'LoadSurah maps surahId to its actual Mushaf start page via QuranMetadata',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _FakeQuranRepo();
      final bloc = QuranBloc(repository: repo);
      addTearDown(bloc.close);

      bloc.add(const LoadSurah(112));
      await Future.delayed(const Duration(milliseconds: 30));

      expect(repo.lastRequestedPage, 604);
      expect(bloc.state, isA<QuranLoaded>());
      expect((bloc.state as QuranLoaded).currentPage, 604);
    },
  );
}
