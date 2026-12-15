import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player_win/video_player_win_plugin.dart';

import 'core/bloc/locale/locale_cubit.dart';
import 'core/bloc/volume/app_volume_cubit.dart';
import 'core/di/injection.dart';
import 'core/network/audio_download_manager.dart';
import 'core/services/audio_preferences_service.dart';
import 'core/services/desktop_window_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/responsive_layout.dart';
import 'core/widgets/desktop_title_bar.dart';
import 'features/quran_audio/presentation/bloc/audio_bloc.dart';
import 'features/quran_bookmarks/presentation/bloc/bookmark_bloc.dart';
import 'features/quran_bookmarks/presentation/bloc/bookmark_event.dart';
import 'features/quran_hifz/presentation/bloc/hifz_bloc.dart';
import 'features/quran_reader/data/datasources/quran_local_data_source.dart';
import 'features/quran_reader/domain/repositories/quran_repository.dart';
import 'features/quran_reader/presentation/bloc/quran_bloc.dart';
import 'features/quran_reader/presentation/screens/desktop/quran_desktop_screen.dart';
import 'features/quran_reader/presentation/screens/mobile/quran_mobile_screen.dart';
import 'features/quran_reader/presentation/screens/tablet/quran_tablet_screen.dart';
import 'features/quran_reader/presentation/screens/web/quran_web_screen.dart';
import 'features/settings/presentation/bloc/settings_bloc.dart';
import 'features/settings/presentation/bloc/settings_state.dart';
import 'l10n/app_localizations.dart';

// ---------------------------------------------------------------------------
// Main entrypoint
// ---------------------------------------------------------------------------

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && Platform.isWindows) {
    WindowsVideoPlayer.registerWith();
  }

  // Silence all debug logging in release mode for security and performance
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  SystemChrome.setSystemUIOverlayStyle(systemUiOverlayStyle);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isNotEmpty) {
    final view = views.first;
    final dpr = view.devicePixelRatio;
    if (dpr > 0 && !view.physicalSize.isEmpty) {
      final logicalShortestSide = view.physicalSize.shortestSide / dpr;
      if (logicalShortestSide < 600) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    }
  }

  // Desktop Window Manager configuration (Windows, macOS, Linux)
  DesktopWindowService.configureInitialWindow();

  final container = await configureDependencies();

  runApp(TabattalApp(container: container));
}

class TabattalApp extends StatelessWidget {
  const TabattalApp({super.key, required this.container});

