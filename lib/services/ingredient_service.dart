import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';
import '../models/ingredient.dart';

/// 食材管理 + AI 食谱推荐服务
class IngredientService {
  static const String _apiKey =
      EnvConfig.arkApiKey;
  static const String _baseUrl = 'https://ark.cn-beijing.volces.com/api/v3';
  static const String _model = 'doubao-seed-1-8-251228';

  /// 根据现有食材推荐食谱
  static Future<List<RecipeSuggestion>> suggestRecipes(
      List<Ingredient> ingredients) async {
    if (ingredients.isEmpty) return [];

    try {
      final ingredientList =
          ingredients.map((i) => '${i.name} ${i.quantity}${i.unit}').join('、');

      final prompt = '''
我现在手边有以下食材：
$ingredientList

请根据这些食材推荐 3 道家常菜，优先使用快要过期的食材。
请严格按照以下JSON数组格式返回（不要markdown代码块标记）：
[
  {
    "name": "菜名",
    "usedIngredients": ["用到的食材1", "用到的食材2"],
    "steps": ["步骤1", "步骤2", "步骤3"],
    "cookMinutes": 烹饪时间（数字）,
    "difficulty": "简单/中等/复杂"
  }
]

要求：
- 每道菜尽量多用已有的食材
- 额外需要的食材要少（最多加 2 样调料或配菜）
- 步骤简洁，每道菜 5 步以内
- 优先推荐利用快到期的食材
''';

      final payload = {
        "model": _model,
        "messages": [
          {"role": "system", "content": "你是一个家庭烹饪助手，擅长根据现有食材推荐简单实用的家常菜。"},
          {"role": "user", "content": prompt}
        ],
        "max_tokens": 1000,
        "temperature": 0.7,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;
        return _parseRecipes(content);
      }
      return [];
    } catch (e) {
      print('[IngredientService] Error: $e');
      return [];
    }
  }

  static List<RecipeSuggestion> _parseRecipes(String content) {
    try {
      var jsonStr = content.trim();
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.replaceAll(RegExp(r'```(json)?'), '').trim();
      }

      final list = jsonDecode(jsonStr) as List<dynamic>;
      return list.map((item) {
        final map = item as Map<String, dynamic>;
        return RecipeSuggestion(
          name: map['name'] as String? ?? '未知菜名',
          usedIngredients: (map['usedIngredients'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          steps: (map['steps'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          cookMinutes: map['cookMinutes'] as int? ?? 15,
          difficulty: map['difficulty'] as String? ?? '简单',
        );
      }).toList();
    } catch (e) {
      print('[IngredientService] Parse error: $e');
      return [];
    }
  }
}
