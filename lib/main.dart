import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fl_chart/fl_chart.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar', null);
  runApp(const MoodApp());
}

class MoodApp extends StatelessWidget {
  const MoodApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مراقب المزاج - العلاج النفسي',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        fontFamily: 'Arial',
      ),
      home: const HomePage(),
    );
  }
}

/// مستويات المزاج (1 سيء جداً -> 5 جيد جداً)
enum Mood { veryBad, bad, neutral, good, veryGood }

extension MoodX on Mood {
  int get value => index + 1;

  String get labelAr => switch (this) {
    Mood.veryBad => 'سيء جداً',
    Mood.bad => 'سيء',
    Mood.neutral => 'متوسط',
    Mood.good => 'جيد',
    Mood.veryGood => 'جيد جداً',
  };

  IconData get icon => switch (this) {
    Mood.veryBad => Icons.sentiment_very_dissatisfied,
    Mood.bad => Icons.sentiment_dissatisfied,
    Mood.neutral => Icons.sentiment_neutral,
    Mood.good => Icons.sentiment_satisfied,
    Mood.veryGood => Icons.sentiment_very_satisfied,
  };
}

/// خدمة تخزين محلي مبنية على shared_preferences
/// تحفظ خريطة: تاريخ (yyyy-MM-dd) -> قيمة المزاج 1..5
class MoodStore {
  static const _key = 'mood_by_day';

