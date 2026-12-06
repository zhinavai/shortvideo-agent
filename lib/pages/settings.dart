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
  bool _freeOnly = false;
  bool _loading = true;
  final _keyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await getApiKey();
    final free = await ModelConfig.getPref('free_only');
    if (!mounted) return;
    setState(() {
      _keyCtrl.text = key ?? '';
      _freeOnly = free == '1' || free == 'true';
      _loading = false;
    });
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Key不能为空')));
      return;
    }
    await Storage.saveApiKey(key);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ API Key已保存')));
  }

  Future<void> _setFreeOnly(bool v) async {
    setState(() => _freeOnly = v);
    await ModelConfig.savePref('free_only', value: v ? '1' : '0');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(v ? '✅ 已开启：只用免费模型' : '✅ 已关闭：可用付费模型')));
  }

  Future<void> _checkUpdate() async {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在检查更新…')));
    try {
      final info = await UpdateService.checkUpdate();
      if (!mounted) return;
      if (info == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ 已是最新版本')));
      } else {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('发现新版本'),
            content: Text(info),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('知道了'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('检查失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // ── 模型设置卡片 ──
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🧠 模型设置',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(_freeOnly ? '仅免费模型' : '智能模式',
                            style: const TextStyle(fontSize: 14)),
                      ),
                      Switch(value: _freeOnly, onChanged: _setFreeOnly),
                    ],
                  ),
                  Text(
                    _freeOnly
                        ? '当前只用免费模型（glm-4-flash系列）'
                        : '复杂任务自动用付费模型（glm-4-air），更快更好',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // ── API Key卡片 ──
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
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: _saveKey,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('保存'),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final key = await getApiKey();
                          if (!mounted) return;
                          showDialog(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: const Text('当前Key'),
                              content: SelectableText(key ?? '未设置'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('关闭'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('查看'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // ── 关于卡片 ──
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
                    onPressed: _checkUpdate,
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
