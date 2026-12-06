import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import '../services/model_config.dart';
import '../services/storage.dart';
import 'onboarding.dart';
import 'settings.dart';

class AgentHome extends StatefulWidget {
  const AgentHome({super.key});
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
      _current = p;
    });
    _save();
  }

  Future<void> _save() => Storage.saveProjects(_projects);

  void _renameProject(ChatProject p) {
    final ctrl = TextEditingController(text: p.title);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('重命名'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => p.title = ctrl.text.trim());
              _save();
              Navigator.pop(context);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  void _deleteProject(ChatProject p) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除对话？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          TextButton(
            onPressed: () {
              setState(() {
                _projects.remove(p);
                if (_current == p) {
                  _current = _projects.isEmpty ? null : _projects.first;
                }
              });
              _save();
              Navigator.pop(context);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showModelPicker() {
    final models = ModelConfig.modelList;
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('选择模型',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            ...models.map((m) => ListTile(
                  title: Text(m['model'].toString(),
                      style: const TextStyle(fontSize: 14)),
                  subtitle: Text(m['desc'].toString()),
                  onTap: () => Navigator.pop(context),
                )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: Text(_current?.title ?? '短视频Agent'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: '模型',
            onPressed: _showModelPicker,
          ),
          IconButton(icon: const Icon(Icons.add), onPressed: _newChat),
        ],
      ),
      drawer: _buildDrawer(),
      body: _current == null
          ? const Center(child: Text('点 + 开始新对话'))
          : ChatView(
              key: ValueKey(_current!.id),
              project: _current!,
              onChanged: _save),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(children: [
        const DrawerHeader(
          child: Center(
            child: Text('💬 短视频Agent',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('新对话'),
          onTap: () {
            _newChat();
            Navigator.pop(context);
          },
        ),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('我的IP档案'),
          onTap: () async {
            Navigator.pop(context);
            final profile = await Storage.loadProfile();
            if (!mounted) return;
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => ProfileEditPage(profile: profile)));
          },
        ),
        ListTile(
          leading: const Icon(Icons.tune),
          title: const Text('模型设置'),
          onTap: () {
            Navigator.pop(context);
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsPage()));
          },
        ),
        const Divider(),
        Expanded(
          child: ListView(
            children: _projects
                .map((p) => ListTile(
                      selected: p == _current,
                      leading: const Icon(Icons.chat_bubble_outline, size: 20),
                      title: Text(p.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onLongPress: () => _renameProject(p),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () => _deleteProject(p),
                      ),
                      onTap: () {
                        setState(() => _current = p);
                        Navigator.pop(context);
                      },
                    ))
                .toList(),
          ),
        ),
      ]),
    );
  }
}

// ═══════════ 聊天视图 ═══════════
class ChatView extends StatefulWidget {
  final ChatProject project;
  final Future<void> Function() onChanged;
  const ChatView({super.key, required this.project, required this.onChanged});
  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _loading = false;
  String? _lastNotice;

  void _scrollToBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });

  Future<List<Map<String, String>>> _buildMessages() async {
    final profile = await Storage.loadProfile();
    final samples = await Storage.loadSamples();
    final sampleText = samples.isEmpty
        ? ''
        : '\n\n【用户风格样本】（模仿其语气、句式节奏、用词习惯，但内容必须全新）：\n'
            '${samples.take(5).map((s) => '· $s').join('\n')}';
    final system = '你是用户的专属短视频Agent。以下是创作者的IP档案，'
        '所有生成/优化/建议都必须符合这个人设、语气和禁忌，像本人创作的一样：\n\n'
        '$profile$sampleText\n\n'
        '工作规则：1.判断意图（生成/优化/出标题/分析/仿写），明确就直接执行；'
        '2.模糊就列3-4个可选动作；3.输出直接给结果，简洁。'
        '4.用户纠正你的风格偏好时，主动询问是否写入长期档案。';
    return [
      {'role': 'system', 'content': system},
      ...widget.project.messages
    ];
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _loading) return;
    final key = await getApiKey();
    if (key == null) return;
    setState(() {
      widget.project.messages.add({'role': 'user', 'content': text});
      _ctrl.clear();
      _loading = true;
      _lastNotice = null;
    });
    widget.onChanged();
    _scrollToBottom();
    try {
      final msgs = await _buildMessages();
      final r = await smartChat(key, msgs,
          taskType: 'daily_writing',
          onFallback: (from, to) {
        _lastNotice = '⚠️ $from 限流，已自动切换到 $to';
      });
      setState(() {
        widget.project.messages.add({'role': 'assistant', 'content': r});
      });
      final userMsgs = widget.project.messages
          .where((m) => m['role'] == 'user')
          .length;
      if (userMsgs == 1 && widget.project.title.startsWith('新对话')) {
        widget.project.title =
            text.length > 12 ? '${text.substring(0, 12)}…' : text;
      }
    } catch (e) {
      setState(() => widget.project.messages
          .add({'role': 'assistant', 'content': '⚠️ $e'}));
    } finally {
      setState(() => _loading = false);
      widget.onChanged();
      _scrollToBottom();
    }
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('✅ 已复制')));
  }

  void _like(String text) async {
    await Storage.addSample(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('👍 已收入你的风格样本库，之后生成会更像你')));
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.project.messages;
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      if (_lastNotice != null)
        Container(
          width: double.infinity,
          color: Colors.amber.shade100,
          padding: const EdgeInsets.all(8),
          child: Text(_lastNotice!, style: const TextStyle(fontSize: 12)),
        ),
      Expanded(
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.all(12),
          itemCount: visible.length + (_loading ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == visible.length) {
              return const Padding(
                  padding: EdgeInsets.all(8),
                  child: Center(child: CircularProgressIndicator()));
            }
            final m = visible[i];
            final isUser = m['role'] == 'user';
            final isLast = i == visible.length - 1 && !_loading;
            return Align(
              alignment:
                  isUser ? Alignment.centerRight : Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.85),
                child: Card(
                  color: isUser ? cs.primaryContainer : null,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(m['content']!,
                            style: const TextStyle(height: 1.5)),
                        if (!isUser)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact),
                                onPressed: () => _copy(m['content']!),
                                icon: const Icon(Icons.copy, size: 14),
                                label: const Text('复制',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact),
                                onPressed: () => _like(m['content']!),
                                icon: const Icon(Icons.thumb_up_outlined,
                                    size: 14),
                                label: const Text('像我',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              if (isLast) ...[
                                TextButton(
                                  style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact),
                                  onPressed: () => setState(() =>
                                      _ctrl.text = '帮这条出10个爆款标题'),
                                  child: const Text('🏷️ 出标题',
                                      style: TextStyle(fontSize: 12)),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact),
                                  onPressed: () => setState(() =>
                                      _ctrl.text = '优化：更有钩子、更口语'),
                                  child: const Text('✍️ 优化',
                                      style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.attach_file),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('📎 附件：P2上线（视频字幕/图片分析）')));
            },
          ),
          Expanded(
            child: TextField(
              controller: _ctrl,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: '输入内容，AI帮你创作',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24)),
                isDense: true,
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.mic_none),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('🎤 语音输入即将上线')));
            },
          ),
          IconButton.filled(
              onPressed: _loading ? null : _send,
              icon: const Icon(Icons.send)),
        ]),
      ),
    ]);
  }
}
