import 'dart:async';

import '../../features/quran_reader/data/datasources/quran_local_data_source.dart';
import '../../features/quran_reader/data/datasources/quran_remote_data_source.dart';
import '../../features/quran_reader/domain/entities/download_state.dart';
import '../constants/quran_constants.dart';
import '../error/failures.dart';

class TafsirDownloadService {
  final QuranLocalDataSource localDataSource;
  final QuranRemoteDataSource remoteDataSource;

  TafsirDownloadService({
    required this.localDataSource,
    required this.remoteDataSource,
  });

  Stream<DownloadState> downloadTafsir(int resourceId) {
    bool isCancelled = false;
    bool hasError = false;
    late final StreamController<DownloadState> controller;
    controller = StreamController<DownloadState>(
      onCancel: () {
        isCancelled = true;
      },
    );

    Future<int> startChapterForResume() async {
      // Resume from the FIRST missing chapter — never from MAX. Starting from
      // MAX would permanently skip every chapter below a high outlier (e.g.
      // viewing chapter 100 first would skip 1–97 forever).
      final downloaded = await localDataSource.getDownloadedChapters(
        resourceId,
      );
      for (int c = 1; c <= QuranConstants.totalSurahs; c++) {
        if (!downloaded.contains(c)) return c;
      }
      return QuranConstants.totalSurahs + 1;
    }

    Future<void> emitProgress() async {
      if (isCancelled || hasError || controller.isClosed) return;
      // Coverage-based progress (distinct chapters present), consistent with
      // getTafsirDownloadProgress — never MAX-based.
      final progress = await localDataSource.getTafsirDownloadProgress(
        resourceId,
      );
      if (!controller.isClosed && !hasError && !isCancelled) {
        controller.add(Progressing(progress));
      }
    }

    Future<void> downloadChapterWithRetry(int chapter) async {
      int page = 1;
      bool hasNext = true;

      while (hasNext) {
        if (hasError || isCancelled) return;

        int retries = 0;
        Map<String, dynamic>? response;

        while (retries <= QuranConstants.tafsirMaxRetries) {
          if (hasError || isCancelled) return;
          try {
            response = await remoteDataSource.getTafsirByChapter(
              resourceId,
              chapter,
              page: page,
              perPage: QuranConstants.tafsirPerPage,
            );
            break;
          } catch (e) {
            retries++;
            if (isCancelled) return;
            if (retries > QuranConstants.tafsirMaxRetries) {
              throw Failure.fromException(e);
            }
            await Future.delayed(Duration(seconds: retries * 2));
          }
        }

        if (hasError || isCancelled || response == null) return;

        final List tafsirs = response['tafsirs'] ?? [];
        if (tafsirs.isNotEmpty) {
          final rows = tafsirs
              .map(
                (t) => <String, dynamic>{
                  'verse_key': t['verse_key'],
                  'resource_id': resourceId,
                  'text': t['text'],
                },
              )
              .toList();

          await localDataSource.insertTafsirs(rows);
        }

        final pagination = response['pagination'];
        hasNext = pagination != null && pagination['next_page'] != null;
        page++;
      }

      if (!hasError && !isCancelled) {
        await localDataSource.markChapterCompleted(resourceId, chapter);
        await emitProgress();
      }
    }

    Future<void> runWorker(int workerId, int safeStartChapter) async {
      for (
        int i = workerId;
        i <= QuranConstants.totalSurahs;
        i += QuranConstants.tafsirDownloadConcurrency
      ) {
        if (hasError || isCancelled) return;
        if (i < safeStartChapter) continue;

        try {
          await downloadChapterWithRetry(i);
        } catch (e) {
          if (!hasError && !isCancelled) {
            hasError = true;
            if (!controller.isClosed) {
              controller.add(Failed(Failure.fromException(e)));
              controller.close();
            }
          }
          return;
        }
      }
    }

    () async {
      try {
        final safeStartChapter = await startChapterForResume();
        if (isCancelled) return;
        await emitProgress();

        final workers = List.generate(
          QuranConstants.tafsirDownloadConcurrency,
          (index) => runWorker(index + 1, safeStartChapter),
        );

        await Future.wait(workers);

        if (!hasError && !isCancelled && !controller.isClosed) {
          await localDataSource.markTafsirAsCompleted(resourceId);
          if (!controller.isClosed && !isCancelled) {
            controller.add(const Progressing(1.0));
            controller.add(const Completed());
            controller.close();
          }
        }
      } catch (e) {
        if (!hasError && !isCancelled && !controller.isClosed) {
          hasError = true;
          controller.add(Failed(Failure.fromException(e)));
          controller.close();
        }
      }
    }();

    return controller.stream;
  }
}
