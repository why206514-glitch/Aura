import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';

/// 视觉识别结果类型 —— 明确区分成功/无食物/出错
sealed class VisionResult<T> {
  const VisionResult();
}

class VisionSuccess<T> extends VisionResult<T> {
  final T data;
  const VisionSuccess(this.data);
}

class VisionNoFood<T> extends VisionResult<T> {
  const VisionNoFood();
}

class VisionError<T> extends VisionResult<T> {
  final String message;
  const VisionError(this.message);
}

/// 火山引擎视觉识别服务
/// 两阶段识别：快速识别(名字+热量) / 精确识别(烹饪方式+营养成分)
class VisionService {
  static const String _apiKey =
      EnvConfig.arkApiKey;
  static const String _baseUrl = 'https://ark.cn-beijing.volces.com/api/v3';
  static const String _model = 'doubao-seed-1-6-vision-250815';

  /// 第一阶段：快速识别（以完整菜品为单位）
  /// 例如「牛肉面」作为整体识别，预估整碗总量和总热量，不做食材拆分
  static Future<VisionResult<List<FoodRecognitionResult>>> recognizeFoodQuick(
      String imagePath) async {
    try {
      final (b64, mime) = await _encodeImage(imagePath);
      if (b64 == null) {
        return const VisionError('图片编码失败，请重试');
      }

      const prompt = '''
识别这张图片中所有食物或饮品。可能有多种，要全部列出。

注意：以完整菜品为单位，不要拆分食材。例如「牛肉面」算一道菜，而不是分开算「牛肉」「面条」「汤」。
对每一道完整菜品估算：整份的总热量和总重量。

严格按照以下JSON格式（数组）：
[
  {
    "type": "food" 或 "beverage",
    "name": "完整菜品或饮品名称",
    "estimatedCalories": 数字（整份总热量，单位kcal）,
    "estimatedWeight": 数字（整份总重量，单位g或ml）
  }
]

示例：牛肉面 → {"type":"food","name":"牛肉面","estimatedCalories":480,"estimatedWeight":600}
如果图中没有食物或饮料，返回空数组[]。
''';

      final payload = {
        "model": _model,
        "messages": [
          {
            "role": "user",
            "content": [
              {
                "type": "image_url",
                "image_url": {"url": "data:$mime;base64,$b64"}
              },
              {"type": "text", "text": prompt}
            ]
          }
        ],
        "max_tokens": 200,
        "temperature": 0.1,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey'
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;
        final results = _parseQuickList(content);
        if (results.isEmpty) return const VisionNoFood();
        return VisionSuccess(results);
      }

      return VisionError('服务暂时不可用（${response.statusCode}），请稍后重试');
    } on http.ClientException {
      return const VisionError('网络连接失败，请检查网络后重试');
    } catch (e) {
      print('[VisionService] Quick error: $e');
      return VisionError('识别失败，请重试');
    }
  }

  /// 第二阶段：精确识别（用户点击"需要精确计算"时调用）
  /// 将完整菜品拆分为食材成分，精确估算各营养指标
  static Future<VisionResult<FoodRecognitionResult>> recognizeFoodDetailed(
      String imagePath, String currentName) async {
    try {
      final (b64, mime) = await _encodeImage(imagePath);
      if (b64 == null) {
        return const VisionError('图片编码失败');
      }

      final prompt = '''
请对这张图片中的食物"$currentName"进行精确分析。这是一道完整菜品，请将其拆分为主要食材成分。

例如「牛肉面」应拆分为：面条300g、牛肉80g、汤200g、蔬菜30g

对于每一种食材/成分，分别估算每100g的营养含量，然后计算整份的总量。

如果是饮料：识别品牌和具体名称，估算每100ml的热量和含糖量。

严格按照以下JSON格式：
{
  "components": [
    {"name": "食材名", "weightGrams": 数字, "caloriesPer100g": 数字, "proteinGrams": 数字, "fatGrams": 数字, "carbGrams": 数字},
  ],
  "cookingMethod": "deep_fried/braised/stir_fried/grilled/steamed/boiled/salt_baked/soup/raw",
  "totalCalories": 数字（各成分总和）,
  "totalProtein": 数字,
  "totalFat": 数字,
  "totalCarbs": 数字,
  "sugarGrams": 数字（仅饮料）,
  "confidence": "high/medium/low"
}

注意：
- 烹饪方式影响总热量系数：油炸×1.5, 红烧×1.3, 清炒×1.2, 烤制×1.15, 盐焗×1.25, 清蒸/水煮×1.0, 汤羹×0.85
- 只返回JSON，不要加markdown标记
''';

      final payload = {
        "model": _model,
        "messages": [
          {
            "role": "user",
            "content": [
              {
                "type": "image_url",
                "image_url": {"url": "data:$mime;base64,$b64"}
              },
              {"type": "text", "text": prompt}
            ]
          }
        ],
        "max_tokens": 400,
        "temperature": 0.1,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey'
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices'][0]['message']['content'] as String;
        final result = _parseDetailed(content);
        if (result != null) return VisionSuccess(result);
        return const VisionError('精确分析结果解析失败');
      }

      return VisionError('精确分析失败（${response.statusCode}），请重试');
    } on http.ClientException {
      return const VisionError('网络连接失败，请检查网络后重试');
    } catch (e) {
      print('[VisionService] Detailed error: $e');
      return VisionError('精确分析失败，请重试');
    }
  }

