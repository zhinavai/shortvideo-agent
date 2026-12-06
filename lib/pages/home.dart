import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import '../services/model_config.dart';
import '../services/model_config.dart';
import '../services/storage.dart';
import 'onboarding.dart';
import 'settings.dart';

class AgentHome extends StatefulWidget {
  const AgentHome({super.key};
  @override
  State<AgentHome> createState() => _AgentHomeState();
}

class _AgentHomeState extends State<AgentHome> {
  List<ChatProject> _projects = [];
  ChatProject? _current;
  int _counter = 0;

  @override
  void initState() {
  super.initState();
  _load();
  }

  Future<void> _load() async {
    final list = await Storage.loadProjects();
    if (!mounted) return;
    setState(() => _projects = list);
    if (_projects.isEmpty) {
      _newChat();
    } else {
      setState(() => _current = _projects.first);
    }
  }

  void _newChat() {
    final p = ChatProject(
        id: 'p${DateTime.now().millisecondsSinceEpoch}',
        title: '新对话 ${++_counter}');
    setState(() {
      _projects.insert(0, p);
      _current = import; // 修正见下
    });
    _save();
  }