  final DependencyContainer container;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<QuranRepository>.value(
          value: container.quranRepository,
        ),
        RepositoryProvider<QuranLocalDataSource>.value(
          value: container.localDataSource,
        ),
        RepositoryProvider<AudioPreferencesService>.value(
          value: container.audioPrefs,
        ),
        RepositoryProvider(create: (_) => AudioDownloadManager()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<QuranBloc>(
            create: (_) => QuranBloc(repository: container.quranRepository),
          ),
          BlocProvider<AudioBloc>(
            create: (context) => AudioBloc(
              container.audioHandler,
              context.read<AudioDownloadManager>(),
              context.read<AudioPreferencesService>(),
            ),
          ),
          BlocProvider<BookmarkBloc>(
            create: (_) =>
                BookmarkBloc(repository: container.bookmarkRepository)
                  ..add(LoadBookmarks()),
          ),
          BlocProvider<LocaleCubit>(
            create: (_) => LocaleCubit(container.audioPrefs),
          ),
          BlocProvider<SettingsBloc>(
            create: (_) => SettingsBloc(prefs: container.sharedPreferences),
          ),
          BlocProvider<HifzBloc>(create: (_) => HifzBloc()),
          BlocProvider<AppVolumeCubit>(
            create: (context) {
              final cubit = AppVolumeCubit(
                audioPrefs: context.read<AudioPreferencesService>(),
              );
              cubit.registerPlayer(container.audioHandler.player);
              return cubit;
            },
          ),
        ],
        child: BlocBuilder<SettingsBloc, SettingsState>(
          builder: (context, settingsState) {
            // Update static AppColors immediately so appTheme() uses the correct seed color
            AppColors.isDarkMode = settingsState.themeMode == ThemeMode.dark;
            AppColors.currentMushafTheme = settingsState.effectiveMushafTheme;

            return BlocBuilder<LocaleCubit, Locale>(
              builder: (context, locale) {
                final themeMode = settingsState.themeMode;
                final isDesktop = DesktopWindowService.isDesktop;

                return ResponsiveLayout(
                  // Web: adapts designSize dynamically based on viewport orientation
                  webBody: LayoutBuilder(
                    builder: (context, constraints) {
                      final isLandscape =
                          constraints.maxWidth > constraints.maxHeight;
                      final isTwoPage =
                          isLandscape && constraints.maxWidth >= 1000;
                      final isMobile =
                          !isLandscape && constraints.maxWidth < 500;
                      final effectiveDesignSize = isMobile
                          ? const Size(412, 917)
                          : isTwoPage
                          ? const Size(1536, 864)
                          : const Size(1000, 864);

                      return ScreenUtilInit(
                        designSize: effectiveDesignSize,
                        minTextAdapt: true,
                        splitScreenMode: false,
                        child: _buildMaterialApp(
                          locale: locale,
                          themeMode: themeMode,
                          showDesktopTitleBar: false,
                          home: const QuranWebScreen(),
                        ),
                      );
                    },
                  ),
                  desktopBody: LayoutBuilder(
                    builder: (context, constraints) {
                      final isLandscape =
                          constraints.maxWidth > constraints.maxHeight;
                      final isTwoPage =
                          isLandscape && constraints.maxWidth >= 1000;

                      return ScreenUtilInit(
                        designSize: isTwoPage
                            ? const Size(1536, 864)
                            : const Size(1000, 864),
                        minTextAdapt: true,
                        splitScreenMode: false,
                        child: _buildMaterialApp(
                          locale: locale,
                          themeMode: themeMode,
                          showDesktopTitleBar: true,
                          home: const QuranDesktopScreen(),
                        ),
                      );
                    },
                  ),
                  tabletBody: LayoutBuilder(
                    builder: (context, constraints) {
                      final isLandscape =
                          constraints.maxWidth > constraints.maxHeight;

                      return ScreenUtilInit(
                        designSize: isLandscape
                            ? const Size(1280, 800)
                            : const Size(800, 1280),
                        minTextAdapt: true,
                        splitScreenMode: false,
                        child: _buildMaterialApp(
                          locale: locale,
                          themeMode: themeMode,
                          showDesktopTitleBar: isDesktop,
                          home: const QuranTabletScreen(),
                        ),
                      );
                    },
                  ),
                  // Mobile: calibrated against OnePlus 13R (412×917 dp).
                  mobileBody: ScreenUtilInit(
                    designSize: const Size(412, 917),
                    minTextAdapt: true,
                    splitScreenMode: true,
                    child: _buildMaterialApp(
                      locale: locale,
                      themeMode: themeMode,
                      showDesktopTitleBar: isDesktop,
                      home: const QuranMobileScreen(),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  MaterialApp _buildMaterialApp({
    required Locale locale,
    required ThemeMode themeMode,
    required bool showDesktopTitleBar,
    required Widget home,
  }) {
    return MaterialApp(
      title: 'Tabattal - تبتل',
      debugShowCheckedModeBanner: false,
      locale: locale,
      scrollBehavior: const AppScrollBehavior(),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: appTheme(),
      darkTheme: appThemeDark(),
      themeMode: themeMode,
      builder: showDesktopTitleBar
          ? _desktopTitleBarBuilder
          : appDirectionalityBuilder,
      home: home,
    );
  }

  static Widget _desktopTitleBarBuilder(BuildContext context, Widget? child) {
    final directedChild = appDirectionalityBuilder(context, child);
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          const DesktopTitleBar(),
          Expanded(child: directedChild),
        ],
      ),
    );
  }
}
