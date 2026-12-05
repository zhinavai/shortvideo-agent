import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ★★★ 替换成你自己仓库的raw地址！★★★
const String kModelsConfigUrl =
    'https://raw.githubusercontent.com/zhinavai/shortvideo-agent/main/models.json';

class ModelConfig {
  // 内置兜底配置（远程和缓存都拿不到时用）
  static const Map<String, dynamic> _builtIn = {
    'config_version': 1,
    'notice': '',
    'models': {
      'fast': {'model': 'glm-4-flash', 'free': true, 'desc': '日常文案/对话', 'fallback': null},
      'vision': {'model': 'glm-4v-flash', 'free': true, 'desc': '图片分析', 'fallback': null},
      'smart': {'model': 'glm-4-air', 'free': false, 'desc': '复杂任务', 'fallback': 'fast'},
    },
    'routing': {
      'daily_writing': 'fast',
      'image_analysis': 'vision',
      'complex_task': 'smart',
    },
  };

  static Map<String, dynamic> _cfg = _builtIn;
  static bool loadedFromRemote = false;

  // ── 启动时调用：远程 → 缓存 → 内置 ──
  static Future<void> refresh() async {
    final sp = await SharedPreferences.getInstance();
    try {
      final res = await http
          .get(Uri.parse(kModelsConfigUrl))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final remote = jsonDecode(utf8.decode(res.bodyBytes));
        if (remote is Map<String, dynamic> &&
            remote['models'] != null &&
            remote['routing'] != null) {
          _cfg = remote;
          loadedFromRemote = true;
          await sp.setString('models_config_cache', jsonEncode(remote));
          return;
        }
      }
    } catch (_) {
      // 网络失败，静默走缓存
    }
    final cached = sp.getString('models_config_cache');
    if (cached != null) {
      try {
        _cfg = jsonDecode(cached);
      } catch (_) {}
    }
  }

  // ── 版本与提示 ──
  static int get version => (_cfg['config_version'] as int?) ?? 1;
  static String get notice => (_cfg['notice'] as String?) ?? '';

  static Future<bool> shouldShowNotice() async {
    if (notice.isEmpty) return false;
    final sp = await SharedPreferences.getInstance();
    final lastSeen = sp.getInt('config_version_seen') ?? 1;
    return version > lastSeen;
  }

  static Future<void> markNoticeSeen() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('config_version_seen', version);
  }

  // ── 用户偏好：auto / free_only / best ──
  static String pref = 'auto';

  static Future<void> loadPref() async {
    final sp = await SharedPreferences.getInstance();
    pref = sp.getString('model_pref') ?? 'auto';
  }

  static Future<void> savePref(String p) async {
    pref = p;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('model_pref', p);
  }

  // ── 核心：任务类型 → 最终模型名 ──
  static String effectiveModel(String taskType) {
    final models = _cfg['models'] as Map<String, dynamic>;
    final routing = _cfg['routing'] as Map<String, dynamic>;
    final role = (routing[taskType] ?? 'fast') as String;

    if (pref == 'free_only') {
      final m = models[role] as Map<String, dynamic>;
      if (m['free'] == true) return m['model'] as String;
      return (models['fast'] as Map<String, dynamic>)['model'] as String;
    }
    if (pref == 'best') {
      if (taskType == 'image_analysis') {
        return (models['vision'] as Map<String, dynamic>)['model'] as String;
      }
      return (models['smart'] as Map<String, dynamic>)['model'] as String;
    }
    return (models[role] as Map<String, dynamic>)['model'] as String;
  }

  // ── 降级模型（null表示无降级）──
  static String? fallbackModel(String taskType) {
    final models = _cfg['models'] as Map<String, dynamic>;
    final routing = _cfg['routing'] as Map<String, dynamic>;
    final role = (routing[taskType] ?? 'fast') as String;
    final fb = (models[role] as Map<String, dynamic>)['fallback'];
    if (fb == null) return null;
    return (models[fb] as Map<String, dynamic>)['model'] as String;
  }

  static bool isFreeModel(String taskType) {
    final models = _cfg['models'] as Map<String, dynamic>;
    final routing = _cfg['routing'] as Map<String, dynamic>;
    final role = (routing[taskType] ?? 'fast') as String;
    return (models[role] as Map<String, dynamic>)['free'] == true;
  }

  // ── 设置页展示 ──
  static List<Map<String, dynamic>> get modelList {
    final models = _cfg['models'] as Map<String, dynamic>;
    return models.entries.map((e) {
      final m = Map<String, dynamic>.from(e.value as Map);
      m['role'] = e.key;
      return m;
    }).toList();
  }

  // ── 用量记账 ──
  static int todayCalls = 0;
  static int todayTokens = 0;
  static String _today = '';

  static Future<void> loadUsage() async {
    final sp = await SharedPreferences.getInstance();
    _today = sp.getString('usage_date') ?? '';
    todayCalls = sp.getInt('usage_calls') ?? 0;
    todayTokens = sp.getInt('usage_tokens') ?? 0;
  }

  static Future<void> recordUsage(int tokens) async {
    final now = DateTime.now();
    final d = '${now.year}-${now.month}-${now.day}';
    if (d != _today) {
      _today = d;
      todayCalls = 0;
      todayTokens = 0;
    }
    todayCalls++;
    todayTokens += tokens;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('usage_date', d);
    await sp.setInt('usage_calls', todayCalls);
    await sp.setInt('usage_tokens', todayTokens);
  }
}
