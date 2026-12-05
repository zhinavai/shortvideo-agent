import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/model_config.dart';
import '../services/storage.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _manualKey;

  @override
  void initState() {
    super.initState();
    Storage.loadManualKey().then((k) => setState(() => _manualKey = k));
  }

  @override
  Widget build(BuildContext context) {
    final pref = ModelConfig.pref;
    return Scaffold(
      appBar: AppBar(title: const Text('模型设置')),
      body: ListView(children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('路由模式', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        RadioListTile(
          value: 'auto',
          groupValue: pref,
          title: const Text('智能路由（推荐）'),
          subtitle: const Text('日常任务用免费模型，复杂任务自动用更强模型'),
          onChanged: (v) async {
            await ModelConfig.savePref(v!);
            setState(() {});
          },
        ),
        RadioListTile(
          value: 'free_only',
          groupValue: pref,
          title: const Text('全部用免费模型'),
          subtitle: const Text('0成本，质量略降'),
          onChanged: (v) async {
            await ModelConfig.savePref(v!);
            setState(() {});
          },
        ),
        RadioListTile(
          value: 'best',
          groupValue: pref,
          title: const Text('全部用最强模型'),
          subtitle: const Text('质量最高，消耗余额'),
          onChanged: (v) async {
            await ModelConfig.savePref(v!);
            setState(() {});
          },
        ),
        const Divider(),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('当前模型清单', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        ...ModelConfig.modelList.map((m) => ListTile(
              dense: true,
              leading: Icon(m['free'] == true ? Icons.check_circle : Icons.paid,
                  size: 18,
                  color: m['free'] == true ? Colors.green : Colors.orange),
              title: Text('${m['model']}', style: const TextStyle(fontSize: 13)),
              subtitle: Text('${m['role']} · ${m['desc']}'),
            )),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '配置来源：${ModelConfig.loadedFromRemote ? "云端(最新)" : "本地缓存/内置"} · v${ModelConfig.version}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        const Divider(),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('今日用量', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        ListTile(
          leading: const Icon(Icons.data_usage),
          title: Text('${ModelConfig.todayCalls} 次调用 / 约 ${ModelConfig.todayTokens} tokens'),
          subtitle: const Text('本地统计，仅供参考；精确额度以实际报错为准'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.key),
          title: const Text(kBuildKey.isNotEmpty ? 'API Key：已内置' : 'API Key：更换'),
          onTap: () {
            final ctrl = TextEditingController(text: _manualKey ?? '');
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('更换智谱API Key'),
                content: TextField(controller: ctrl),
                actions: [
                  TextButton(
                    onPressed: () async {
                      await Storage.saveManualKey(ctrl.text.trim());
                      setManualKey(ctrl.text.trim());
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text('保存'),
                  ),
                ],
              ),
            );
          },
        ),
      ]),
    );
  }
}
