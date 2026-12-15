import 'package:azkaralyoum/utils/notifications_helper.dart';
import 'package:azkaralyoum/utils/theme_controller.dart';
import 'package:azkaralyoum/widgets/ad_banner_bar.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({required this.themeController, super.key});

  final ThemeController themeController;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // حالة الإشعارات
  bool _notificationsEnabled = false;

  // ثوابت
  static const String _packageName = 'com.gdary.quran.noor';
  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=$_packageName';
  static const String _developerPageUrl =
      'https://play.google.com/store/apps/developer?id=Gdary';

  // ألوان التطبيق
  static const Color _bgDark = Color(0xFF111A18);
  static const Color _bgMedium = Color(0xFF1B2924);
  static const Color _bgLight = Color(0xFF30423A);

  @override
  void initState() {
    super.initState();
    _loadNotificationState();
  }

  Future<void> _loadNotificationState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? false;
    });
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لم يتم فتح الرابط'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _rateApp() async {
    // يفتح صفحة التطبيق على Google Play للتقييم
    final marketUri = Uri.parse('market://details?id=$_packageName');
    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri, mode: LaunchMode.externalApplication);
    } else {
      await _launchUrl(_playStoreUrl);
    }
  }

  Future<void> _updateApp() async {
    // يفتح صفحة التطبيق على Google Play للتحديث
    await _rateApp(); // نفس الرابط - Play Store يعرض التحديث لو موجود
  }

  Future<void> _moreApps() async {
    // يفتح صفحة المطور على Google Play
    final marketUri = Uri.parse('market://search?q=pub:Gdary');
    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri, mode: LaunchMode.externalApplication);
    } else {
      await _launchUrl(_developerPageUrl);
    }
  }

  Future<void> _shareApp() async {
    // مشاركة التطبيق
    await _launchUrl(
      'https://play.google.com/store/apps/details?id=$_packageName',
    );
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value) {
      await NotificationHelper.scheduleDailyNotifications();
      await prefs.setBool('notifications_enabled', true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ تم تفعيل إشعارات الأذكار'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      await NotificationHelper.cancelAllNotifications();
      await prefs.setBool('notifications_enabled', false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إيقاف إشعارات الأذكار'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
    if (mounted) {
      setState(() {
        _notificationsEnabled = value;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeController = widget.themeController;
    final isDarkMode = themeController.isDarkMode;
    final backgroundColor = isDarkMode ? _bgDark : const Color(0xFFF6F7F2);
    final appBarColor = isDarkMode ? _bgMedium : const Color(0xFFEAF0E9);
    final foregroundColor = isDarkMode ? Colors.white : const Color(0xFF233B34);
    final mutedForegroundColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.55)
        : const Color(0xFF78847F);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: appBarColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: foregroundColor),
        title: Text(
          'الإعدادات',
          style: TextStyle(
            color: isDarkMode ? Colors.amber : const Color(0xFF174E43),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDarkMode
                      ? const [_bgDark, _bgMedium, _bgLight]
                      : const [
                          Color(0xFFF6F7F2),
                          Color(0xFFEAF0E9),
                          Color(0xFFDCE8DF),
                        ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // ─── App Icon & Info ───
                  _buildAppHeader(),
                  const SizedBox(height: 28),

                  // ─── إعدادات عامة ───
                  _buildSectionTitle('إعدادات عامة'),
                  const SizedBox(height: 10),
                  _buildToggleTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'الوضع الداكن',
                    subtitle: 'تفعيل المظهر الداكن للتطبيق',
                    value: isDarkMode,
                    onChanged: themeController.setDarkMode,
                  ),
                  _buildToggleTile(
                    icon: Icons.notifications_active_outlined,
                    title: 'إشعارات الأذكار',
                    subtitle: 'تذكير يومي بنُورٌ وَتِلَاوَة ',
                    value: _notificationsEnabled,
                    onChanged: _toggleNotifications,
                  ),
                  const SizedBox(height: 24),

                  // ─── التطبيق ───
                  _buildSectionTitle('التطبيق'),
                  const SizedBox(height: 10),
                  _buildActionTile(
                    icon: Icons.system_update_outlined,
                    title: 'تحديث التطبيق',
                    subtitle: 'تحقق من وجود تحديثات جديدة',
                    iconColor: const Color(0xFF70B58D),
                    onTap: _updateApp,
                  ),
                  _buildActionTile(
                    icon: Icons.star_outline_rounded,
                    title: 'قيّم التطبيق',
                    subtitle: 'ساعدنا بتقييمك على Google Play ⭐',
                    iconColor: Colors.amber,
                    onTap: _rateApp,
                  ),
                  _buildActionTile(
                    icon: Icons.apps_outlined,
                    title: 'تطبيقاتنا الأخرى',
                    subtitle: 'استكشف باقي تطبيقاتنا',
                    iconColor: Colors.greenAccent,
                    onTap: _moreApps,
                  ),
                  _buildActionTile(
                    icon: Icons.share_outlined,
                    title: 'شارك التطبيق',
                    subtitle: 'شارك التطبيق مع أصدقائك',
                    iconColor: Colors.orangeAccent,
                    onTap: _shareApp,
                  ),
                  const SizedBox(height: 24),

                  // ─── معلومات ───
                  _buildSectionTitle('معلومات'),
                  const SizedBox(height: 10),
                  _buildInfoTile(
                    icon: Icons.info_outline,
                    title: 'الإصدار',
                    trailing: '1.1.0',
                  ),
                  const SizedBox(height: 30),

                  // ─── Footer ───
                  Center(
                    child: Text(
                      'أذكار اليوم © ${DateTime.now().year}',
                      style: TextStyle(
                        color: mutedForegroundColor.withValues(alpha: 0.7),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          // Banner Ad
          AdBannerBar(backgroundColor: backgroundColor),
        ],
      ),
    );
  }

  // ─── Widgets ───

  Widget _buildAppHeader() {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.amber.withValues(alpha: 0.2),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset(
              'assets/images/app_icon.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: BoxDecoration(
                  color: _bgMedium,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.mosque_outlined,
                  color: Colors.amber,
                  size: 48,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'أذكار اليوم',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'نُورٌ وَتِلَاوَة ',
          style: TextStyle(
            color: isDarkMode
                ? Colors.white.withValues(alpha: 0.5)
                : const Color(0xFF78847F),
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        title,
        style: TextStyle(
          color: isDarkMode ? Colors.amber.shade300 : const Color(0xFF28745D),
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode
        ? _bgMedium.withValues(alpha: 0.7)
        : Colors.white;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF233B34);
    final subtitleColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.5)
        : const Color(0xFF78847F);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: _bgLight.withValues(alpha: 0.15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          title: Text(
            title,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            subtitle,
            textAlign: TextAlign.right,
            style: TextStyle(color: subtitleColor, fontSize: 12),
          ),
          trailing: Icon(
            Icons.arrow_forward_ios,
            color: subtitleColor.withValues(alpha: 0.7),
            size: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildToggleTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode
        ? _bgMedium.withValues(alpha: 0.7)
        : Colors.white;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF233B34);
    final subtitleColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.5)
        : const Color(0xFF78847F);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: _bgLight.withValues(alpha: 0.15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.amber, size: 22),
          ),
          title: Text(
            title,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            subtitle,
            textAlign: TextAlign.right,
            style: TextStyle(color: subtitleColor, fontSize: 12),
          ),
          trailing: Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.amber,
            activeTrackColor: Colors.amber.withValues(alpha: 0.3),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String title,
    required String trailing,
  }) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode
        ? _bgMedium.withValues(alpha: 0.7)
        : Colors.white;
    final textColor = isDarkMode ? Colors.white : const Color(0xFF233B34);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: _bgLight.withValues(alpha: 0.15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color:
                  (isDarkMode
                          ? const Color(0xFF8DC9AD)
                          : const Color(0xFF4F8D70))
                      .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: isDarkMode
                  ? const Color(0xFF8DC9AD)
                  : const Color(0xFF4F8D70),
              size: 22,
            ),
          ),
          title: Text(
            title,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: Text(
            trailing,
            style: TextStyle(
              color: isDarkMode
                  ? Colors.white.withValues(alpha: 0.5)
                  : const Color(0xFF78847F),
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
