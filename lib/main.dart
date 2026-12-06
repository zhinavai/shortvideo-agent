import 'package:flutter/material.dart';
import 'services/api.dart';
import 'services/model_config.dart';
import 'services/storage.dart';
import 'services/update_service.dart';
import 'pages/home.dart';
import 'pages/onboarding.dart';

void main() {
  // 捕获未处理异常，避免直接黑屏
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  runApp(const MyApp());
}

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
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF6C5CE7),
      ),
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
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    // ── 1. 初始化：任何一步失败都不中断启动 ──
    try {
      await Future.wait([
        ModelConfig.refresh().catchError((_) {}),
        ModelConfig.loadPref(),
        ModelConfig.loadUsage(),
      ]);
    } catch (_) {
      // 网络问题等，忽略，用本地缓存兜底
    }

    String? manualKey;
    bool hasProfile = false;
    String? notice;
    try {
      manualKey = await Storage.loadManualKey();
      setManualKey(manualKey ?? '');
      hasProfile = (await Storage.loadProfile()).isNotEmpty;
      // 模型升级提示：记录当前版本号，真实升级过才提示
      if (await ModelConfig.shouldShowNotice()) {
        notice = ModelConfig.notice;
        await ModelConfig.markNoticeSeen();
      }
    } catch (_) {}

    if (!mounted) return;

    // ── 2. 决定去哪个页面 ──
    final keyOk = kBuildKey.isNotEmpty || (manualKey ?? '').isNotEmpty;
    final Widget next = !keyOk
        ? const KeySetupPage()
        : (hasProfile ? const AgentHome() : const OnboardingPage());

    // ── 3. 先导航，再用"新页面的context"弹提示（不再用SplashGate的死context）──
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _NoticeWrapper(notice: notice, child: next),
      ),
    );

    // ── 4. 检查更新（放到下一帧，加保护）──
    Future.delayed(const Duration(seconds: 1), () {
      final ctx = navigatorKey.currentContext;
      if (ctx != null) UpdateService.check(ctx);
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// 包一层：新页面就绪后，在它自己的context里弹顶部提示（不遮挡输入框）
class _NoticeWrapper extends StatefulWidget {
  final String? notice;
  final Widget child;
  const _NoticeWrapper({this.notice, required this.child});

  @override
  State<_NoticeWrapper> createState() => _NoticeWrapperState();
}

class _NoticeWrapperState extends State<_NoticeWrapper> {
  @override
  void initState() {
    super.initState();
    final n = widget.notice;
    if (n != null && n.isNotEmpty) {
      // 页面就绪后弹顶部提示
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(n),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            // 提示显示在顶部：用 margin 把它顶到状态栏下面
            margin: EdgeInsets.only(
              bottom: MediaQuery.of(context).size.height - 130,
              left: 16,
              right: 16,
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('初次使用')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.key, size: 64, color: Colors.deepPurple),
            const SizedBox(height: 16),
            const Text('填写智谱API Key',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              '只需填一次，保存在本机。正式版会内置Key，跳过此页。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                  border: OutlineInputBorder(), hintText: '粘贴Key'),
            ),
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
                    builder: (_) =>
                        hasProfile ? const AgentHome() : const OnboardingPage(),
                  ),
                );
              },
              child: const Text('保存并继续'),
            ),
          ],
        ),
      ),
    );
  }
}
