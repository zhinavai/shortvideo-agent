import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class UpdateService {
  // ⚠️ 把"你的用户名"换成你的GitHub用户名
  static const String versionUrl =
      'https://github.com/zhinavai/shortvideo-agent/releases/download/latest/version.json';

  static bool _checking = false;

  /// 启动时调用：检查更新，有新版弹窗引导安装
  static Future<void> check(BuildContext context) async {
    if (_checking) return;
    _checking = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final res = await http.get(Uri.parse(versionUrl)).timeout(
            const Duration(seconds: 8),
          );
      if (res.statusCode != 200) return;
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      final remoteVersion = data['version'].toString();
      final note = (data['note'] ?? '').toString();
      final apkUrl = (data['url'] ?? '').toString();

      // 已是最新版，静默返回
      if (_compare(remoteVersion, info.version) <= 0) return;

      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('发现新版本 v$remoteVersion'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(note.isEmpty ? '建议更新到最新版本' : note),
              const SizedBox(height: 8),
              Text('当前版本：v${info.version}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('稍后再说'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('立即更新'),
            ),
          ],
        ),
      );
      if (ok != true) return;

      if (!context.mounted) return;
      // 显示下载进度
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('正在下载新版本...'),
                ],
              ),
            ),
          ),
        ),
      );

      // 下载新APK
      final apk = await http.get(Uri.parse(apkUrl)).timeout(
            const Duration(minutes: 5),
          );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/update.apk');
      await file.writeAsBytes(apk.bodyBytes);

      if (context.mounted) Navigator.pop(context); // 关闭进度框
      // 调起系统安装界面（用户点一下"安装"即可，覆盖安装数据不丢）
      await OpenFilex.open(file.path);
    } catch (_) {
      if (context.mounted) {
        // 如果进度框还开着，关掉它
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('更新失败，请稍后重试')),
        );
      }
    } finally {
      _checking = false;
    }
  }

  /// 比较版本号：a>b返回正数，a<b返回负数，相等返回0
  static int _compare(String a, String b) {
    try {
      final x = a.split('.').map(int.parse).toList();
      final y = b.split('.').map(int.parse).toList();
      for (var i = 0; i < 3; i++) {
        final xi = i < x.length ? x[i] : 0;
        final yi = i < y.length ? y[i] : 0;
        if (xi != yi) return xi - yi;
      }
      return 0;
    } catch (_) {
      return 0; // 解析失败视为已最新，不打扰用户
    }
  }
}
