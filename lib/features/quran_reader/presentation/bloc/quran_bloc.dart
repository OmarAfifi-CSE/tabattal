import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/quran_constants.dart';
import '../../../../core/constants/quran_metadata.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/download_state.dart';
import '../../domain/repositories/quran_repository.dart';
import 'quran_event.dart';
import 'quran_page_cache.dart';
import 'quran_state.dart';

class QuranBloc extends Bloc<QuranEvent, QuranState> {
  final QuranRepository repository;

  QuranLoaded? _lastLoadedState;
  int? _activeDownloadingResourceId;
  double? _activeDownloadProgress;
  int _downloadTafsirGeneration = 0;

  QuranBloc({required this.repository}) : super(QuranInitial()) {
    on<LoadSurah>(_onLoadSurah, transformer: restartable());
    on<LoadPage>(_onLoadPage, transformer: restartable());
    on<FetchTafsir>(_onFetchTafsir, transformer: restartable());
    on<FetchTranslation>(_onFetchTranslation, transformer: restartable());
    on<DownloadTafsir>(_onDownloadTafsir, transformer: restartable());
  }

  String _failureMessage(Failure f) {
    if (f is NetworkFailure) {
      return 'Network connection error. Please try again.';
    }
    if (f is ServerFailure) {
      return 'Failed to fetch content from the server. Please try again later.';
    }
    if (f is CacheFailure) {
      return 'Failed to load local data. Please try again.';
    }
    return 'An unexpected error occurred.';
  }

  Future<void> _onLoadSurah(LoadSurah event, Emitter<QuranState> emit) async {
    emit(QuranLoading());
    final startPage = QuranMetadata.getStartPageForSurah(event.surahId);
    final result = await repository.getLinesByPage(startPage);
    result.fold((f) => emit(QuranError(_failureMessage(f))), (lines) {
      _lastLoadedState = QuranLoaded(
        lines: lines,
        currentSurahId: event.surahId,
        currentPage: startPage,
      );
      emit(_lastLoadedState!);
    });
  }

  Future<void> _onLoadPage(LoadPage event, Emitter<QuranState> emit) async {
    // Serve from cache immediately — no loading state, no spinner.
    final cached = QuranPageCache.get(event.pageNumber);
    if (cached != null) {
      _lastLoadedState = cached;
      emit(cached);
      return;
    }

    emit(QuranLoading());
    final result = await repository.getLinesByPage(event.pageNumber);
    result.fold((f) => emit(QuranError(_failureMessage(f))), (lines) {
      _lastLoadedState = QuranLoaded(
        lines: lines,
        currentPage: event.pageNumber,
      );
      QuranPageCache.put(event.pageNumber, _lastLoadedState!);
      emit(_lastLoadedState!);
    });
  }

  Future<int> _resolveResourceId(
    int? eventResourceId,
    String? languageCode,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final lang = languageCode ?? 'ar';
    final isEn = lang == 'en';
    final defaultId = isEn ? 169 : 16;

    final int? localeSpecificId = prefs.getInt('tafsir_id_$lang');
    int savedId = localeSpecificId ?? prefs.getInt('tafsir_id') ?? defaultId;

    if (isEn) {
      if (localeSpecificId == null || ![169, 168, 817].contains(savedId)) {
        savedId = 169;
      }
    } else if (lang == 'id') {
      const allowedIdTafsirs = [16, 14, 91, 15, 90, 93, 94, 169, 168, 817];
      if (localeSpecificId == null || !allowedIdTafsirs.contains(savedId)) {
        savedId = 16;
      }
    } else {
      if (localeSpecificId == null || [169, 168, 817, 33].contains(savedId)) {
        savedId = 16;
      }
    }

    final int currentId = eventResourceId ?? savedId;
    if (currentId != prefs.getInt('tafsir_id')) {
      await prefs.setInt('tafsir_id', currentId);
    }
    await prefs.setInt('tafsir_id_$lang', currentId);
    return currentId;
  }

  Future<void> _handleTafsirMiss(
    String verseKey,
    int currentId,
    Emitter<QuranState> emit,
  ) async {
    final progressResult = await repository.getTafsirDownloadProgress(
      currentId,
    );
    final progress = progressResult.getOrNull() ?? 0.0;

    // Always try to fetch via API backward-lookup, regardless of progress.
    // The local DB may be missing grouped verses that require fetching a previous verse.
    await repository.downloadSingleVerseTafsir(currentId, verseKey);

    // Re-try local lookup — getTafsirForVerse uses backward search so it finds grouped tafsirs.
    final retry = await repository.getTafsir(verseKey, resourceId: currentId);

    retry.fold(
      (f) {
        if (progress < 1.0) {
          emit(TafsirPartialDownloadError(currentId, progress));
        } else {
          emit(const QuranOverlayError('Content temporarily unavailable'));
        }
      },
      (tafsir) {
        final isDownloading =
            _activeDownloadingResourceId != null || (progress < 1.0);
        final downloadingId =
            _activeDownloadingResourceId ?? (progress < 1.0 ? currentId : null);
        final downloadProgress = _activeDownloadingResourceId == currentId
            ? (_activeDownloadProgress ?? progress)
            : (progress < 1.0 ? progress : (_activeDownloadProgress ?? 0.0));

        emit(
          TafsirLoaded(
            tafsir,
            isDownloading: isDownloading,
            downloadProgress: downloadProgress,
            downloadingResourceId: downloadingId,
          ),
        );
        if (progress < 1.0 && _activeDownloadingResourceId != currentId) {
          add(DownloadTafsir(currentId));
        }
      },
    );
  }

