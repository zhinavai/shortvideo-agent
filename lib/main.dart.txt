import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/api.dart';
import 'services/model_config.dart';
import 'services/storage.dart';
import 'services/update_service.dart';
import 'pages/home.dart';
import 'pages/onboarding.dart';

void main() => runApp(const MyApp());

/// 全局导航Key，供更新弹窗在任何页面弹出
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '短视频Agent',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF6C5CE7)),
      home: const SplashGate(),
    );
  }
}

class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  String? _notice;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    // 并行初始化
    await Future.wait([
      ModelConfig.refresh(),
      ModelConfig.loadPref(),
      ModelConfig.loadUsage(),
    ]);

    final manualKey = await Storage.loadManualKey();
    setManualKey(manualKey);

    // 模型升级提示
    if (await ModelConfig.shouldShowNotice()) {
      _notice = ModelConfig.notice;
      await ModelConfig.markNoticeSeen();
    }

    final keyOk = kBuildKey.isNotEmpty || (manualKey ?? '').isNotEmpty;
    final hasProfile = (await Storage.loadProfile()).isNotEmpty;

    if (!mounted) return;

    Widget next = !keyOk
        ? const KeySetupPage()
        : (hasProfile ? const AgentHome() : const OnboardingPage());

    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => next));

    if (_notice != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('📣 $_notice'), duration: const Duration(seconds: 4)));
    }

    // 进入主界面后检查更新（有新版会弹窗，没有则静默）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = navigatorKey.currentContext;
      if (ctx != null) UpdateService.check(ctx);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

// ── 无Key引导页 ──
class KeySetupPage extends StatefulWidget {
  const KeySetupPage({super.key});

  @override
  State<KeySetupPage> createState() => _KeySetupPageState();
}

class _KeySetupPageState extends State<KeySetupPage> {
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('初次使用')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.key, size: 64, color: Colors.deepPurple),
          const SizedBox(height: 16),
          const Text('填写智谱API Key',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('只需填一次，保存在本机。正式版会内置Key，跳过此页。',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                  border: OutlineInputBorder(), hintText: '粘贴Key')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await Storage.saveManualKey(_ctrl.text.trim());
              setManualKey(_ctrl.text.trim());
              if (!mounted) return;
              final hasProfile = (await Storage.loadProfile()).isNotEmpty;
              if (!mounted) return;
              Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (_) => hasProfile
                          ? const AgentHome()
                          : const OnboardingPage()));
            },
            child: const Text('保存并继续'),
          ),
        ]),
      ),
    );
  }
}
