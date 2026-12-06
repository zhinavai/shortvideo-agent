import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/storage.dart';
import 'home.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

/// 跳过时存的占位档案（AI会在聊天中逐步了解并建议补充）
const String kEmptyProfileHint =
    '（创作者档案尚未建立：AI将在交流中逐步了解你的身份、赛道、风格与偏好，'
    '并适时询问是否写入档案。用户也可随时在"我的IP档案"中手动补充。）';

class _Question {
  final String title;
  final List<String> options;
  const _Question(this.title, this.options);
}

const _questions = [
  _Question('你是谁？做什么的？', [
    '上班族（副业做号）', '全职自媒体', '实体店/企业主', '学生', '自由职业',
  ]),
  _Question('视频主要讲什么内容？', [
    '职场/成长', '生活方式/vlog', '知识科普', '带货/测评', '情感/故事', '搞笑娱乐',
  ]),
  _Question('拍视频的目的是？', [
    '涨粉做影响力', '带货变现', '接广告', '给自己的生意引流', '记录表达',
  ]),
  _Question('你的粉丝大概是什么人？', [
    '同龄年轻人', '宝妈/家庭', '职场人士', '学生党', '小老板/创业者', '还没粉丝，刚起步',
  ]),
  _Question('镜头里的你是什么感觉？', [
    '亲切真诚像朋友', '专业靠谱顾问', '毒舌犀利博主', '幽默搞笑人', '高级有质感', '还在摸索',
  ]),
  _Question('说话风格偏好？', [
    '口语化接地气', '干货条理清晰', '犀利敢说', '温柔治愈', '网感玩梗多',
  ]),
  _Question('有没有绝对不能出现的？', [
    '不卖惨不哭穷', '不擦边不低俗', '不夸大不虚假承诺', '不攻击他人', '没有禁忌',
  ]),
  _Question('当前最大的烦恼是？', [
    '没流量没推荐', '不会写开头钩子', '拍不出质感', '更新坚持不了', '有粉不变现', '没定位很迷茫',
  ]),
];

class _OnboardingPageState extends State<OnboardingPage> {
  /// 每题选中的选项下标集合
  final List<Set<int>> _picked = List.generate(_questions.length, (_) => {});
  final _extraCtrl = TextEditingController();
  bool _generating = false;

  void _toggle(int q, int i) {
    setState(() {
      if (_picked[q].contains(i)) {
        _picked[q].remove(i);
      } else {
        _picked[q].add(i);
      }
    });
  }

  bool get _hasAnyAnswer => _picked.any((s) => s.isNotEmpty);

  // ── 跳过：档案设为占位，AI后续逐步补充 ──
  Future<void> _skip() async {
    await Storage.saveProfile(kEmptyProfileHint);
    if (!mounted) return;
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => const AgentHome()));
  }

  // ── 根据问卷生成档案 ──
  Future<void> _generate() async {
    if (!_hasAnyAnswer) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('至少选一项，或点右上角跳过')));
      return;
    }
    setState(() => _generating = true);
    final key = await getApiKey();
    if (key == null) {
      if (mounted) setState(() => _generating = false);
      return;
    }
    try {
      final answers = List.generate(_questions.length, (i) {
        final sel = _picked[i].map((j) => _questions[i].options[j]).join('、');
        return 'Q${i + 1}: ${_questions[i].title}\nA: ${sel.isEmpty ? "未选" : sel}';
      }).join('\n');
      final extra = _extraCtrl.text.trim();
      final userMsg = '$answers\n\n补充说明：${extra.isEmpty ? "无" : extra}';

      final profile = await smartChat(key, [
        {
          'role': 'system',
          'content': '你是短视频IP定位专家。根据用户的问卷选择，生成一份简洁的【创作者IP档案】，'
              '格式严格如下（每项一行，信息不足就写"(待了解)"，不要瞎编）：\n'
              '- 身份背景：\n- 赛道与定位：\n- 目标人群：\n- 人设与镜头感：\n'
              '- 语气风格：\n- 禁忌：\n- 变现目标：\n- 当前痛点：\n'
              '只输出档案本身，不要多余的话。'
        },
        {'role': 'user', 'content': userMsg},
      ], taskType: 'complex_task');

      await Storage.saveProfile(profile);
      if (!mounted) return;
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ProfileEditPage(profile: profile, fromOnboarding: true)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
        setState(() => _generating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('初次见面，认识一下'),
        actions: [
          TextButton(
            onPressed: _generating ? null : _skip,
            child: const Text('跳过', style: TextStyle(fontSize: 15)),
          ),
        ],
      ),
      body: _generating
          ? const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('正在生成你的IP档案…'),
              ]),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text('选几项就好，30秒搞定。档案随时可以改，跳过也没关系，'
                    'AI会在交流中慢慢了解你。',
                    style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                const SizedBox(height: 12),
                for (var q = 0; q < _questions.length; q++) ...[
                  Text('${q + 1}. ${_questions[q].title}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < _questions[q].options.length; i++)
                        FilterChip(
                          label: Text(_questions[q].options[i],
                              style: const TextStyle(fontSize: 13)),
                          selected: _picked[q].contains(i),
                          onSelected: (_) => _toggle(q, i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _extraCtrl,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    isDense: true,
                    hintText: '有想补充的写这里（选填，比如：最想模仿的博主…）',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _generate,
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('生成我的IP档案'),
                ),
              ],
            ),
    );
  }
}

// ── 档案编辑/查看页（保持不变，两种来源的档案都在这里随时改）──
class ProfileEditPage extends StatefulWidget {
  final String profile;
  final bool fromOnboarding;
  const ProfileEditPage(
      {super.key, required this.profile, this.fromOnboarding = false});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.profile);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的IP档案'),
        leading: widget.fromOnboarding
            ? null
            : BackButton(onPressed: () => Navigator.pop(context)),
      ),
      body: Column(children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
              '这是AI对你的理解，之后所有生成都基于它。\n觉得哪里不对直接改，随时可以回来更新。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _ctrl,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration:
                  const InputDecoration(border: OutlineInputBorder()),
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
                Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => const AgentHome()));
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
