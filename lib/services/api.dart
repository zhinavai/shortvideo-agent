import 'dart:convert';
import 'package:http/http.dart' as http;
import 'model_config.dart';

const String kBuildKey = String.fromEnvironment('ZHIPU_API_KEY');
const String kApiBase = 'https://open.bigmodel.cn/api/paas/v4';
String? _manualKey;

Future<String?> getApiKey() async {
  if (kBuildKey.isNotEmpty) return kBuildKey;
  return _manualKey;
}

void setManualKey(String? k) => _manualKey = k;

/// 智能调用：自动选模型 + 自动降级 + 用量记账
/// 返回：回复文本；降级时通过 onFallback 通知UI
Future<String> smartChat(
  String apiKey,
  List<Map<String, String>> messages, {
  String taskType = 'daily_writing',
  void Function(String from, String to)? onFallback,
}) async {
  final model = ModelConfig.effectiveModel(taskType);
  try {
    return await _call(apiKey, model, messages);
  } on ApiException catch (e) {
    if (e.isQuotaOrRateLimit) {
      final fb = ModelConfig.fallbackModel(taskType);
      if (fb != null && fb != model) {
        onFallback?.call(model, fb);
        return await _call(apiKey, fb, messages);
      }
    }
    rethrow;
  }
}

class ApiException implements Exception {
  final String message;
  final bool isQuotaOrRateLimit;
  ApiException(this.message, {this.isQuotaOrRateLimit = false});
  @override
  String toString() => message;
}

Future<String> _call(
    String apiKey, String model, List<Map<String, String>> messages) async {
  final res = await http.post(
    Uri.parse('$kApiBase/chat/completions'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
    },
    body: jsonEncode({
      'model': model,
      'messages': messages,
      'temperature': 0.8,
    }),
  ).timeout(const Duration(seconds: 60));

  if (res.statusCode == 429) {
    throw ApiException('请求太频繁(429)', isQuotaOrRateLimit: true);
  }
  if (res.statusCode == 411 || res.statusCode == 412) {
    // 智谱余额不足类错误码
    throw ApiException('该模型余额不足(${res.statusCode})', isQuotaOrRateLimit: true);
  }
  if (res.statusCode != 200) {
    throw ApiException('请求失败(${res.statusCode}): ${utf8.decode(res.bodyBytes)}');
  }
  final data = jsonDecode(utf8.decode(res.bodyBytes));
  final content = data['choices'][0]['message']['content'] as String;
  final tokens = (data['usage']?['total_tokens'] as int?) ?? content.length;
  await ModelConfig.recordUsage(tokens);
  return content;
}
