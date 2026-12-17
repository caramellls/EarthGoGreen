import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class _QuizQuestion {
  const _QuizQuestion({
    required this.question,
    required this.options,
    required this.correct,
    required this.explanation,
  });

  final L10nText question;
  final List<L10nText> options;
  final int correct;
  final L10nText explanation;
}

class L10nText {
  const L10nText(this.id, this.en);

  final String id;
  final String en;

  String get(String locale) => locale == 'en' ? en : id;
}

const _questions = <_QuizQuestion>[
  _QuizQuestion(
    question: L10nText(
      'Sampah kulit pisang sebaiknya masuk ke kategori apa?',
      'Which category should a banana peel go into?',
    ),
    options: [
      L10nText('Organik', 'Organic'),
      L10nText('Residu', 'Residual'),
      L10nText('B3', 'Hazardous'),
      L10nText('Anorganik daur ulang', 'Recyclable inorganic'),
    ],
    correct: 0,
    explanation: L10nText(
      'Kulit pisang mudah terurai secara alami, jadi termasuk sampah organik dan bisa dikompos.',
      'A banana peel breaks down naturally, so it is organic waste and can be composted.',
    ),
  ),
  _QuizQuestion(
    question: L10nText(
      'Botol plastik PET paling tepat diolah dengan cara?',
      'What is the best way to handle a PET plastic bottle?',
    ),
    options: [
      L10nText('Dibakar di halaman', 'Burn it in the yard'),
      L10nText('Dibuang ke sungai', 'Throw it in a river'),
      L10nText('Dibersihkan lalu disetor', 'Clean it and drop it off'),
      L10nText('Dikubur bersama tanah', 'Bury it in soil'),
    ],
    correct: 2,
    explanation: L10nText(
      'Botol PET yang bersih bisa didaur ulang menjadi produk baru. Membakar plastik menghasilkan asap berbahaya.',
      'Clean PET bottles can be recycled into new products. Burning plastic releases harmful smoke.',
    ),
  ),
  _QuizQuestion(
    question: L10nText(
      'Baterai bekas termasuk limbah apa?',
      'What kind of waste are used batteries?',
    ),
    options: [
      L10nText('Organik', 'Organic'),
      L10nText('B3 atau berbahaya', 'B3 or hazardous'),
      L10nText('Residu biasa', 'Ordinary residual'),
      L10nText('Anorganik guna ulang', 'Reusable inorganic'),
    ],
    correct: 1,
    explanation: L10nText(
      'Baterai mengandung logam dan elektrolit berbahaya. Simpan aman dan serahkan ke drop point B3, jangan dibongkar.',
      'Batteries contain hazardous metals and electrolytes. Store them safely and take them to a B3 drop point; never open them.',
    ),
  ),
  _QuizQuestion(
    question: L10nText(
      'Sebelum menyetor botol ke bank sampah, apa yang perlu dilakukan?',
      'Before dropping bottles at a waste bank, what should you do?',
    ),
    options: [
      L10nText('Dibiarkan kotor apa adanya', 'Leave them dirty as they are'),
      L10nText(
        'Dibilas, dikeringkan, dan dipilah',
        'Rinse, dry, and sort them',
      ),
      L10nText('Dicampur semua jenis', 'Mix every type together'),
      L10nText('Dipotong kecil-kecil', 'Cut them into tiny pieces'),
    ],
    correct: 1,
    explanation: L10nText(
      'Bilas dan keringkan wadah agar tidak berbau, lalu pilah sesuai jenisnya supaya mudah diolah.',
      'Rinse and dry containers to prevent odors, then sort by type so they are easier to process.',
    ),
  ),
  _QuizQuestion(
    question: L10nText(
      'Sampah yang tidak bisa didaur ulang dan tidak mudah terurai disebut?',
      'Waste that cannot be recycled and does not break down easily is called?',
    ),
    options: [
      L10nText('Organik', 'Organic'),
      L10nText('Kompos', 'Compost'),
      L10nText('Residu', 'Residual'),
      L10nText('Guna ulang', 'Reusable'),
    ],
    correct: 2,
    explanation: L10nText(
      'Residu adalah sisa yang sulit didaur ulang, misalnya puntung rokok atau styrofoam kotor.',
      'Residual waste is hard to recycle, such as cigarette butts or dirty styrofoam.',
    ),
  ),
];

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final FlutterTts _tts = FlutterTts();
  int _index = 0;
  int? _selected;
  int _score = 0;
  bool _done = false;
  bool _speaking = false;
  int _best = 0;
  String _locale = 'id';

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadBest();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = L10n.of(context).languageCode;
    if (locale != _locale) {
      _locale = locale;
      _configureTts();
    }
  }

  Future<void> _initTts() async {
    await _configureTts();
    if (mounted) _speakQuestion();
  }

  Future<void> _configureTts() async {
    try {
      await _tts.setLanguage(_locale == 'en' ? 'en-US' : 'id-ID');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      // TTS is optional; the quiz stays fully usable without it.
    }
  }

  Future<void> _loadBest() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _best = prefs.getInt('quiz_best') ?? 0);
    }
  }

  _QuizQuestion get _question => _questions[_index];

  String _questionText() {
    final q = _question;
    final options = q.options
        .asMap()
        .entries
        .map((entry) => '${entry.key + 1}. ${entry.value.get(_locale)}')
        .join('. ');
    return '${q.question.get(_locale)} $options';
  }

  Future<void> _speakQuestion() async {
    if (_done) return;
    await _speak(_questionText());
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.stop();
      setState(() => _speaking = true);
      await _tts.speak(text);
    } catch (_) {
      // Ignore TTS failures.
    } finally {
      if (mounted) setState(() => _speaking = false);
    }
  }

  Future<void> _pick(int index) async {
    if (_selected != null) return;
    setState(() {
      _selected = index;
      if (index == _question.correct) _score++;
    });
    await _speak(_question.explanation.get(_locale));
  }

  Future<void> _next() async {
    if (_index + 1 >= _questions.length) {
      setState(() => _done = true);
      if (_score > _best) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('quiz_best', _score);
        if (mounted) setState(() => _best = _score);
      }
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
    await _speakQuestion();
  }

  void _restart() {
    setState(() {
      _index = 0;
      _selected = null;
      _score = 0;
      _done = false;
    });
    _speakQuestion();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('quizTitle')),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          if (!_done)
            IconButton(
              tooltip: l.t('listenAloud'),
              onPressed: _speaking ? null : _speakQuestion,
              icon: Icon(
                _speaking ? Icons.volume_up_rounded : Icons.volume_up_outlined,
              ),
            ),
        ],
      ),
      body: _done ? _buildResult(context) : _buildQuestion(context, theme),
    );
  }

  Widget _buildQuestion(BuildContext context, ThemeData theme) {
    final l = L10n.of(context);
    final q = _question;
    final answered = _selected != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: (_index + 1) / _questions.length,
                  minHeight: 7,
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              l
                  .t('questionOf')
                  .replaceFirst('{n}', '${_index + 1}')
                  .replaceFirst('{total}', '${_questions.length}'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Reveal(
          key: ValueKey('q-$_index'),
          child: SoftCard(
            padding: const EdgeInsets.all(20),
            radius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.quiz_rounded,
                        color: theme.colorScheme.primary,
                        size: 21,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _speaking ? null : _speakQuestion,
                      icon: const Icon(Icons.volume_up_rounded),
                      tooltip: l.t('listenAloud'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  q.question.get(_locale),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < q.options.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _OptionTile(
              index: index,
              text: q.options[index].get(_locale),
              state: !answered
                  ? _OptionState.idle
                  : index == q.correct
                  ? _OptionState.correct
                  : index == _selected
                  ? _OptionState.wrong
                  : _OptionState.idle,
              onTap: answered ? null : () => _pick(index),
            ),
          ),
        if (answered) ...[
          const SizedBox(height: 4),
          SoftCard(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _selected == q.correct
                          ? Icons.check_circle_rounded
                          : Icons.info_rounded,
                      size: 19,
                      color: _selected == q.correct
                          ? AppColors.leaf
                          : const Color(0xFFC0392B),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _selected == q.correct
                          ? l.t('quizCorrect')
                          : l.t('quizWrong'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _speak(q.explanation.get(_locale)),
                      icon: const Icon(Icons.volume_up_rounded, size: 20),
                      tooltip: l.t('listenAloud'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  q.explanation.get(_locale),
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.55,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _next,
            child: Text(
              _index + 1 >= _questions.length
                  ? l.t('seeResult')
                  : l.t('nextQuestion'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResult(BuildContext context) {
    final l = L10n.of(context);
    final theme = Theme.of(context);
    final perfect = _score == _questions.length;
    final message = perfect
        ? l.t('quizPerfect')
        : _score >= 3
        ? l.t('quizGood')
        : l.t('quizTryAgain');
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Reveal(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.forest, AppColors.forestDeep],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$_score',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: AppColors.lime,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l.t('quizResultTitle'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l
                      .t('quizScoreText')
                      .replaceFirst('{score}', '$_score')
                      .replaceFirst('{total}', '${_questions.length}'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.75),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l.t('quizBest').replaceFirst('{score}', '$_best'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.lime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _restart,
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: Text(l.t('playAgain')),
        ),
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.index,
    required this.text,
    required this.state,
    this.onTap,
  });

  final int index;
  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCorrect = state == _OptionState.correct;
    final isWrong = state == _OptionState.wrong;
    final color = isCorrect
        ? AppColors.leaf
        : isWrong
        ? const Color(0xFFC0392B)
        : theme.colorScheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isCorrect || isWrong
                ? color.withValues(alpha: 0.09)
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCorrect || isWrong
                  ? color.withValues(alpha: 0.5)
                  : theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  String.fromCharCode(65 + index),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
              if (isCorrect)
                Icon(Icons.check_circle_rounded, size: 20, color: color),
              if (isWrong) Icon(Icons.cancel_rounded, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