  static Future<(String?, String)> _encodeImage(String imagePath) async {
    final file = File(imagePath);
    if (!file.existsSync()) return (null, '');

    var bytes = await file.readAsBytes();
    final ext = imagePath.toLowerCase();
    final mime = ext.endsWith('.png') ? 'image/png' : 'image/jpeg';
    return (base64Encode(bytes), mime);
  }

  static List<FoodRecognitionResult> _parseQuickList(String content) {
    try {
      var jsonStr = content.trim();
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.replaceAll(RegExp(r'```(json)?'), '').trim();
      }

      final parsed = jsonDecode(jsonStr);
      List<dynamic> items;
      if (parsed is List) {
        items = parsed;
      } else if (parsed is Map) {
        items = [parsed];
      } else {
        return [];
      }

      final results = <FoodRecognitionResult>[];
      for (final item in items) {
        final map = item as Map<String, dynamic>;
        final type = map['type'] as String? ?? 'food';
        if (type == 'not_food') continue;
        results.add(FoodRecognitionResult(
          type: type,
          name: map['name'] as String? ?? '未知',
          estimatedCalories:
              (map['estimatedCalories'] as num?)?.toDouble() ?? 0,
          estimatedWeight: (map['estimatedWeight'] as num?)?.toDouble() ?? 100,
        ));
      }
      return results;
    } catch (e) {
      print('[VisionService] Parse quick error: $e');
      return [];
    }
  }

  static FoodRecognitionResult? _parseDetailed(String content) {
    try {
      var jsonStr = content.trim();
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.replaceAll(RegExp(r'```(json)?'), '').trim();
      }
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;

      // 解析食材成分列表
      final components = <FoodComponent>[];
      final rawComponents = map['components'] as List<dynamic>?;
      if (rawComponents != null) {
        for (final c in rawComponents) {
          final cm = c as Map<String, dynamic>;
          components.add(FoodComponent(
            name: cm['name'] as String? ?? '',
            weightGrams: (cm['weightGrams'] as num?)?.toDouble() ?? 0,
            caloriesPer100g: (cm['caloriesPer100g'] as num?)?.toDouble() ?? 0,
            proteinGrams: (cm['proteinGrams'] as num?)?.toDouble() ?? 0,
            fatGrams: (cm['fatGrams'] as num?)?.toDouble() ?? 0,
            carbGrams: (cm['carbGrams'] as num?)?.toDouble() ?? 0,
          ));
        }
      }

      return FoodRecognitionResult(
        type: 'detailed',
        name: '',
        baseCalories: 0,
        components: components,
        cookingMethod: map['cookingMethod'] as String? ?? 'unknown',
        totalCalories: (map['totalCalories'] as num?)?.toDouble(),
        totalProtein: (map['totalProtein'] as num?)?.toDouble(),
        totalFat: (map['totalFat'] as num?)?.toDouble(),
        totalCarbs: (map['totalCarbs'] as num?)?.toDouble(),
        sugarGrams: (map['sugarGrams'] as num?)?.toDouble(),
        confidence: map['confidence'] as String? ?? 'medium',
      );
    } catch (e) {
      print('[VisionService] Parse detailed error: $e');
      return null;
    }
  }
}

/// 食材成分（精确分析时拆解完整菜品用）
class FoodComponent {
  final String name;
  final double weightGrams;
  final double caloriesPer100g;
  final double proteinGrams;
  final double fatGrams;
  final double carbGrams;

  /// 该成分的总热量
  double get totalCalories => (weightGrams / 100) * caloriesPer100g;

  FoodComponent({
    required this.name,
    this.weightGrams = 0,
    this.caloriesPer100g = 0,
    this.proteinGrams = 0,
    this.fatGrams = 0,
    this.carbGrams = 0,
  });
}

class FoodRecognitionResult {
  final String type;
  final String name;
  final double estimatedCalories;
  final double baseCalories;
  final double estimatedWeight;

  // 精确分析字段
  final List<FoodComponent> components;
  final double proteinGrams;
  final double fatGrams;
  final double carbGrams;
  final double? totalCalories;
  final double? totalProtein;
  final double? totalFat;
  final double? totalCarbs;
  final double? sugarGrams;
  final String cookingMethod;
  final String confidence;

  /// 精确分析后的总热量（取 component 总和或 totalCalories 字段）
  double get preciseCalories {
    if (components.isNotEmpty) {
      return components.fold(0.0, (sum, c) => sum + c.totalCalories);
    }
    return totalCalories ?? estimatedCalories;
  }

  FoodRecognitionResult({
    this.type = 'food',
    required this.name,
    this.estimatedCalories = 0,
    this.baseCalories = 0,
    this.estimatedWeight = 100,
    this.components = const [],
    this.proteinGrams = 0,
    this.fatGrams = 0,
    this.carbGrams = 0,
    this.totalCalories,
    this.totalProtein,
    this.totalFat,
    this.totalCarbs,
    this.sugarGrams,
    this.cookingMethod = 'unknown',
    this.confidence = 'medium',
  });

  bool get isFood => type != 'not_food' && type != '';
  bool get isBeverage => type == 'beverage';
}
