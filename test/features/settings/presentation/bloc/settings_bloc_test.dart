import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tabattal/core/theme/mushaf_theme.dart';
import 'package:tabattal/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:tabattal/features/settings/presentation/bloc/settings_event.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'SettingsBloc awaits async preference writes before finishing handlers',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final bloc = SettingsBloc(prefs: prefs);

      bloc.add(const ToggleThemeMode(ThemeMode.dark));
      bloc.add(ChangeMushafTheme(MushafTheme.iceBlue.id));
      bloc.add(const ChangeScrollDirection(Axis.vertical));

      await pumpEventQueue();
      await bloc.close();

      expect(bloc.state.themeMode, ThemeMode.dark);
      expect(bloc.state.mushafTheme.id, MushafTheme.iceBlue.id);
      expect(bloc.state.scrollDirection, Axis.vertical);
      expect(prefs.getString('settings_theme_mode'), 'dark');
      expect(prefs.getString('settings_mushaf_theme'), MushafTheme.iceBlue.id);
      expect(prefs.getString('settings_scroll_direction'), 'vertical');
    },
  );
}