  Future<Map<String, int>> _loadRaw() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_key);
    if (raw == null) return {};
    return Map<String, int>.from(jsonDecode(raw));
  }

  Future<void> _saveRaw(Map<String, int> data) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_key, jsonEncode(data));
  }

  String _dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<int?> getForDay(DateTime date) async {
    final map = await _loadRaw();
    return map[_dateKey(date)];
  }

  Future<void> setForToday(Mood mood) async {
    final map = await _loadRaw();
    final key = _dateKey(DateTime.now());
    map[key] = mood.value;
    await _saveRaw(map);
  }

  /// إحضار نطاق أيام (مرتّب تصاعديًا)
  Future<List<(DateTime, int?)>> rangeDays({required int lastNDays}) async {
    final map = await _loadRaw();
    final now = DateTime.now();
    final start = now.subtract(Duration(days: lastNDays - 1));
    final out = <(DateTime, int?)>[];
    for (int i = 0; i < lastNDays; i++) {
      final day = DateTime(start.year, start.month, start.day + i);
      final key = DateFormat('yyyy-MM-dd').format(day);
      out.add((day, map[key]));
    }
    return out;
  }

  /// حذف كل البيانات (للاختبار)
  Future<void> clearAll() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_key);
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final store = MoodStore();
  int _chartSpan = 7; // 7 = أسبوع, 30 = شهر
  int? _todayMood;

  @override
  void initState() {
    super.initState();
    _loadToday();
  }

  Future<void> _loadToday() async {
    final v = await store.getForDay(DateTime.now());
    setState(() => _todayMood = v);
  }

  void _onPick(Mood mood) async {
    await store.setForToday(mood);
    await _loadToday();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('تم حفظ المزاج: ${mood.labelAr}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('راقب مزاجك'),
        actions: [
          PopupMenuButton<int>(
            itemBuilder: (c) => [
              const PopupMenuItem(value: 7, child: Text('الأسبوع')),
              const PopupMenuItem(value: 30, child: Text('الشهر')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: -1, child: Text('حذف كل البيانات')),
            ],
            onSelected: (v) async {
              if (v == -1) {
                await store.clearAll();
                await _loadToday();
                setState(() {});
              } else {
                setState(() => _chartSpan = v);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // كارت اختيار مزاج اليوم
          Card(
            elevation: 0,
            color: cs.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'كيف تشعر اليوم؟',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    children: Mood.values.map((m) {
                      final selected = _todayMood == m.value;
                      return ChoiceChip(
                        selected: selected,
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(m.icon),
                            const SizedBox(width: 6),
                            Text(m.labelAr),
                          ],
                        ),
                        onSelected: (_) => _onPick(m),
                      );
                    }).toList(),
                  ),
                  if (_todayMood != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'تم اختيار: ${Mood.values[_todayMood! - 1].labelAr}',
                        style: TextStyle(color: cs.primary),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<(DateTime, int?)>>(
            future: store.rangeDays(lastNDays: _chartSpan),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final data = snap.data!;
              return Column(
                children: [
                  MoodChart(
                    items: data,
                    spanLabel: _chartSpan == 7 ? 'الأسبوع' : 'الشهر',
                  ),
                  const SizedBox(height: 16),
                  MoodStatistics(items: data),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// ويدجت الرسم البياني (أعمدة) للأسبوع/الشهر
class MoodChart extends StatelessWidget {
  final List<(DateTime, int?)> items; // تاريخ + قيمة أو null
  final String spanLabel;
  const MoodChart({super.key, required this.items, required this.spanLabel});

  Widget _buildLegendItem(String label, Color color, BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ألوان حديثة ومتدرجة للمزاج
  Color _getMoodColor(double value) {
    switch (value.toInt()) {
      case 0:
        return Colors.grey.shade300;
      case 1:
        return const Color(0xFFE57373); // أحمر فاتح
      case 2:
        return const Color(0xFFFF8A65); // برتقالي محمر
      case 3:
        return const Color(0xFFFFB74D); // برتقالي ذهبي
      case 4:
        return const Color(0xFF81C784); // أخضر فاتح
      case 5:
        return const Color(0xFF4CAF50); // أخضر زاهي
      default:
        return Colors.grey.shade300;
    }
  }

  // تدرج لوني للأعمدة
  LinearGradient _getMoodGradient(double value) {
    final color = _getMoodColor(value);
    return LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [color.withOpacity(0.7), color],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final bars = <BarChartRodData>[];
    final groups = <BarChartGroupData>[];
    for (int i = 0; i < items.length; i++) {
      final (_, v) = items[i];
      final y = (v ?? 0).toDouble();
      bars.clear();
      bars.add(
        BarChartRodData(
          toY: y,
          width: 18, // عرض أكبر للأعمدة
          borderRadius: BorderRadius.circular(8), // زوايا أكثر استدارة
          gradient: _getMoodGradient(y),
          borderSide: BorderSide(
            color: _getMoodColor(y).withOpacity(0.3),
            width: 1,
          ),
        ),
      );
      groups.add(BarChartGroupData(x: i, barRods: List.from(bars)));
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.surfaceContainerHighest,
            cs.surfaceContainerHighest.withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: cs.shadow.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(Icons.analytics_outlined, color: cs.primary, size: 24),
                Text(
                  'مخطط المزاج ($spanLabel)',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 280,
              child: BarChart(
                BarChartData(
                  maxY: 5.5, // مساحة إضافية في الأعلى
                  minY: 0,
                  gridData: FlGridData(
                    show: true,
                    horizontalInterval: 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: cs.outline.withOpacity(0.2),
                        strokeWidth: 1,
                        dashArray: [5, 5],
                      );
                    },
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 35,
                        interval: 1,
                        getTitlesWidget: (v, meta) {
                          if (v % 1 != 0 || v == 0)
                            return const SizedBox.shrink();
                          final moodLabels = [
                            '',
                            'سيء جداً',
                            'سيء',
                            'متوسط',
                            'جيد',
                            'ممتاز',
                          ];
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              v.toInt() <= 5 ? moodLabels[v.toInt()] : '',
                              style: TextStyle(
                                fontSize: 9,
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= items.length) {
                            return const SizedBox.shrink();
                          }
                          final date = items[i].$1;
                          final isToday =
                              DateFormat('yyyy-MM-dd').format(date) ==
                              DateFormat('yyyy-MM-dd').format(DateTime.now());

                          return Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Text(
                              DateFormat('d').format(date),
                              style: TextStyle(
                                fontSize: 10,
                                color: isToday
                                    ? cs.primary
                                    : cs.onSurfaceVariant,
                                fontWeight: isToday
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: groups,
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) =>
                          cs.inverseSurface.withOpacity(0.9),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final date = items[group.x].$1;
                        final value = rod.toY.toInt();
                        final moodLabels = [
                          'لا يوجد',
                          'سيء جداً',
                          'سيء',
                          'متوسط',
                          'جيد',
                          'ممتاز',
                        ];

                        return BarTooltipItem(
                          '${DateFormat('dd/MM').format(date)}\n${moodLabels[value]}',
                          TextStyle(
                            color: cs.onInverseSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainer.withOpacity(0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'مقياس المزاج',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildLegendItem(
                        'ممتاز',
                        const Color(0xFF4CAF50),
                        context,
                      ),
                      _buildLegendItem('جيد', const Color(0xFF81C784), context),
                      _buildLegendItem(
                        'متوسط',
                        const Color(0xFFFFB74D),
                        context,
                      ),
                      _buildLegendItem('سيء', const Color(0xFFFF8A65), context),
                      _buildLegendItem(
                        'سيء جداً',
                        const Color(0xFFE57373),
                        context,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '* الأيام الفارغة تظهر باللون الرمادي',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant.withOpacity(0.7),
                      fontStyle: FontStyle.italic,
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

/// ويدجت إحصائيات المزاج
class MoodStatistics extends StatelessWidget {
  final List<(DateTime, int?)> items;
  const MoodStatistics({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // حساب الإحصائيات
    final validMoods = items
        .where((item) => item.$2 != null)
        .map((item) => item.$2!);

    if (validMoods.isEmpty) {
      return Card(
        elevation: 0,
        color: cs.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('الإحصائيات', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text('لا توجد بيانات كافية لإظهار الإحصائيات'),
            ],
          ),
        ),
      );
    }

    final totalDays = validMoods.length;
    final averageMood = validMoods.reduce((a, b) => a + b) / totalDays;
    final bestDay = validMoods.reduce((a, b) => a > b ? a : b);
    final worstDay = validMoods.reduce((a, b) => a < b ? a : b);

    return Card(
      elevation: 0,
      color: cs.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('الإحصائيات', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(averageMood.toStringAsFixed(1)),
                const Text('المعدل العام:'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(Mood.values[bestDay - 1].labelAr),
                const Text('أفضل مزاج:'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(Mood.values[worstDay - 1].labelAr),
                const Text('أسوأ مزاج:'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(totalDays.toString()),
                const Text('عدد الأيام المسجلة:'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
