import 'dart:math';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen>
    with TickerProviderStateMixin {
  int _count = 0;
  int _rounds = 0;
  int _selectedTargetIndex = 0;
  int _selectedZekrIndex = 0;

  int _customTarget = 33;
  final List<int> _presetTargets = [33, 99, 100, 1000, -1, 33];
  static const List<String> _azkar = [
    'سُبْحَانَ اللهِ',
    'الْحَمْدُ لِلَّهِ',
    'لَا إِلَهَ إِلَّا اللهُ',
    'اللهُ أَكْبَرُ',
    'سُبْحَانَ اللهِ وَبِحَمْدِهِ',
    'سُبْحَانَ اللهِ الْعَظِيمِ',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللهِ',
    'أَسْتَغْفِرُ اللهَ الْعَظِيمَ',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
    'رَبِّ اغْفِرْ لِي وَلِوَالِدَيَّ',
    'حَسْبِيَ اللهُ وَنِعْمَ الْوَكِيلُ',
    'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ',
    'ذِكْرٌ حُرٌّ',
  ];

  int get _currentTarget => _presetTargets[_selectedTargetIndex];
  bool get _isInfinite => _currentTarget == -1;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _countAnimController;
  late Animation<double> _countAnimation;

  bool get _isDarkMode => Theme.of(context).brightness == Brightness.dark;
  Color get _bgDark =>
      _isDarkMode ? const Color(0xFF111A18) : const Color(0xFFF6F7F2);
  Color get _bgMedium => _isDarkMode ? const Color(0xFF1B2924) : Colors.white;
  Color get _bgLight =>
      _isDarkMode ? const Color(0xFF30423A) : const Color(0xFFEAF0E9);
  Color get _accentColor =>
      _isDarkMode ? const Color(0xFF8DC9AD) : const Color(0xFF28745D);
  Color get _accentLight =>
      _isDarkMode ? const Color(0xFFA9D9BE) : const Color(0xFF4F8D70);
  Color get _ringBg =>
      _isDarkMode ? const Color(0xFF30423A) : const Color(0xFFDCE8DF);
  Color get _textMuted =>
      _isDarkMode ? const Color(0xFFAAB9B1) : const Color(0xFF78847F);
  Color get _textPrimary =>
      _isDarkMode ? const Color(0xFFE5EEE8) : const Color(0xFF233B34);
  Color get _counterColor =>
      _isDarkMode ? const Color(0xFF153328) : const Color(0xFF174E43);

  @override
  void initState() {
    super.initState();
    _loadState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _countAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _countAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _countAnimController, curve: Curves.easeOut),
    );
    _countAnimController.value = 1.0;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _countAnimController.dispose();
    super.dispose();
  }

  // ─── State Persistence ───
  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final storedTargetIndex = prefs.getInt('tasbih_target_index');
    final savedTargetIndex = storedTargetIndex ?? 0;
    final isLegacyTargetIndex =
        storedTargetIndex != null &&
        prefs.getInt('tasbih_target_layout_version') == null;
    final targetIndex = isLegacyTargetIndex
        ? switch (savedTargetIndex) {
            0 => 5,
            1 => 2,
            2 => 4,
            _ => 0,
          }
        : savedTargetIndex.clamp(0, _presetTargets.length - 1).toInt();
    final customTarget = prefs.getInt('tasbih_custom_target') ?? 33;
    setState(() {
      _count = prefs.getInt('tasbih_count') ?? 0;
      _rounds = prefs.getInt('tasbih_rounds') ?? 0;
      _selectedTargetIndex = targetIndex;
      _selectedZekrIndex = (prefs.getInt('tasbih_zekr_index') ?? 0)
          .clamp(0, _azkar.length - 1)
          .toInt();
      _customTarget = customTarget;
      _presetTargets[5] = customTarget;
    });
    await prefs.setInt('tasbih_target_layout_version', 1);
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('tasbih_count', _count);
    await prefs.setInt('tasbih_rounds', _rounds);
    await prefs.setInt('tasbih_target_index', _selectedTargetIndex);
    await prefs.setInt('tasbih_custom_target', _customTarget);
    await prefs.setInt('tasbih_target_layout_version', 1);
    await prefs.setInt('tasbih_zekr_index', _selectedZekrIndex);
  }

  // ─── Actions ───
  void _increment() {
    HapticFeedback.lightImpact();
    setState(() {
      _count++;
      if (!_isInfinite && _count >= _currentTarget) {
        _rounds++;
        _count = 0;
        HapticFeedback.heavyImpact();
      }
    });
    _saveState();
    _pulseController.forward().then((_) => _pulseController.reverse());
    _countAnimController.reset();
    _countAnimController.forward();
  }

  void _reset() {
    HapticFeedback.mediumImpact();
    setState(() {
      _count = 0;
      _rounds = 0;
    });
    _saveState();
  }

  void _undo() {
    if (_count == 0) {
      if (_isInfinite || _rounds == 0) return;
      setState(() {
        _rounds--;
        _count = _currentTarget - 1;
      });
    } else {
      setState(() => _count--);
    }
    HapticFeedback.selectionClick();
    _saveState();
  }

  void _selectZekr(int index) {
    if (_selectedZekrIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedZekrIndex = index;
      _count = 0;
      _rounds = 0;
    });
    _saveState();
  }

  void _selectTarget(int index) {
    if (index == 5) {
      _showCustomTargetDialog();
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _selectedTargetIndex = index;
      _count = 0;
      _rounds = 0;
    });
    _saveState();
  }

  Future<void> _showCustomTargetDialog() async {
    final controller = TextEditingController(text: _customTarget.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) {
        final isDarkMode = Theme.of(ctx).brightness == Brightness.dark;
        final accentColor = isDarkMode
            ? const Color(0xFF8DC9AD)
            : const Color(0xFF28745D);
        final mutedTextColor = isDarkMode
            ? const Color(0xFFAAB9B1)
            : const Color(0xFF78847F);

        return AlertDialog(
          backgroundColor: isDarkMode ? const Color(0xFF1B2924) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'أدخل الهدف',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: isDarkMode
                  ? const Color(0xFFE5EEE8)
                  : const Color(0xFF233B34),
              fontSize: 18,
            ),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            autofocus: true,
            style: TextStyle(
              color: isDarkMode
                  ? const Color(0xFFE5EEE8)
                  : const Color(0xFF233B34),
              fontSize: 22,
            ),
            decoration: InputDecoration(
              hintText: 'مثال: 33',
              hintStyle: TextStyle(
                color: mutedTextColor.withValues(alpha: 0.7),
              ),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: accentColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: isDarkMode
                      ? const Color(0xFFA9D9BE)
                      : const Color(0xFF4F8D70),
                  width: 2,
                ),
              ),
            ),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('إلغاء', style: TextStyle(color: mutedTextColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: isDarkMode
                    ? const Color(0xFF153328)
                    : Colors.white,
              ),
              onPressed: () {
                final val = int.tryParse(controller.text);
                if (val != null && val > 0) {
                  Navigator.pop(ctx, val);
                }
              },
              child: const Text(
                'تأكيد',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (result != null) {
      setState(() {
        _customTarget = result;
        _presetTargets[5] = result;
        _selectedTargetIndex = 5;
        _count = 0;
        _rounds = 0;
      });
      _saveState();
    }
  }

  // ─── Helpers ───
  String _toArabicNumerals(int number) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number.toString().split('').map((d) {
      final idx = int.tryParse(d);
      return idx != null ? arabicDigits[idx] : d;
    }).join();
  }

  double get _progress {
    if (_isInfinite) return 0.0;
    if (_currentTarget <= 0) return 0.0;
    return _count / _currentTarget;
  }

  // ─── Build ───
  @override
  Widget build(BuildContext context) {
    final backgroundColor = _bgDark;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: _isDarkMode ? _bgMedium : _accentColor,
        elevation: 0,
        foregroundColor: _isDarkMode ? _accentColor : Colors.white,
        title: const Text(
          'المسبحة',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 14, bottom: 20),
              child: Column(
                children: [
                  _buildZekrSelector(),
                  const SizedBox(height: 16),
                  _buildZekrCard(),
                  const SizedBox(height: 28),
                  GestureDetector(onTap: _increment, child: _buildCounter()),
                  const SizedBox(height: 12),
                  _buildBottomInfo(),
                  const SizedBox(height: 16),
                  _buildTargetSelector(),
                  const SizedBox(height: 18),
                  _buildActions(),
                ],
              ),
            ),
          ),
          AdBannerBar(backgroundColor: backgroundColor),
        ],
      ),
    );
  }

  Widget _buildZekrSelector() {
    return SizedBox(
      height: 44,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          scrollDirection: Axis.horizontal,
          itemCount: _azkar.length,
          separatorBuilder: (context, index) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final isSelected = _selectedZekrIndex == index;
            return ChoiceChip(
              label: Text(_azkar[index]),
              selected: isSelected,
              onSelected: (_) => _selectZekr(index),
              showCheckmark: false,
              backgroundColor: _bgMedium,
              selectedColor: _accentColor,
              side: BorderSide(color: isSelected ? _accentColor : _bgLight),
              shape: const StadiumBorder(),
              labelStyle: TextStyle(
                color: isSelected
                    ? (_isDarkMode ? const Color(0xFF153328) : Colors.white)
                    : _textPrimary,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            );
          },
        ),
      ),
    );
  }

  Widget _buildZekrCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 22),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _bgMedium,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _accentLight, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _accentLight.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: _bgLight),
        ),
        child: Text(
          _azkar[_selectedZekrIndex],
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 25,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildActionButton(
          icon: Icons.undo_rounded,
          tooltip: 'تراجع عن آخر تسبيحة',
          onPressed: _undo,
        ),
        const SizedBox(width: 18),
        _buildActionButton(
          icon: Icons.restart_alt_rounded,
          tooltip: 'إعادة التصفير',
          onPressed: _reset,
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: _bgMedium,
      shape: CircleBorder(side: BorderSide(color: _bgLight, width: 1.4)),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, color: _accentColor, size: 28),
        constraints: const BoxConstraints.tightFor(width: 58, height: 58),
      ),
    );
  }

  Widget _buildTargetSelector() {
    const labels = ['٣٣', '٩٩', '١٠٠', '١٠٠٠', 'مفتوح', 'مخصص'];
    const targetIndexes = [0, 1, 2, 3, 4, 5];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final targetIndex = targetIndexes[index];
          final isSelected = _selectedTargetIndex == targetIndex;
          return ChoiceChip(
            label: Text(labels[index]),
            selected: isSelected,
            onSelected: (_) => _selectTarget(targetIndex),
            showCheckmark: false,
            backgroundColor: _bgMedium,
            selectedColor: _accentColor,
            side: BorderSide(color: isSelected ? _accentColor : _bgLight),
            shape: const StadiumBorder(),
            labelStyle: TextStyle(
              color: isSelected
                  ? (_isDarkMode ? const Color(0xFF153328) : Colors.white)
                  : _textPrimary,
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 11),
          );
        },
      ),
    );
  }

  Widget _buildCounter() {
    final size = min(MediaQuery.of(context).size.width * 0.76, 310.0);
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(scale: _pulseAnimation.value, child: child);
      },
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _TasbihRingPainter(
            progress: _progress,
            ringColor: _accentColor,
            ringBgColor: _ringBg,
            dotColor: _accentLight,
            isInfinite: _isInfinite,
          ),
          child: Center(
            child: Container(
              width: size * 0.80,
              height: size * 0.80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _counterColor,
                boxShadow: [
                  BoxShadow(
                    color: _counterColor.withValues(alpha: 0.22),
                    blurRadius: 24,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _countAnimation,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _countAnimation.value,
                        child: Transform.translate(
                          offset: Offset(0, 10 * (1 - _countAnimation.value)),
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      _toArabicNumerals(_count),
                      style: TextStyle(
                        color: const Color(0xFFFFF5E9),
                        fontSize: _count > 999 ? 44 : 60,
                        fontWeight: FontWeight.bold,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _isInfinite
                        ? 'تسبيح مفتوح'
                        : 'من ${_toArabicNumerals(_currentTarget)}',
                    style: const TextStyle(
                      color: Color(0xFFE7CDB5),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomInfo() {
    return Text(
      'الدورات: ${_toArabicNumerals(_rounds)}',
      style: TextStyle(color: _textMuted, fontSize: 15),
    );
  }
}

// ─── Custom Painter for the ring ───
class _TasbihRingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;
  final Color ringBgColor;
  final Color dotColor;
  final bool isInfinite;

  _TasbihRingPainter({
    required this.progress,
    required this.ringColor,
    required this.ringBgColor,
    required this.dotColor,
    required this.isInfinite,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const strokeWidth = 14.0;

    // Background ring
    final bgPaint = Paint()
      ..color = ringBgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    if (!isInfinite && progress > 0) {
      // Progress arc
      final progressPaint = Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final sweepAngle = 2 * pi * progress;
      const startAngle = -pi / 2;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle,
        sweepAngle,
        false,
        progressPaint,
      );

      // Dot at progress tip
      if (progress > 0.01) {
        final dotAngle = startAngle + sweepAngle;
        final dotCenter = Offset(
          center.dx + (radius - strokeWidth / 2) * cos(dotAngle),
          center.dy + (radius - strokeWidth / 2) * sin(dotAngle),
        );

        final dotPaint = Paint()
          ..color = dotColor
          ..style = PaintingStyle.fill;

        canvas.drawCircle(dotCenter, strokeWidth / 2 + 2, dotPaint);
      }
    }

    // Outer subtle ring
    final outerRingPaint = Paint()
      ..color = ringBgColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, radius, outerRingPaint);
  }

  @override
  bool shouldRepaint(covariant _TasbihRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isInfinite != isInfinite ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.ringBgColor != ringBgColor ||
        oldDelegate.dotColor != dotColor;
  }
}
