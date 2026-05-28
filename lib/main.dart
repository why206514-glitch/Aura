import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'models/user_profile.dart';
import 'services/database_service.dart';
import 'services/tdee_calculator.dart';
import 'services/notification_service.dart';
import 'services/conversation_manager.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 初始化数据库
  await DatabaseService.database;
  // 初始化中文日期格式化
  await initializeDateFormatting('zh_CN');
  // 初始化本地通知
  final notif = NotificationService();
  await notif.initialize();
  await notif.scheduleMealReminders();
  await notif.scheduleWaterReminders();
  await notif.scheduleExerciseReminders();
  runApp(const AuraApp());
}

class AuraApp extends StatelessWidget {
  const AuraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        title: 'Aura',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4A7C59),
            brightness: Brightness.light,
            surface: const Color(0xFFFAF8F5),
          ),
          useMaterial3: true,
          // fontFamily: 'NotoSerifSC',
          appBarTheme: const AppBarTheme(
            elevation: 0,
            centerTitle: false,
            backgroundColor: Color(0xFFFAF8F5),
            foregroundColor: Color(0xFF1A1A1A),
          ),
          cardTheme: CardThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE8E4DE), width: 0.5),
            ),
            color: Colors.white,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFFF5F3EF),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE8E4DE)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xFFE8E4DE)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
                  const BorderSide(color: Color(0xFF4A7C59), width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2C2C2C),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}

/// 全局状态
class AppState extends ChangeNotifier {
  UserProfile? _profile;
  TDEEResult? _tdee;
  bool _loading = true;
  ConversationManager? _conversationManager;

  UserProfile? get profile => _profile;
  TDEEResult? get tdee => _tdee;
  bool get loading => _loading;
  bool get hasProfile => _profile != null;

  /// 懒加载 ConversationManager（避免未使用时占用资源）
  ConversationManager get conversationManager {
    _conversationManager ??= ConversationManager();
    return _conversationManager!;
  }

  AppState() {
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    _loading = true;
    notifyListeners();

    _profile = await DatabaseService.getProfile();
    if (_profile != null) {
      _tdee = TDEECalculator.calculate(_profile!);
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> saveProfile(UserProfile profile) async {
    await DatabaseService.saveProfile(profile);
    _profile = profile;
    _tdee = TDEECalculator.calculate(profile);
    notifyListeners();
  }

  Future<void> updateWeight(double newWeight) async {
    if (_profile == null) return;
    await DatabaseService.updateWeight(newWeight);
    _profile = _profile!.copyWith(weightKg: newWeight);
    _tdee = TDEECalculator.calculate(_profile!);
    notifyListeners();
  }
}
