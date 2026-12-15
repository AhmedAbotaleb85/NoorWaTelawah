import 'dart:convert';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

class AzkarScreen extends StatefulWidget {
  final String title;
  final String fileName;

  const AzkarScreen({super.key, required this.title, required this.fileName});

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  List<Map<String, dynamic>> _azkar = [];

  @override
  void initState() {
    super.initState();
    loadAzkar();
  }

  Future<void> loadAzkar() async {
    final String response = await rootBundle.loadString(widget.fileName);
    final List<dynamic> data = json.decode(response);

    setState(() {
      _azkar = data.map<Map<String, dynamic>>((item) {
        int initialCount = int.tryParse(item['count'].toString()) ?? 1;
        return {...item, 'remaining': initialCount};
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bool isMorningAzkar =
        widget.title.contains('الصباح') || widget.title.contains('الاستيقاظ');
    final Color bgColor = isDarkMode
        ? const Color(0xFF111A18)
        : const Color(0xFFF6F7F2);
    final Color cardColor = isDarkMode ? const Color(0xFF1B2924) : Colors.white;
    final Color primaryColor = isDarkMode
        ? const Color(0xFF8DC9AD)
        : const Color(0xFF28745D);
    final Color accentColor = isMorningAzkar
        ? const Color(0xFFC88742)
        : primaryColor;
    final Color textColor = isDarkMode
        ? const Color(0xFFE5EEE8)
        : const Color(0xFF233B34);
    final Color mutedTextColor = isDarkMode
        ? const Color(0xFFAAB9B1)
        : const Color(0xFF78847F);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          widget.title,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: Column(
        children: [
          _azkar.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _azkar.length,
                    itemBuilder: (context, index) {
                      final zekr = _azkar[index];
                      final int remaining = zekr['remaining'] ?? 1;

                      return Card(
                        color: cardColor,
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isDarkMode
                                ? const Color(0xFF30423A)
                                : const Color(0xFFE9EDE7),
                          ),
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: remaining > 0
                              ? () => _decrementZekr(zekr)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  zekr['content'] ?? '',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: textColor,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (zekr['description'] != null &&
                                    zekr['description'].toString().isNotEmpty)
                                  Text(
                                    zekr['description'],
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: mutedTextColor,
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    ElevatedButton.icon(
                                      icon: Icon(
                                        remaining > 0
                                            ? Icons.repeat
                                            : Icons.check_circle_outline,
                                        color: remaining > 0
                                            ? (isDarkMode
                                                  ? const Color(0xFF153328)
                                                  : Colors.white)
                                            : primaryColor,
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: remaining > 0
                                            ? accentColor
                                            : (isDarkMode
                                                  ? const Color(0xFF294538)
                                                  : const Color(0xFFE8F0E9)),
                                        foregroundColor: remaining > 0
                                            ? (isDarkMode
                                                  ? const Color(0xFF153328)
                                                  : Colors.white)
                                            : primaryColor,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        elevation: 0,
                                      ),
                                      onPressed: remaining > 0
                                          ? () => _decrementZekr(zekr)
                                          : null,
                                      label: Text(
                                        remaining > 0
                                            ? "تكرار ($remaining)"
                                            : "تم ✔️",
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: remaining > 0
                                              ? (isDarkMode
                                                    ? const Color(0xFF153328)
                                                    : Colors.white)
                                              : primaryColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      "🔹 العدد الأصلي: ${zekr['count']}",
                                      style: TextStyle(
                                        color: mutedTextColor,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

          const AdBannerBar(),
        ],
      ),
    );
  }

  void _decrementZekr(Map<String, dynamic> zekr) {
    final int remaining = zekr['remaining'] ?? 1;
    if (remaining <= 0) return;

    setState(() {
      zekr['remaining'] = remaining - 1;
    });
  }
}
