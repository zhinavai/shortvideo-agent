import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ChatProject {
  String id;
  String title;
  List<Map<String, String>> messages;
  ChatProject({required this.id, required this.title, List<Map<String, String>>? msgs})
      : messages = msgs ?? [];

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'messages': messages};

  factory ChatProject.fromJson(Map<String, dynamic> j) => ChatProject(
        id: j['id'],
        title: j['title'],
        msgs: (j['messages'] as List)
            .map((e) => Map<String, String>.from(e as Map))
            .toList(),
      );
}

class Storage {
  // ── 对话持久化 ──
  static Future<List<ChatProject>> loadProjects() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString('projects');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => ChatProject.fromJson(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveProjects(List<ChatProject> projects) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
        'projects', jsonEncode(projects.map((p) => p.toJson()).toList()));
  }

  // ── IP档案 ──
  static Future<String> loadProfile() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString('ip_profile') ?? '';
  }

  static Future<void> saveProfile(String p) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ip_profile', p);
  }

  // ── 风格样本库 ──
  static Future<List<String>> loadSamples() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getStringList('style_samples') ?? [];
  }

  static Future<void> addSample(String s) async {
    final list = await loadSamples();
    if (!list.contains(s)) {
      list.insert(0, s);
      if (list.length > 20) list.removeLast(); // 最多留20条
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList('style_samples', list);
    }
  }

  // ── Key ──
  static Future<void> saveManualKey(String k) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('manual_key', k);
  }

  static Future<String?> loadManualKey() async {
    final sp = await SharedPreferences.getInstance();
    return sp.getString('manual_key');
  }
}
