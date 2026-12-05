import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/storage.dart';
import 'home.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _questions = [
    '先认识一下：你是谁？做什么工作/什么身份？拍视频多久了？（一两句话就行）',
    '你的视频主要讲什么内容？给什么样的人看的？',
    '发一条你最满意的视频文案或标题给我看看（没有的话，说一个你最想模仿的博主也行）',
    '你希望镜头里的你是什么感觉？比如：亲切姐姐、毒舌博主、专业顾问、搞笑人？',
    '你说话有什么习惯或口头禅？有没有绝对不能出现的词或风格？',
    '你拍视频的目的是什么？涨粉、带货、接广告、还是记录？',
    '你的粉丝大概是什么人？年龄、性别、处境？',
    '最后一条：你最近的烦恼是什么？比如没流量、不会写开头、拍不好看？',
  ];

  int _step = 0;
  final List<String> _answers = [];
  final _ctrl = TextEditingController();
  bool _generating = false;

  Future<void> _submit(String text) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _answers.add(text);
      if (_step < _questions.length - 1) _step++;
    });
    if (_answers.length >= _questions.length) await _generateProfile();
  }

  Future<void> _generateProfile() async {
    setState(() => _generating = true);
    final key = await getApiKey();
    if (key == null) {
      if (mounted) setState(() => _generating = false);
      return;
    }
    try {
      final qa = List.generate(
          _questions.length,
          (i) =>
              'Q${i + 1}: ${_questions[i]}\nA${i + 1}: ${_answers[i]}').join('\n\n');
      final profile = await smartChat(key, [
        {
          'role': 'system',
          'content': '你是短视频IP定位专家。根据用户访谈回答，生成一份结构化的【创作者IP档案】，'
              '格式严格如下（每项都要填，信息不足就合理推断并标注"(待确认)"）：\n'
              '- 身份背景：\n- 赛道与差异化：\n- 人设与镜头感：\n- 语气风格（含句式/用词习惯）：\n'
              '- 禁忌（绝不出现）：\n- 口头禅/常用表达：\n- 目标人群画像：\n- 变现目标：\n- 当前痛点：\n'
              '只输出档案本身，不要多余的话。'
        },
        {'role': 'user', 'content': qa},
      ], taskType: 'complex_task'); // 档案生成走smart模型
      await Storage.saveProfile(profile);
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const ProfileEditPage(profile: profile, fromOnboarding: true)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        setState(() {
          _generating = false;
          _answers.removeLast();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('让我认识你 ${_step + 1}/${_questions.length}'),
        leading: _step > 0
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() {
                  _step--;
                  _answers.removeLast();
                }))
            : null,
      ),
      body: _generating
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('正在生成你的IP档案…'),
              ]))
          : Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  for (var i = 0; i < _answers.length; i++) ...[
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Card(
                            child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text('🤖 ${_questions[i]}')))),
                    Align(
                        alignment: Alignment.centerRight,
                        child: Card(
                            color: cs.primaryContainer,
                            child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(_answers[i])))),
                  ],
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Card(
                          color: cs.secondaryContainer,
                          child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text('🤖 ${_questions[_step]}')))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          border: OutlineInputBorder(), hintText: '说说你的情况…'),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) {
                          _submit(v.trim());
                          _ctrl.clear();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () {
                      final v = _ctrl.text.trim();
                      if (v.isNotEmpty) {
                        _submit(v);
                        _ctrl.clear();
                      }
                    },
                    icon: const Icon(Icons.send),
                  ),
                ]),
              ),
            ]),
    );
  }
}

// ── 档案编辑/查看页 ──
class ProfileEditPage extends StatefulWidget {
  final String profile;
  final bool fromOnboarding;
  const ProfileEditPage({super.key, required this.profile, this.fromOnboarding = false});
  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.profile);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的IP档案'),
        leading: widget.fromOnboarding ? null : BackButton(onPressed: () => Navigator.pop(context)),
      ),
      body: Column(children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('这是AI对你的理解，之后所有生成都基于它。\n觉得哪里不对直接改。',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _ctrl,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            icon: const Icon(Icons.check),
            label: Text(widget.fromOnboarding ? '确认，开始使用' : '保存'),
            onPressed: () async {
              await Storage.saveProfile(_ctrl.text.trim());
              if (!mounted) return;
              if (widget.fromOnboarding) {
                Navigator.pushReplacement(
                    context, MaterialPageRoute(builder: (_) => const AgentHome()));
              } else {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('✅ 档案已更新，立即生效')));
              }
            },
          ),
        ),
      ]),
    );
  }
}
