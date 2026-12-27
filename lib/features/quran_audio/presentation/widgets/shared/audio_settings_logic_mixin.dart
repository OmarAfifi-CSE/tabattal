import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/quran_metadata.dart';
import '../../../../../core/constants/reciter_catalog.dart';
import '../../../../../core/network/audio_download_manager.dart';
import '../../../../../core/utils/verse_ref.dart';
import '../../../domain/entities/ayah_repeat_range.dart';
import '../../bloc/audio_bloc.dart';
import '../../bloc/audio_event.dart';
import '../../bloc/audio_state.dart';

/// Shared state & apply logic for `AudioSettingsSheet` across Mobile, Tablet,
/// Desktop, and Web. Platform widgets keep their own responsive UI layout.
mixin AudioSettingsLogicMixin<T extends StatefulWidget> on State<T> {
  int? get initialVerseId;

  static const List<int> continuousRepeatOptions = [0, 2, 3, -1];
  static const List<int> rangeRepeatOptions = [1, 2, 3, 5, 10, -1];
  static const List<int> rangePerAyahRepeatOptions = [0, 2, 3, 5];

  late String selectedCategory;
  late String selectedReciter;
  late int selectedRepeatCount;
  late bool playOnce;

  late int targetSurah;
  late int totalAyahsInSurah;
  late bool isRangeMode;
  late int rangeStartAyah;
  late int rangeEndAyah;
  late int rangeRepeatCount;
  late int rangePerAyahRepeat;

  List<String> get recitersForCategory =>
      AudioDownloadManager.reciterCategories[selectedCategory]!.keys.toList();

  bool get selectedReciterSupportsTiming {
    final reciterPath = ReciterCatalog.getReciterPath(
      selectedCategory,
      selectedReciter,
    );
    return ReciterCatalog.hasTimingForSurah(reciterPath, targetSurah);
  }

  void initAudioSettingsState() {
    final bloc = context.read<AudioBloc>();
    selectedRepeatCount = bloc.currentRepeatCount;
    playOnce = bloc.playOnce;
    if (!continuousRepeatOptions.contains(selectedRepeatCount)) {
      selectedRepeatCount = 0;
    }

    selectedCategory = bloc.currentCategory;
    selectedReciter = bloc.currentReciter;

    targetSurah = initialVerseId != null
        ? VerseRef.fromId(initialVerseId!).surah
        : (bloc.currentPlayingSurah ?? 1);
    totalAyahsInSurah = QuranMetadata.surahLengthOf(targetSurah);

    final initialAyah =
        (initialVerseId != null
                ? VerseRef.fromId(initialVerseId!).ayah
                : (bloc.currentPlayingAyah ?? 1))
            .clamp(1, totalAyahsInSurah);

    final existingRange = bloc.activeRepeatRange;
    if (existingRange != null &&
        existingRange.surahNumber == targetSurah &&
        selectedReciterSupportsTiming) {
      isRangeMode = true;
      rangeStartAyah = existingRange.startAyah.clamp(1, totalAyahsInSurah);
      rangeEndAyah = existingRange.endAyah.clamp(
        rangeStartAyah,
        totalAyahsInSurah,
      );
      rangeRepeatCount = rangeRepeatOptions.contains(existingRange.repeatCount)
          ? existingRange.repeatCount
          : 3;
      rangePerAyahRepeat =
          rangePerAyahRepeatOptions.contains(bloc.rangePerAyahRepeatCount)
          ? bloc.rangePerAyahRepeatCount
          : 0;
    } else {
      isRangeMode = false;
      rangeStartAyah = initialAyah;
      rangeEndAyah = math.min(initialAyah + 4, totalAyahsInSurah);
      rangeRepeatCount = 3;
      rangePerAyahRepeat = 0;
    }
  }

  void onCategoryChanged(String newCat) {
    setState(() {
      selectedCategory = newCat;
      final reciters = AudioDownloadManager.reciterCategories[newCat]!.keys
          .toList();
      selectedReciter = reciters.first;
      if (!selectedReciterSupportsTiming) {
        isRangeMode = false;
      }
    });
  }

  void onReciterChanged(String newReciter) {
    setState(() {
      selectedReciter = newReciter;
      if (!selectedReciterSupportsTiming) {
        isRangeMode = false;
      }
    });
  }

  void onRepeatModeChanged(bool useRangeMode) {
    if (useRangeMode && !selectedReciterSupportsTiming) return;
    setState(() => isRangeMode = useRangeMode);
  }

  void onContinuousRepeatChanged(int repeatCount) {
    setState(() => selectedRepeatCount = repeatCount);
    context.read<AudioBloc>().add(ChangeRepeatCount(repeatCount));
  }

  void onPlayOnceChanged(bool value) {
    setState(() => playOnce = value);
    context.read<AudioBloc>().add(ChangePlayOnce(value));
  }

  void onRangeStartAyahChanged(int newStart) {
    setState(() {
      rangeStartAyah = newStart.clamp(1, totalAyahsInSurah);
      if (rangeEndAyah < rangeStartAyah) {
        rangeEndAyah = rangeStartAyah;
      }
    });
  }

  void onRangeEndAyahChanged(int newEnd) {
    setState(() {
      rangeEndAyah = newEnd.clamp(rangeStartAyah, totalAyahsInSurah);
    });
  }

  void onRangeRepeatCountChanged(int count) {
    setState(() => rangeRepeatCount = count);
  }

  void onRangePerAyahRepeatChanged(int count) {
    setState(() => rangePerAyahRepeat = count);
  }

  void applyAndPlay() {
    final bloc = context.read<AudioBloc>();
    final prevCategory = bloc.currentCategory;
    final prevReciter = bloc.currentReciter;
    final reciterChanged =
        prevCategory != selectedCategory || prevReciter != selectedReciter;

    if (isRangeMode && selectedReciterSupportsTiming) {
      bloc.add(
        ChangeReciter(
          selectedCategory,
          selectedReciter,
          restartPlayback: false,
        ),
      );
      final shouldStart =
          initialVerseId != null ||
          (reciterChanged &&
              (bloc.state is AudioPlaying ||
                  bloc.state is AudioPaused ||
                  bloc.state is AudioLoading));
      bloc.add(
        SetAyahRepeatRange(
          range: AyahRepeatRange(
            surahNumber: targetSurah,
            startAyah: rangeStartAyah,
            endAyah: rangeEndAyah,
            repeatCount: rangeRepeatCount,
          ),
          perAyahRepeatCount: rangePerAyahRepeat,
          startPlayback: shouldStart,
        ),
      );
    } else {
      if (bloc.activeRepeatRange != null) {
        bloc.add(const ClearAyahRepeatRange());
      }
      if (initialVerseId != null) {
        bloc.add(
          ChangeReciter(
            selectedCategory,
            selectedReciter,
            restartPlayback: false,
          ),
        );
        bloc.add(PlayVerse('', initialVerseId!));
      } else {
        bloc.add(
          ChangeReciter(
            selectedCategory,
            selectedReciter,
            restartPlayback: true,
          ),
        );
      }
    }
    Navigator.pop(context);
  }
}
