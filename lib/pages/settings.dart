import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/model_config.dart';
import '../services/storage.dart';
import '../services/update_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _pref = 'auto'; // auto / free_only / best
  final _keyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ModelConfig.loadPref();
    final key = await Storage.loadManualKey();
    if (!mounted) return;
    setState(() {
      _pref = ModelConfig.pref;
      _keyCtrl.text = key ?? '';
    });
  }

  Future<void> _setPref(String p) async {
    setState(() => _pref = p);
    await ModelConfig.savePref(p);
    if (!mounted) return;
    final label = p == 'free_only'
        ? '只用免费模型'
        : p == 'best'
            ? '始终用最好的模型'
            : '智能模式';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('✅ 已切换：$label')));
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Key不能为空')));
      return;
    }
    await Storage.saveManualKey(key);
    setManualKey(key);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('✅ API Key已保存')));
  }

  @override
  Widget build(BuildContext context) {
    final fastModel = ModelConfig.effectiveModel('daily_writing');
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // ── 模型版本常驻显示（任务④）──
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.auto_awesome, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '当前模型版本：$fastModel（配置v${ModelConfig.version}）',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          // ── 模型偏好 ──
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🧠 模型偏好',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  RadioListTile<String>(
                    dense: true,
                    value: 'auto',
                    groupValue: _pref,
                    title: const Text('智能模式', style: TextStyle(fontSize: 14)),
                    subtitle: const Text('复杂任务自动用付费模型，更快更好',
                        style: TextStyle(fontSize: 12)),
                    onChanged: (v) => _setPref(v!),
                  ),
                  RadioListTile<String>(
                    dense: true,
                    value: 'free_only',
                    groupValue: _pref,
                    title: const Text('仅免费模型', style: TextStyle(fontSize: 14)),
                    subtitle: const Text('只用glm-4-flash系列，不花钱',
                        style: TextStyle(fontSize: 12)),
                    onChanged: (v) => _setPref(v!),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // ── API Key ──
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🔑 API Key',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _keyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '智谱API Key',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _saveKey,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('保存'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // ── 关于 ──
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ℹ️ 关于',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => UpdateService.check(context),
                    icon: const Icon(Icons.system_update, size: 18),
                    label: const Text('检查更新'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
