import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../constants/app_colors.dart';
import '../../widgets/status_bar.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _isLoading = false;
  final List<Map<String, String>> _history = [];

  final _messages = <_Msg>[
    _Msg(
      text: "Hello! I'm your QLife AI assistant. How can I help you today?",
      isBot: true,
      time: DateTime.now(),
    ),
  ];

  // 🔑 ضع مفتاح Claude API هنا
  static const String _apiKey = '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';

  static const String _systemPrompt = '''
You are a health guidance assistant called "QLife Assistant". Your role is strictly limited to:

You CAN help with:
- Simple steps the person can do at home to relieve symptoms
- When they should visit a doctor, clinic, or emergency room based on symptom severity
- General tips for handling common symptoms

You CANNOT help with:
- Diagnosing any disease or medical condition
- Prescribing specific medications
- Answering questions unrelated to health

Important rules:
- Always respond in the same language the user writes in (Arabic or English)
- Be clear, direct, and concise
- Structure your response: first home steps, then when to see a doctor
- Always end with a brief note that you do not diagnose and do not replace a doctor
- If the question is outside your scope, politely decline
- If symptoms suggest a life-threatening emergency (chest pain, difficulty breathing, stroke), immediately tell the user to call 997

Tone: warm, clear, practical, and brief.
''';

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send(String text) {
    if (text.trim().isEmpty || _isLoading) return;
    final userText = text.trim();
    _controller.clear();

    setState(() {
      _messages.add(_Msg(text: userText, isBot: false, time: DateTime.now()));
      _isLoading = true;
    });
    _scrollToBottom();

    _history.add({'role': 'user', 'content': userText});
    _callClaude();
  }

  Future<void> _callClaude() async {
    try {
      // بناء قائمة الرسائل من التاريخ
      final messages = _history.map((m) => {
        'role': m['role'],
        'content': m['content'],
      }).toList();

      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': _apiKey,
          'anthropic-version': '2023-06-01',
        },
        body: jsonEncode({
          'model': 'claude-sonnet-4-20250514',
          'max_tokens': 1024,
          'system': _systemPrompt,
          'messages': messages,
        }),
      );

      debugPrint('STATUS: ${response.statusCode}');
      debugPrint('BODY: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final reply = data['content'][0]['text'] as String;
        _history.add({'role': 'assistant', 'content': reply});
        if (!mounted) return;
        setState(() {
          _messages.add(_Msg(text: reply, isBot: true, time: DateTime.now()));
          _isLoading = false;
        });
      } else {
        debugPrint('API ERROR: ${response.statusCode} - ${response.body}');
        _handleError('Error ${response.statusCode}: please try again.');
      }
    } catch (e) {
      debugPrint('EXCEPTION: $e');
      _handleError('Could not connect: $e');
    }
    _scrollToBottom();
  }

  void _handleError(String msg) {
    if (_history.isNotEmpty) _history.removeLast();
    if (!mounted) return;
    setState(() {
      _messages.add(_Msg(text: msg, isBot: true, time: DateTime.now()));
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gray50,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 56,
              width: double.infinity,
              color: AppColors.primaryTeal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  const Icon(Icons.smart_toy, size: 24, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text(
                    'Medical Assistant',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  ..._messages.map((m) => m.isBot ? _BotBubble(msg: m) : _UserBubble(msg: m)),
                  if (_isLoading) const _TypingIndicator(),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip(label: 'Symptom checker', onTap: () => _send('Symptom checker')),
                      _Chip(label: 'First aid tips', onTap: () => _send('First aid tips')),
                      _Chip(label: 'Medication info', onTap: () => _send('Medication info')),
                      _Chip(label: 'Find hospital', onTap: () => _send('Find hospital')),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppColors.borderGray)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.gray100,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _controller,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Type a message...',
                          hintStyle: TextStyle(fontSize: 16, color: AppColors.textGray),
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        style: const TextStyle(fontSize: 16),
                        onSubmitted: _send,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Material(
                    color: _isLoading ? AppColors.gray100 : AppColors.primaryTeal,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _isLoading ? null : () => _send(_controller.text),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.arrow_upward,
                          color: _isLoading ? AppColors.textGray : Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: AppColors.primaryTeal.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.smart_toy, size: 16, color: AppColors.primaryTeal),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16), topRight: Radius.circular(16),
                bottomLeft: Radius.circular(4), bottomRight: Radius.circular(16),
              ),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 3, offset: const Offset(0, 1))],
            ),
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final v = ((_ctrl.value * 3) - i).clamp(0.0, 1.0);
                  final bounce = v < 0.5 ? v * 2 : (1 - v) * 2;
                  return Transform.translate(
                    offset: Offset(0, -5 * bounce),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: 7, height: 7,
                      decoration: BoxDecoration(color: AppColors.primaryTeal.withOpacity(0.5), shape: BoxShape.circle),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Msg {
  final String text;
  final bool isBot;
  final DateTime time;
  _Msg({required this.text, required this.isBot, required this.time});
}

String _timeStr(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _BotBubble extends StatelessWidget {
  final _Msg msg;
  const _BotBubble({required this.msg});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: AppColors.primaryTeal.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(Icons.smart_toy, size: 16, color: AppColors.primaryTeal),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16), topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(4), bottomRight: Radius.circular(16),
                ),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 3, offset: const Offset(0, 1))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(msg.text, style: const TextStyle(fontSize: 14, color: AppColors.textDark, height: 1.5)),
                  const SizedBox(height: 4),
                  Text(_timeStr(msg.time), style: TextStyle(fontSize: 12, color: AppColors.gray400)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  final _Msg msg;
  const _UserBubble({required this.msg});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.primaryTeal,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16), topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16), bottomRight: Radius.circular(4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(msg.text, style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.5)),
                  const SizedBox(height: 4),
                  Text(_timeStr(msg.time), style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.7))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.borderGray),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: const TextStyle(fontSize: 14, color: AppColors.primaryTeal)),
      ),
    );
  }
}