  Future<void> _onFetchTafsir(
    FetchTafsir event,
    Emitter<QuranState> emit,
  ) async {
    emit(QuranOverlayLoading());
    final currentId = await _resolveResourceId(
      event.resourceId,
      event.languageCode,
    );
    final result = await repository.getTafsir(
      event.verseKey,
      resourceId: currentId,
    );

    await result.fold(
      (f) async => await _handleTafsirMiss(event.verseKey, currentId, emit),
      (tafsir) async {
        final progressResult = await repository.getTafsirDownloadProgress(
          currentId,
        );
        final progress = progressResult.getOrNull() ?? 0.0;
        final isDownloading =
            _activeDownloadingResourceId != null || (progress < 1.0);
        final downloadingId =
            _activeDownloadingResourceId ?? (progress < 1.0 ? currentId : null);
        final downloadProgress = _activeDownloadingResourceId == currentId
            ? (_activeDownloadProgress ?? progress)
            : (progress < 1.0 ? progress : (_activeDownloadProgress ?? 0.0));

        emit(
          TafsirLoaded(
            tafsir,
            isDownloading: isDownloading,
            downloadProgress: downloadProgress,
            downloadingResourceId: downloadingId,
          ),
        );
      },
    );
  }

  Future<void> _onDownloadTafsir(
    DownloadTafsir event,
    Emitter<QuranState> emit,
  ) async {
    final myGen = ++_downloadTafsirGeneration;
    final progressResult = await repository.getTafsirDownloadProgress(
      event.resourceId,
    );
    if (_downloadTafsirGeneration != myGen) return;
    final initialProgress = progressResult.getOrNull() ?? 0.0;

    if (initialProgress == 1.0) {
      _activeDownloadingResourceId = null;
      _activeDownloadProgress = null;
      emit(TafsirDownloaded(event.resourceId));
      return;
    }

    _activeDownloadingResourceId = event.resourceId;
    _activeDownloadProgress = initialProgress;

    // Emit initial progress to provide immediate UI feedback
    if (state is TafsirLoaded) {
      emit(
        TafsirLoaded(
          (state as TafsirLoaded).tafsir,
          isDownloading: true,
          downloadProgress: initialProgress,
          downloadingResourceId: event.resourceId,
        ),
      );
    } else if (state is! TranslationLoaded) {
      emit(TafsirDownloading(event.resourceId, initialProgress));
    }

    try {
      await emit.forEach<DownloadState>(
        repository.downloadTafsir(event.resourceId),
        onData: (downloadState) {
          switch (downloadState) {
            case Progressing(:final progress):
              if (_downloadTafsirGeneration == myGen) {
                _activeDownloadingResourceId = event.resourceId;
                _activeDownloadProgress = progress;
              }
              if (state is TranslationLoaded) {
                return state;
              }
              if (state is TafsirLoaded) {
                return TafsirLoaded(
                  (state as TafsirLoaded).tafsir,
                  isDownloading: true,
                  downloadProgress: progress,
                  downloadingResourceId: event.resourceId,
                );
              }
              return TafsirDownloading(event.resourceId, progress);
            case Completed():
              if (_downloadTafsirGeneration == myGen) {
                _activeDownloadingResourceId = null;
                _activeDownloadProgress = null;
              }
              if (state is TranslationLoaded) {
                return state;
              }
              if (state is TafsirLoaded) {
                return TafsirLoaded(
                  (state as TafsirLoaded).tafsir,
                  isDownloading: false,
                  downloadProgress: 1.0,
                  downloadingResourceId: null,
                );
              }
              return TafsirDownloaded(event.resourceId);
            case Failed(:final failure):
              if (_downloadTafsirGeneration == myGen) {
                _activeDownloadingResourceId = null;
                _activeDownloadProgress = null;
              }
              if (state is TranslationLoaded) {
                return state;
              }
              return TafsirDownloadError(
                _failureMessage(failure),
                event.resourceId,
              );
          }
        },
        onError: (error, stackTrace) {
          if (_downloadTafsirGeneration == myGen) {
            _activeDownloadingResourceId = null;
            _activeDownloadProgress = null;
          }
          if (state is TranslationLoaded) {
            return state;
          }
          return TafsirDownloadError('Unexpected Error', event.resourceId);
        },
      );
    } finally {
      if (_downloadTafsirGeneration == myGen) {
        _activeDownloadingResourceId = null;
        _activeDownloadProgress = null;
      }
    }
  }

  Future<void> _onFetchTranslation(
    FetchTranslation event,
    Emitter<QuranState> emit,
  ) async {
    emit(QuranOverlayLoading());
    int? resolvedId = event.resourceId;
    if (resolvedId == null && event.languageCode != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        resolvedId = prefs.getInt(
          '${QuranConstants.preferredTranslationIdKey}_${event.languageCode}',
        );
      } catch (_) {}
    }
    final effectiveResourceId =
        resolvedId ??
        (event.languageCode != null
            ? QuranConstants.defaultTranslationIdForLocale(event.languageCode!)
            : QuranConstants.defaultTranslationId);
    final result = await repository.getTranslation(
      event.verseKey,
      resourceId: effectiveResourceId,
    );
    result.fold(
      (f) => emit(const QuranOverlayError('Content temporarily unavailable')),
      (translation) => emit(TranslationLoaded(translation)),
    );
  }
}
