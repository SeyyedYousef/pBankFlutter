import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/store_compliance_policy.dart';
import '../../../shared/ui/pbank_tokens.dart';

class _NotifItem {
  _NotifItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.tagFa,
    required this.timeFa,
    required this.dateGroup,
    this.amountFa,
    this.isPositive = true,
    this.isRead = true,
  });

  final String id;
  final String category; // 'deposit' | 'withdraw' | 'security'
  final String title;
  final String body;
  final String tagFa;
  final String timeFa;
  final String dateGroup;
  final String? amountFa;
  final bool isPositive;
  bool isRead;
}

/// Ultra-Minimal 100/100 `حساب من` (`ProfileScreen`) and all sub-branches.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.wallet,
    required this.selectedThemeIndex,
    required this.onSelectThemeIndex,
    required this.onOpenKyc,
    required this.onOpenWhiteCard,
    required this.onOpenPremium,
    this.selectedFontScalePercent = 100,
    this.onSelectFontScalePercent,
    this.transactions = const <TransactionRecordEntity>[],
    this.whiteCardBuilder,
    this.kycHubBuilder,
    this.onOpenQr,
    this.onSubViewChanged,
    this.balanceHidden = false,
    this.onToggleBalanceHidden,
    this.activeDevices = const <ActiveDeviceSessionEntity>[],
    this.twoFactorEnabled = true,
    this.biometricUnlockEnabled = true,
    this.screenshotProtectionEnabled = true,
    this.onUpdateProfile,
    this.onUpdateAvatar,
    this.onToggleSecurityFlag,
    this.onToggleDeviceTransfer,
    this.onRevokeDevice,
    this.onRevokeAllOtherDevices,
    this.onSignOut,
    this.premiumSettings = const PremiumSettingsEntity(),
  });

  final WalletAccountEntity wallet;
  final PremiumSettingsEntity premiumSettings;
  final List<TransactionRecordEntity> transactions;
  final int selectedThemeIndex; // 0 = light, 1 = dark, 2 = amoled
  final ValueChanged<int> onSelectThemeIndex;
  final int selectedFontScalePercent; // 90 | 100 | 110 | 120
  final ValueChanged<int>? onSelectFontScalePercent;
  final VoidCallback onOpenKyc;
  final VoidCallback onOpenWhiteCard;
  final VoidCallback onOpenPremium;
  final WidgetBuilder? whiteCardBuilder;
  final WidgetBuilder? kycHubBuilder;
  final VoidCallback? onOpenQr;
  final ValueChanged<bool>? onSubViewChanged;
  final bool balanceHidden;
  final VoidCallback? onToggleBalanceHidden;
  final List<ActiveDeviceSessionEntity> activeDevices;
  final bool twoFactorEnabled;
  final bool biometricUnlockEnabled;
  final bool screenshotProtectionEnabled;
  final void Function({String? fullNameDari, String? pbankAlias, String? bioDari})?
      onUpdateProfile;
  final ValueChanged<String>? onUpdateAvatar;
  final void Function({bool? twoFactor, bool? biometric, bool? screenshotGuard})?
      onToggleSecurityFlag;
  final ValueChanged<String>? onToggleDeviceTransfer;
  final ValueChanged<String>? onRevokeDevice;
  final VoidCallback? onRevokeAllOtherDevices;
  final VoidCallback? onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _subView = 'main';
  bool _showAvatarPicker = false;
  bool _savedBioToast = false;
  bool _copiedIban = false;
  bool _copiedAccountSummary = false;
  bool _copiedUsernameLink = false;
  bool _copiedPhone = false;
  bool _copiedTazkira = false;

  late final TextEditingController _fullNameCtrl =
      TextEditingController(text: widget.wallet.fullNameDari);
  late final TextEditingController _bioCtrl = TextEditingController(text: widget.wallet.bioDari);
  late final TextEditingController _usernameCtrl = TextEditingController(
    text: widget.wallet.pbankAlias.replaceFirst('@', ''),
  );

  // Appearance state
  bool _autoNightEnabled = false;
  String _selectedAppIcon = 'classic'; // 'classic' | 'obsidian' | 'crystal' | 'gold'
  String _appIconNotice = '';
  late int _fontScale = widget.selectedFontScalePercent; // 90 | 100 | 110 | 120
  bool _boldAmounts = true;

  // Privacy & Security state
  late bool _twoFactorLocal = widget.twoFactorEnabled;
  late bool _biometricLocal = widget.biometricUnlockEnabled;
  bool _pinLockEnabled = true;
  String _securityEmail = '';
  final TextEditingController _recoveryEmailCtrl = TextEditingController();
  final Map<String, String> _privacyRules = <String, String>{
    'phone': 'مخاطبین من',
    'lastSeen': 'هیچ‌کس',
    'avatar': 'همه',
    'bio': 'همه',
  };

  // Notifications state
  bool _txPushAlerts = true;
  bool _depositAlerts = true;
  bool _withdrawAlerts = true;
  bool _showAmountOnLockScreen = true;
  String _notifHistoryFilter = 'all';
  final Set<String> _readNotifIds = <String>{};
  final TextEditingController _notifSearchCtrl = TextEditingController();

  List<_NotifItem> get _liveNotifications {
    final txItems = widget.transactions.map((TransactionRecordEntity tx) {
      final sign = tx.isInbound ? '+' : '−';
      return _NotifItem(
        id: tx.id,
        category: tx.isInbound ? 'deposit' : 'withdraw',
        title: tx.isInbound ? 'واریز به حساب افغانی' : tx.counterpartyName,
        body: '${tx.memoDari} · کد پیگیری ${tx.referenceCode}',
        amountFa: '$sign${AfghanDariFormatters.formatWebAfn(tx.amountAfn)} افغانی',
        isPositive: tx.isInbound,
        tagFa: tx.effectiveShariaLabel,
        timeFa: tx.solarDateLabel,
        dateGroup: 'امروز',
        isRead: _readNotifIds.contains(tx.id),
      );
    }).toList();

    return <_NotifItem>[
      ...txItems,
      _NotifItem(
        id: 'sys-welcome',
        category: 'security',
        title: 'حساب رسمی پی‌بانک فعال و ایمن است',
        body: 'اتصال رمزنگاری‌شده حساب افغانی شما برقرار است.',
        tagFa: 'امنیت حساب',
        timeFa: 'فعال',
        dateGroup: 'سیستم',
        isRead: true,
      ),
    ];
  }

  // Devices state
  String _autoTerminateMonths = '6';
  bool _newDeviceTransferGuard = true;

  // Language & Regional state
  String _selectedLang = 'fa';
  String _numeralFormat = 'persian';
  String _calendarFormat = 'shamsi';
  bool _spellOutAmounts = true;
  String _langNotice = '';

  // Support & FAQ state
  String _copiedSupportInfo = '';
  bool _emergencyCardFrozen = false;
  final TextEditingController _supportChatCtrl = TextEditingController();
  final List<(bool isUser, String text, String time)> _chatMessages = <(bool, String, String)>[
    (
      false,
      'سلام، به پشتیبانی ۲۴ ساعته پی‌بانک خوش آمدید. چگونه می‌توانیم کمکتان کنیم؟',
      'آنلاین',
    ),
  ];
  final TextEditingController _faqSearchCtrl = TextEditingController();
  String _faqCategory = 'all';
  String? _expandedFaqId = 'f1';

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _bioCtrl.dispose();
    _usernameCtrl.dispose();
    _recoveryEmailCtrl.dispose();
    _notifSearchCtrl.dispose();
    _supportChatCtrl.dispose();
    _faqSearchCtrl.dispose();
    super.dispose();
  }

  void _setSubView(String next) {
    setState(() => _subView = next);
    widget.onSubViewChanged?.call(next != 'main');
  }

  int get _unreadNotifCount => _liveNotifications.where((_NotifItem n) => !n.isRead).length;

  String get _cleanUsername => widget.wallet.pbankAlias.replaceFirst('@', '');

  String get _formattedPhone {
    final raw = widget.wallet.phone.trim();
    if (raw.startsWith('+93')) return raw;
    final stripped = raw.startsWith('0') ? raw.substring(1) : raw;
    return '+93 $stripped';
  }

  String _maskEmail(String email) {
    final parts = email.split('@');
    if (parts.length != 2) return email;
    final local = parts[0];
    if (local.length <= 4) return '${local[0]}•••@${parts[1]}';
    return '${local.substring(0, 2)}••••${local.substring(local.length - 2)}@${parts[1]}';
  }

  void _openLogoutConfirmSheet(PBankPalette p) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: p.dangerRed.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.logout_rounded, size: 24, color: p.dangerRed),
              ),
              const SizedBox(height: 14),
              Text(
                'خروج از حساب پی‌بانک؟',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'موجودی افغانی و اطلاعات حساب شما کاملاً محفوظ است.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  height: 1.6,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PBankPrimaryPillButton(
                      height: 48,
                      usePistachio: false,
                      label: 'انصراف',
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          widget.onSignOut?.call();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB91C1C),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'خروج از حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMinimalSettingsGroup(
    PBankPalette p,
    bool isDark,
    List<
        ({
          String id,
          String title,
          IconData icon,
          bool isDanger,
          VoidCallback? customTap,
        })> rows,
  ) {
    final iconBg = isDark ? const Color(0xFF1B231E) : const Color(0xFFF3F6F3);
    return PBankSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      borderRadius: 24,
      child: Column(
        children: List<Widget>.generate(rows.length, (int idx) {
          final row = rows[idx];
          return Column(
            children: <Widget>[
              if (idx > 0)
                Divider(
                  height: 1,
                  indent: 56,
                  endIndent: 12,
                  color: p.border.withValues(alpha: 0.65),
                ),
              InkWell(
                onTap: row.customTap ?? () => _setSubView(row.id),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: row.isDanger
                              ? p.dangerRed.withValues(alpha: 0.12)
                              : iconBg,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          row.icon,
                          size: 18.5,
                          color: row.isDanger ? p.dangerRed : p.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          row.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: row.isDanger ? p.dangerRed : p.textPrimary,
                          ),
                        ),
                      ),
                      if (!row.isDanger)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: p.textTertiary,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildAvatarPickerCard(PBankPalette p) {
    return PBankSurfaceCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'انتخاب تصویر پروفایل',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                for (final asset in const <String>[
                  'assets/avatars/user-yousef.jpg',
                  'assets/avatars/preset-2.jpg',
                  'assets/avatars/preset-3.jpg',
                  'assets/avatars/preset-4.jpg',
                  'assets/avatars/preset-5.jpg',
                  'assets/avatars/preset-6.jpg',
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: GestureDetector(
                      onTap: () {
                        widget.onUpdateAvatar?.call(asset);
                        setState(() => _showAvatarPicker = false);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: widget.wallet.avatarAsset == asset
                                ? p.pistachioInk
                                : p.border,
                            width: widget.wallet.avatarAsset == asset ? 2.5 : 1,
                          ),
                        ),
                        child: UserAvatarRender(
                          customPhotoAsset: asset,
                          fallbackName: widget.wallet.displayNameDari,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (widget.wallet.avatarAsset.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                widget.onUpdateAvatar?.call('');
                setState(() => _showAvatarPicker = false);
              },
              child: Container(
                height: 38,
                decoration: BoxDecoration(
                  color: p.dangerRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.delete_outline_rounded, size: 16, color: p.dangerRed),
                    const SizedBox(width: 6),
                    Text(
                      'حذف تصویر پروفایل',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.dangerRed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_subView != 'main') {
      return _buildActiveSubView(context, p, isDark);
    }

    final isVerified = widget.wallet.isKycVerified;

    final bankingGroup = <({
      String id,
      String title,
      IconData icon,
      bool isDanger,
      VoidCallback? customTap,
    })>[
      (
        id: 'account',
        title: 'حساب کاربری',
        icon: Icons.person_outline_rounded,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'kyc',
        title: 'احراز هویت',
        icon: Icons.verified_user_outlined,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'cards',
        title: 'کارت‌ها و سقف تراکنش',
        icon: Icons.credit_card_rounded,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'security',
        title: 'حریم خصوصی و امنیت',
        icon: Icons.shield_outlined,
        isDanger: false,
        customTap: null,
      ),
    ];

    final preferencesGroup = <({
      String id,
      String title,
      IconData icon,
      bool isDanger,
      VoidCallback? customTap,
    })>[
      (
        id: 'appearance',
        title: 'تنظیمات ظاهر',
        icon: Icons.palette_outlined,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'notifications',
        title: 'اعلان‌ها',
        icon: Icons.notifications_none_rounded,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'devices',
        title: 'دستگاه‌های متصل',
        icon: Icons.devices_rounded,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'language',
        title: 'زبان و تقویم',
        icon: Icons.language_rounded,
        isDanger: false,
        customTap: null,
      ),
    ];

    final supportGroup = <({
      String id,
      String title,
      IconData icon,
      bool isDanger,
      VoidCallback? customTap,
    })>[
      (
        id: 'support',
        title: 'پشتیبانی ۲۴ ساعته',
        icon: Icons.headset_mic_outlined,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'faq',
        title: 'پرسش‌های متداول',
        icon: Icons.help_outline_rounded,
        isDanger: false,
        customTap: null,
      ),
      (
        id: 'logout',
        title: 'خروج از حساب کاربری',
        icon: Icons.logout_rounded,
        isDanger: true,
        customTap: () => _openLogoutConfirmSheet(p),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
      children: <Widget>[
        // 1. CENTERED ARCHITECTURAL IDENTITY HERO CARD
        PBankSurfaceCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          borderRadius: 28,
          child: Column(
            children: <Widget>[
              // Top row: QR button on right, Avatar in center, Theme button on left
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  PBankCircleIconButton(
                    size: 40,
                    backgroundColor: isDark ? const Color(0xFF1A221D) : const Color(0xFFF3F6F3),
                    semanticLabel: 'بارکد QR من',
                    onTap: () => widget.onOpenQr?.call(),
                    child: Icon(Icons.qr_code_2_rounded, size: 19, color: p.textPrimary),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      GestureDetector(
                        onTap: () => _setSubView('account'),
                        child: PremiumAvatarAura(
                          isPremium: widget.wallet.isPremium,
                          auraColorId: widget.premiumSettings.auraColorId,
                          sizePreset: 'lg',
                          showCornerBlueTick: false,
                          cutoutBackgroundColor: p.surface,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: widget.wallet.isPremium
                                  ? null
                                  : Border.all(
                                      color: p.pistachioInk.withValues(alpha: 0.35),
                                      width: 1.5,
                                    ),
                            ),
                            child: UserAvatarRender(
                              customPhotoAsset: widget.wallet.avatarAsset.isNotEmpty
                                  ? widget.wallet.avatarAsset
                                  : null,
                              fallbackName: widget.wallet.displayNameDari,
                              size: 64,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: -2,
                        bottom: -2,
                        child: GestureDetector(
                          onTap: () => setState(() => _showAvatarPicker = !_showAvatarPicker),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: p.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.border),
                            ),
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 13.5,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  PBankCircleIconButton(
                    size: 40,
                    backgroundColor: isDark ? const Color(0xFF1A221D) : const Color(0xFFF3F6F3),
                    semanticLabel: 'تغییر تم روشن و تاریک',
                    onTap: () => widget.onSelectThemeIndex(isDark ? 0 : 1),
                    child: Icon(
                      isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                      size: 18,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Centered Name + Blue Verified Badge
              GestureDetector(
                onTap: () => _setSubView('account'),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            widget.wallet.displayNameDari,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        if (isVerified) ...<Widget>[
                          const SizedBox(width: 6),
                          const TelegramVerifiedBadgeSvg(size: 17),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '@$_cleanUsername · $_formattedPhone',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // Sleek 1-Tap IBAN Bar
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: widget.wallet.afghanIban))
                      .catchError((_) {});
                  setState(() => _copiedIban = true);
                },
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A221D) : const Color(0xFFF3F6F3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            widget.wallet.afghanIban,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFA3E063),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _copiedIban ? 'کپی شد ✓' : 'کپی شماره حساب',
                          style: const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0E2412),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_showAvatarPicker) ...<Widget>[
          const SizedBox(height: 10),
          _buildAvatarPickerCard(p),
        ],

        if (!isVerified) ...<Widget>[
          const SizedBox(height: 10),
          PBankSurfaceCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 22,
            onTap: () => _setSubView('kyc'),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.verified_user_outlined, size: 19, color: p.pistachioInk),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'احراز هویت تذکره الکترونیکی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3E063),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'تکمیل هویت',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0E2412),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),

        // 2. SLEEK OBSIDIAN & PISTACHIO PREMIUM BANNER
        PBankPlatinumCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 22,
          onTap: widget.onOpenPremium,
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0x24A3E063),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x55A3E063)),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  size: 20,
                  color: Color(0xFFA3E063),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Flexible(
                          child: Text(
                            'پی‌بانک پریمیوم',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const TelegramVerifiedBadgeSvg(size: 15),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'تیک آبی، رسید سلطنتی و سقف ۵ میلیون افغانی',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: Color(0xFFA7B3AA),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFA3E063),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  widget.wallet.isPremium ? 'فعال ✓' : 'مشاهده',
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0E2412),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 3. GROUP 1: CORE BANKING & SECURITY (Pure Single-Line Rows)
        _buildMinimalSettingsGroup(p, isDark, bankingGroup),
        const SizedBox(height: 10),

        // 4. GROUP 2: APP PREFERENCES (Pure Single-Line Rows)
        _buildMinimalSettingsGroup(p, isDark, preferencesGroup),
        const SizedBox(height: 10),

        // 5. GROUP 3: SUPPORT & LOGOUT (Pure Single-Line Rows)
        _buildMinimalSettingsGroup(p, isDark, supportGroup),
      ],
    );
  }

  // ===========================================================================
  // INLINE SUB-VIEWS
  // ===========================================================================
  Widget _buildActiveSubView(BuildContext context, PBankPalette p, bool isDark) {
    if (_subView == 'account') return _buildAccountSubView(p);

    final title = switch (_subView) {
      'kyc' => 'احراز هویت',
      'cards' => 'کارت‌ها و سقف تراکنش',
      'security' => 'حریم خصوصی و امنیت',
      'appearance' => 'تنظیمات ظاهر',
      'notifications' => 'اعلان‌ها',
      'notif_history' => 'تاریخچه اعلان‌ها',
      'devices' => 'دستگاه‌های متصل',
      'language' => 'زبان و تقویم',
      'support' => 'پشتیبانی ۲۴ ساعته',
      'support_chat' => 'گفتگوی آنلاین',
      'faq' => 'پرسش‌های متداول',
      _ => 'تنظیمات',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.7))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              PBankCircleIconButton(
                size: 44,
                semanticLabel: 'بازگشت',
                onTap: () {
                  if (_subView == 'notif_history') {
                    _setSubView('notifications');
                  } else if (_subView == 'support_chat') {
                    _setSubView('support');
                  } else {
                    _setSubView('main');
                  }
                },
                child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (_subView == 'kyc')
          widget.kycHubBuilder != null
              ? widget.kycHubBuilder!(context)
              : PBankPrimaryPillButton(
                  label: 'شروع احراز هویت تذکره الکترونیکی',
                  usePistachio: true,
                  onPressed: widget.onOpenKyc,
                ),
        if (_subView == 'cards')
          widget.whiteCardBuilder != null
              ? widget.whiteCardBuilder!(context)
              : PBankPrimaryPillButton(
                  label: 'باز کردن کارت سفید پی‌بانک',
                  onPressed: widget.onOpenWhiteCard,
                ),
        if (_subView == 'appearance') _buildAppearanceBody(p),
        if (_subView == 'security') _buildSecurityBody(p),
        if (_subView == 'notifications') _buildNotificationsBody(p),
        if (_subView == 'notif_history') _buildNotifHistoryBody(p),
        if (_subView == 'devices') _buildDevicesBody(p),
        if (_subView == 'language') _buildLanguageBody(p),
        if (_subView == 'support') _buildSupportBody(p),
        if (_subView == 'support_chat') _buildSupportChatBody(p),
        if (_subView == 'faq') _buildFaqBody(p),
      ],
    );
  }

  Widget _buildAccountSubView(PBankPalette p) {
    final remainingChars = (70 - _bioCtrl.text.length).clamp(0, 70);
    final cleanInlineUser = _usernameCtrl.text.trim().replaceFirst('@', '').toLowerCase();
    final bloomProbe = PBankUsernameBloomDirectory.instance.probeUsername(
      cleanInlineUser,
      currentOwnHandle: _cleanUsername,
    );
    final isUsernameTaken = cleanInlineUser.length >= 5 && bloomProbe.possiblyTakenInFilter;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: <Widget>[
        // Header with Back and Save button
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.7))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              PBankCircleIconButton(
                size: 44,
                semanticLabel: 'بازگشت',
                onTap: () => _setSubView('main'),
                child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
              ),
              Text(
                'حساب کاربری',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: () {
                    final nextName = _fullNameCtrl.text.trim();
                    final validAlias = cleanInlineUser.length >= 5 && !isUsernameTaken
                        ? '@$cleanInlineUser'
                        : null;
                    widget.onUpdateProfile?.call(
                      fullNameDari: nextName.isNotEmpty ? nextName : null,
                      pbankAlias: validAlias,
                      bioDari: _bioCtrl.text.trim(),
                    );
                    setState(() => _savedBioToast = true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA3E063),
                    foregroundColor: const Color(0xFF0E2412),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    _savedBioToast ? 'ذخیره شد ✓' : 'ذخیره',
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Card 1: Editable Profile Fields (Name, @Username, Bio)
        PBankSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'نام و تخلص',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _fullNameCtrl,
                      onChanged: (_) => setState(() => _savedBioToast = false),
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'نام و تخلص خود را وارد کنید...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        hintStyle: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14.5,
                          color: p.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'نام کاربری',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        Text(
                          cleanInlineUser.length < 5
                              ? 'حداقل ۵ حرف'
                              : isUsernameTaken
                                  ? 'تکراری'
                                  : 'آزاد ✓',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: cleanInlineUser.length < 5
                                ? p.textSecondary
                                : (isUsernameTaken ? p.dangerRed : p.pistachioInk),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Row(
                              children: <Widget>[
                                Text(
                                  'pbank.af/',
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: p.textSecondary,
                                  ),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _usernameCtrl,
                                    onChanged: (_) => setState(() => _savedBioToast = false),
                                    style: TextStyle(
                                      fontFamily: 'JetBrainsMono',
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(vertical: 4),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(text: 'https://pbank.af/$cleanInlineUser'),
                            ).catchError((_) {});
                            setState(() => _copiedUsernameLink = true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: p.pistachioSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _copiedUsernameLink ? 'کپی شد ✓' : 'کپی لینک',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: p.pistachioInk,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'بیوگرافی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                        Text(
                          AfghanDariFormatters.toPersianDigits('$remainingChars'),
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: remainingChars <= 10 ? p.dangerRed : p.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _bioCtrl,
                      maxLength: 70,
                      minLines: 1,
                      maxLines: 2,
                      onChanged: (_) => setState(() => _savedBioToast = false),
                      decoration: InputDecoration(
                        hintText: 'بیوگرافی کوتاه شما...',
                        counterText: '',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        hintStyle: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          color: p.textTertiary,
                        ),
                      ),
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 2: Official Account Details (Clean 1-tap copy rows, zero certificate clutter)
        PBankSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          borderRadius: 24,
          child: Column(
            children: <Widget>[
              _infoIdentityRow(
                p,
                icon: Icons.account_balance_outlined,
                value: widget.wallet.afghanIban,
                label: 'شماره حساب (IBAN)',
                ltr: true,
                trailing: _copyChip(
                  p,
                  copied: _copiedIban,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: widget.wallet.afghanIban))
                        .catchError((_) {});
                    setState(() => _copiedIban = true);
                  },
                ),
              ),
              Divider(height: 1, indent: 52, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.phone_outlined,
                value: _formattedPhone,
                label: 'شماره موبایل',
                ltr: true,
                trailing: _copyChip(
                  p,
                  copied: _copiedPhone,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _formattedPhone)).catchError((_) {});
                    setState(() => _copiedPhone = true);
                  },
                ),
              ),
              Divider(height: 1, indent: 52, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.badge_outlined,
                value: AfghanDariFormatters.toPersianDigits(widget.wallet.tazkiraNumber),
                label: 'شماره تذکره الکترونیکی',
                ltr: true,
                trailing: _copyChip(
                  p,
                  copied: _copiedTazkira,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: widget.wallet.tazkiraNumber))
                        .catchError((_) {});
                    setState(() => _copiedTazkira = true);
                  },
                ),
              ),
              Divider(height: 1, indent: 52, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.cake_outlined,
                value: widget.wallet.birthDateDari,
                label: 'تاریخ تولد',
                trailing: const SizedBox.shrink(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Single clean bottom action: Copy Account Summary
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Clipboard.setData(
              ClipboardData(
                text: '${widget.wallet.fullNameDari} | ${widget.wallet.afghanIban}',
              ),
            ).catchError((_) {});
            setState(() => _copiedAccountSummary = true);
          },
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Text(
              _copiedAccountSummary ? 'مشخصات حساب کپی شد ✓' : 'کپی مشخصات حساب',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _copyChip(PBankPalette p, {required bool copied, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: copied ? p.pistachioSoft : p.subtle,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          copied ? 'کپی شد ✓' : 'کپی',
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: p.pistachioInk,
          ),
        ),
      ),
    );
  }

  Widget _buildAppearanceBody(PBankPalette p) {
    const themeModes = <(int, String, String)>[
      (0, 'روشن (روز)', 'پس‌زمینه روشن و استاندارد'),
      (1, 'تیره (شب)', 'رنگ‌بندی تیره و ملایم برای شب'),
      (2, 'مشکی مطلق (AMOLED)', 'خاموشی کامل پیکسل‌ها و ذخیره باتری'),
    ];

    const iconVariants = <(String, String, Color, Color)>[
      ('classic', 'اصلی', Color(0xFF18201B), Color(0xFFA8E66B)),
      ('obsidian', 'تیره', Color(0xFF0A0D0B), Color(0xFFA8E66B)),
      ('crystal', 'روشن', Color(0xFFF2F4F1), Color(0xFF111512)),
      ('gold', 'طلایی', Color(0xFF151916), Color(0xFFEAB308)),
    ];

    const fontSteps = <(int, String)>[
      (90, 'کوچک'),
      (100, 'استاندارد'),
      (110, 'درشت'),
      (120, 'خیلی درشت'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Card 1: Theme Mode + Auto Night Switch
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'پوسته برنامه',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < themeModes.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: p.border),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => widget.onSelectThemeIndex(themeModes[i].$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 36,
                          height: 36,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: themeModes[i].$1 == 0
                                ? const Color(0xFFF3F6F3)
                                : themeModes[i].$1 == 1
                                    ? const Color(0xFF141A16)
                                    : const Color(0xFF000000),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: widget.selectedThemeIndex == themeModes[i].$1
                                  ? p.pistachioInk
                                  : p.border,
                              width: widget.selectedThemeIndex == themeModes[i].$1 ? 1.8 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Container(
                                height: 9,
                                decoration: BoxDecoration(
                                  color: themeModes[i].$1 == 0
                                      ? Colors.white
                                      : const Color(0xFF1F2722),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA3E063),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                themeModes[i].$2,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                themeModes[i].$3,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _radioCircle(p, widget.selectedThemeIndex == themeModes[i].$1),
                      ],
                    ),
                  ),
                ),
              ],
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'حالت شب خودکار',
                subtitle: 'تغییر خودکار پوسته از غروب تا طلوع آفتاب',
                value: _autoNightEnabled,
                onChanged: (bool v) => setState(() => _autoNightEnabled = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 2: App Icon
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'آیکون برنامه',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                  if (_appIconNotice.isNotEmpty)
                    Text(
                      _appIconNotice,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: iconVariants.map(((String, String, Color, Color) item) {
                  final active = _selectedAppIcon == item.$1;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _selectedAppIcon = item.$1;
                        _appIconNotice = 'آیکون «${item.$2}» پی‌بانک فعال شد';
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: active ? p.pistachioSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active ? p.pistachioInk : p.border,
                            width: active ? 1.5 : 1.0,
                          ),
                        ),
                        child: Column(
                          children: <Widget>[
                            PBankBrandAppIconSvg(
                              variantId: item.$1,
                              size: 48,
                            ),
                            const SizedBox(height: 7),
                            Text(
                              item.$2,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                                color: active ? p.pistachioInk : p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 3: Text Size & Bold Amounts
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'اندازه متن',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: p.pistachioSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'مقیاس فعلی: ${AfghanDariFormatters.toPersianDigits(_fontScale.toString())}٪',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: fontSteps.map(((int, String) st) {
                  final active = _fontScale == st.$1;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _fontScale = st.$1);
                        widget.onSelectFontScalePercent?.call(st.$1);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 42,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active ? p.pistachioInk : Colors.transparent,
                            width: active ? 1.4 : 1.0,
                          ),
                        ),
                        child: Text(
                          st.$2,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? p.pistachioInk : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'پیش‌نمایش خوانایی متن و ارقام',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '۵۴۸٬۵۰۰ افغانی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: _boldAmounts ? 15 : 13.5,
                        fontWeight: _boldAmounts ? FontWeight.w800 : FontWeight.w600,
                        color: p.pistachioInk,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 22, color: p.border),
              _switchRow(
                p,
                title: 'درشت‌نمایی مبالغ بانکی',
                subtitle: 'نمایش برجسته‌تر موجودی افغانی و ارقام رسیدها',
                value: _boldAmounts,
                onChanged: (bool v) => setState(() => _boldAmounts = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityBody(PBankPalette p) {
    const privacyFields = <(String, String)>[
      ('phone', 'شماره موبایل'),
      ('lastSeen', 'آخرین بازدید'),
      ('avatar', 'تصویر پروفایل'),
      ('bio', 'بیوگرافی'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'امنیت ورود',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'تأیید دو مرحله‌ای',
                subtitle: 'الزام رمز امنیتی دوم هنگام ورود از دستگاه جدید',
                value: _twoFactorLocal,
                onChanged: (bool v) {
                  setState(() => _twoFactorLocal = v);
                  widget.onToggleSecurityFlag?.call(twoFactor: v);
                },
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'ورود با چهره یا اثر انگشت',
                subtitle: 'بازگشایی سریع برنامه و تأیید پرداخت',
                value: _biometricLocal,
                onChanged: (bool v) {
                  setState(() => _biometricLocal = v);
                  widget.onToggleSecurityFlag?.call(biometric: v);
                },
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'قفل خودکار با رمز چهاررقمی',
                subtitle: 'محافظت از برنامه هنگام خروج از صفحه',
                value: _pinLockEnabled,
                onChanged: (bool v) => setState(() => _pinLockEnabled = v),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.mail_outline_rounded,
                'ایمیل بازیابی حساب',
                _securityEmail.isEmpty ? 'ثبت ایمیل' : _maskEmail(_securityEmail),
                ltrVal: _securityEmail.isNotEmpty,
                onTap: () => _openRecoveryEmailSheet(p),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.key_rounded,
                'کلید بازیابی چندبخشی (شامیر ۲ از ۳)',
                'GF(256) فعال',
                ltrVal: false,
                onTap: () => _openShamirRecoverySheet(p),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'حریم خصوصی پروفایل',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < privacyFields.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: p.border),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    final key = privacyFields[i].$1;
                    final cur = _privacyRules[key] ?? 'همه';
                    final next = cur == 'همه'
                        ? 'مخاطبین من'
                        : cur == 'مخاطبین من'
                            ? 'هیچ‌کس'
                            : 'همه';
                    setState(() => _privacyRules[key] = next);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            privacyFields[i].$2,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: p.pistachioSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                _privacyRules[privacyFields[i].$1] ?? 'همه',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.pistachioInk,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.unfold_more_rounded, size: 15, color: p.pistachioInk),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'محافظت مالی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'مخفی‌سازی موجودی حساب',
                subtitle: 'پوشاندن مبلغ موجودی با ستاره در صفحه خانه',
                value: widget.balanceHidden,
                onChanged: (_) => widget.onToggleBalanceHidden?.call(),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'جلوگیری از اسکرین‌شات',
                subtitle: 'محافظت از صفحات رمز و اطلاعات کارت',
                value: widget.screenshotProtectionEnabled,
                onChanged: (bool v) => widget.onToggleSecurityFlag?.call(screenshotGuard: v),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.delete_outline_rounded,
                'حذف حساب کاربری و حریم داده‌ها',
                'مطابق مقررات فروشگاه‌ها و د افغانستان بانک',
                onTap: () => _openAccountDeletionSheet(p),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openAccountDeletionSheet(PBankPalette p) {
    final eligibility = StoreCompliancePolicyAuditor.evaluateAccountDeletion(
      walletBalanceAfn: widget.wallet.balanceAfn,
      pendingUndoTransferCount: 0,
      hasActiveDispute: false,
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'درخواست حذف دائمی حساب کاربری',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                eligibility.retentionDisclosureDari,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  height: 1.65,
                  color: p.textSecondary,
                ),
              ),
              if (!eligibility.eligible && eligibility.blockerReasonDari != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x1AE53935),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x44E53935)),
                  ),
                  child: Text(
                    eligibility.blockerReasonDari!,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: p.border),
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'انصراف',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  if (eligibility.eligible) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          widget.onSignOut?.call();
                        },
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: const Color(0xFFD9383A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'تأیید و حذف حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _openShamirRecoverySheet(PBankPalette p) {
    final masterKey = 'PBANK-REC-${widget.wallet.accountId.substring(0, 8).toUpperCase()}';
    final shards = ShamirGf256SecretSharingEngine.splitSecret(
      secretBytes: Uint8List.fromList(utf8.encode(masterKey)),
      threshold: 2,
      totalShares: 3,
      deterministicSeed: widget.wallet.accountId,
    );
    final selectedShardIndices = <int>{0, 1};
    int? copiedIdx;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheetState) {
            final chosen = selectedShardIndices
                .map((int idx) => shards[idx])
                .toList();
            final reconstructedBytes = ShamirGf256SecretSharingEngine.reconstructSecret(
              chosen,
              minRequired: 2,
            );
            final reconstructedText = reconstructedBytes == null
                ? null
                : utf8.decode(reconstructedBytes);
            final verifiedMatch = reconstructedText == masterKey;

            return Container(
              key: const Key('shamir_recovery_sheet'),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: p.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'کلید بازیابی چندبخشی شامیر (۲ از ۳)',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          PBankCircleIconButton(
                            size: 38,
                            backgroundColor: p.subtle,
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'کلید بازیابی حساب شما با چندجمله‌ای لاگرانژ در میدان متناهی GF(256) به ۳ بخش مستقل تقسیم شده است. با هر ۲ بخش می‌توانید حساب را بازیابی کنید و یک بخش به‌تنهایی هیچ اطلاعاتی فاش نمی‌کند.',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          height: 1.55,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < shards.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(height: 8),
                        GestureDetector(
                          key: Key('shamir_shard_tile_${i + 1}'),
                          onTap: () {
                            setSheetState(() {
                              if (selectedShardIndices.contains(i)) {
                                selectedShardIndices.remove(i);
                              } else {
                                selectedShardIndices.add(i);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: selectedShardIndices.contains(i)
                                  ? p.pistachioSoft
                                  : p.subtle,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selectedShardIndices.contains(i)
                                    ? p.pistachioInk
                                    : p.border,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  selectedShardIndices.contains(i)
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 18,
                                  color: selectedShardIndices.contains(i)
                                      ? p.pistachioInk
                                      : p.textTertiary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'بخش ${AfghanDariFormatters.toDariDigits((i + 1).toString())} از ۳',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          shards[i].formattedCode,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'JetBrainsMono',
                                            fontSize: 10.5,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: shards[i].formattedCode),
                                    );
                                    setSheetState(() => copiedIdx = i);
                                  },
                                  icon: Icon(
                                    copiedIdx == i ? Icons.check_rounded : Icons.copy_rounded,
                                    size: 16,
                                    color: p.pistachioInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('shamir_reconstruction_status'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: verifiedMatch ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: verifiedMatch ? p.pistachioInk : p.border,
                          ),
                        ),
                        child: Text(
                          verifiedMatch
                              ? 'آزمون بازسازی موفق ✓ (${AfghanDariFormatters.toDariDigits(chosen.length.toString())} بخش انتخاب شد — کلید اصلی دقیقاً بازیابی شد)'
                              : 'حداقل ۲ بخش را انتخاب کنید تا کلید بازیابی بازسازی شود (۱ بخش به تنهایی صفر بیت اطلاعات دارد)',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            height: 1.5,
                            fontWeight: FontWeight.w700,
                            color: verifiedMatch ? p.pistachioInk : p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      PBankPrimaryPillButton(
                        height: 48,
                        usePistachio: true,
                        label: 'بستن',
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openRecoveryEmailSheet(PBankPalette p) {
    _recoveryEmailCtrl.text = _securityEmail;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: p.border)),
            ),
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'ایمیل بازیابی حساب',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'در صورت تعویض سیم‌کارت یا فراموشی رمز دو مرحله‌ای، کد بازیابی به این ایمیل ارسال می‌شود.',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    height: 1.55,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: TextField(
                      controller: _recoveryEmailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        hintText: 'name@example.com',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        hintStyle: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 13.5,
                          color: p.textSecondary,
                        ),
                      ),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                PBankPrimaryPillButton(
                  height: 48,
                  usePistachio: true,
                  icon: Icons.check_circle_outline_rounded,
                  label: 'ذخیره ایمیل',
                  onPressed: () {
                    setState(() => _securityEmail = _recoveryEmailCtrl.text.trim());
                    Navigator.of(sheetCtx).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationsBody(PBankPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: InkWell(
            onTap: () => _setSubView('notif_history'),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.notifications_none_rounded, size: 21, color: p.textPrimary),
                    const SizedBox(width: 10),
                    Text(
                      'تاریخچه اعلان‌ها',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    if (_unreadNotifCount > 0)
                      Text(
                        '${AfghanDariFormatters.toPersianDigits('$_unreadNotifCount')} جدید',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'تنظیمات اعلان‌ها',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'اعلان لحظه‌ای تراکنش‌ها',
                subtitle: 'اطلاع‌رسانی فوری با هر تغییر در موجودی حساب',
                value: _txPushAlerts,
                onChanged: (bool v) => setState(() => _txPushAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'اعلان واریز وجه',
                subtitle: 'هنگام دریافت پول از دیگران',
                value: _depositAlerts,
                onChanged: (bool v) => setState(() => _depositAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'اعلان برداشت و پرداخت',
                subtitle: 'هنگام ارسال پول، خرید کریدت و پرداخت بل',
                value: _withdrawAlerts,
                onChanged: (bool v) => setState(() => _withdrawAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'نمایش مبلغ روی صفحه قفل',
                subtitle: 'نمایش رقم تراکنش در اعلان بالای گوشی',
                value: _showAmountOnLockScreen,
                onChanged: (bool v) => setState(() => _showAmountOnLockScreen = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotifHistoryBody(PBankPalette p) {
    final q = _notifSearchCtrl.text.trim();
    final filtered = _liveNotifications.where((_NotifItem item) {
      if (_notifHistoryFilter != 'all' && item.category != _notifHistoryFilter) return false;
      if (q.isEmpty) return true;
      return item.title.contains(q) || item.body.contains(q);
    }).toList();

    const tabs = <(String, String)>[
      ('all', 'همه'),
      ('deposit', 'واریزها'),
      ('withdraw', 'برداشت‌ها'),
      ('security', 'امنیتی'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: Column(
            children: <Widget>[
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.search_rounded, size: 19, color: p.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _notifSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'جستجو در اعلان‌ها...',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          hintStyle: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            color: p.textSecondary,
                          ),
                        ),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: tabs.map(((String, String) tab) {
                  final active = _notifHistoryFilter == tab.$1;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _notifHistoryFilter = tab.$1),
                      child: Container(
                        height: 40,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.pistachioInk : p.subtle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          tab.$2,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                            color: active
                                ? (Theme.of(context).brightness == Brightness.dark
                                    ? const Color(0xFF0B1F0E)
                                    : Colors.white)
                                : p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'اعلانی در این دسته ثبت نشده است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                )
              : Column(
                  children: List<Widget>.generate(filtered.length, (int i) {
                    final item = filtered[i];
                    return Column(
                      children: <Widget>[
                        if (i > 0) Divider(height: 20, color: p.border),
                        InkWell(
                          onTap: () => setState(() => _readNotifIds.add(item.id)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (item.amountFa != null)
                                    Text(
                                      item.amountFa!,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: item.isPositive ? p.pistachioInk : p.textPrimary,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.body,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
        ),
      ],
    );
  }

  Widget _buildDevicesBody(PBankPalette p) {
    final currentDevice = widget.activeDevices
        .where((ActiveDeviceSessionEntity d) => d.isCurrent)
        .firstOrNull;
    final others = widget.activeDevices
        .where((ActiveDeviceSessionEntity d) => !d.isCurrent)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'دستگاه فعلی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                  Text(
                    'آنلاین ✓',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.smartphone_rounded,
                      size: 21,
                      color: p.pistachioInk,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          currentDevice?.deviceName ?? 'این دستگاه',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          currentDevice?.platformDari ?? 'پی‌بانک · نشست فعال',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (others.isNotEmpty) ...<Widget>[
                Divider(height: 22, color: p.border),
                InkWell(
                  onTap: () => widget.onRevokeAllOtherDevices?.call(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(Icons.logout_rounded, size: 18, color: p.dangerRed),
                          const SizedBox(width: 8),
                          Text(
                            'خروج از همه دستگاه‌های دیگر',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.dangerRed,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${AfghanDariFormatters.toPersianDigits('${others.length}')} دستگاه',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.dangerRed,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (others.isNotEmpty) ...<Widget>[
          PBankSurfaceCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'سایر دستگاه‌ها',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < others.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 20, color: p.border),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              others[i].deviceName,
                              style: TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              '${others[i].platformDari} · ${others[i].cityDari}',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => widget.onRevokeDevice?.call(others[i].id),
                        icon: Icon(Icons.delete_outline_rounded, size: 20, color: p.dangerRed),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'امنیت نشست‌ها',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'محدودیت ۲۴ ساعته دستگاه جدید',
                subtitle: 'جلوگیری از انتقال مبالغ بالا در روز اول اتصال',
                value: _newDeviceTransferGuard,
                onChanged: (bool v) => setState(() => _newDeviceTransferGuard = v),
              ),
              Divider(height: 18, color: p.border),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() {
                    _autoTerminateMonths = _autoTerminateMonths == '6'
                        ? '3'
                        : _autoTerminateMonths == '3'
                            ? '1'
                            : '6';
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'خروج خودکار نشست‌های غیرفعال',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        _autoTerminateMonths == '1'
                            ? '۱ ماه'
                            : _autoTerminateMonths == '3'
                                ? '۳ ماه'
                                : '۶ ماه',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageBody(PBankPalette p) {
    const langs = <(String, String, String)>[
      ('fa', 'دری', 'فارسی دری'),
      ('ps', 'پښتو', 'پشتو'),
      ('en', 'EN', 'English'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_langNotice.isNotEmpty) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.pistachioSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _langNotice,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: p.pistachioInk,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'زبان برنامه',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < langs.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: p.border),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() {
                    _selectedLang = langs[i].$1;
                    _langNotice = 'زبان برنامه روی «${langs[i].$3}» تنظیم شد.';
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _selectedLang == langs[i].$1 ? p.pistachioSoft : p.subtle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            langs[i].$2,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _selectedLang == langs[i].$1
                                  ? p.pistachioInk
                                  : p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            langs[i].$3,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        _radioCircle(p, _selectedLang == langs[i].$1),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'ارقام و تقویم',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _choiceBox(
                      p,
                      title: 'ارقام فارسی دری',
                      sample: '۱۲۳٬۴۵۰ افغانی',
                      active: _numeralFormat == 'persian',
                      onTap: () => setState(() => _numeralFormat = 'persian'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _choiceBox(
                      p,
                      title: 'ارقام انگلیسی',
                      sample: '123,450 AFN',
                      active: _numeralFormat == 'english',
                      onTap: () => setState(() => _numeralFormat = 'english'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _choiceBox(
                      p,
                      title: 'تقویم هجری شمسی',
                      sample: '۲۷ عقرب ۱۴۰۵',
                      active: _calendarFormat == 'shamsi',
                      onTap: () => setState(() => _calendarFormat = 'shamsi'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _choiceBox(
                      p,
                      title: 'تقویم میلادی',
                      sample: '17 Nov 2026',
                      active: _calendarFormat == 'gregorian',
                      onTap: () => setState(() => _calendarFormat = 'gregorian'),
                    ),
                  ),
                ],
              ),
              Divider(height: 22, color: p.border),
              _switchRow(
                p,
                title: 'نمایش معادل حروفی مبالغ',
                subtitle: 'نوشتن مبلغ به حروف هنگام انتقال وجه',
                value: _spellOutAmounts,
                onChanged: (bool v) => setState(() => _spellOutAmounts = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _choiceBox(
    PBankPalette p, {
    required String title,
    required String sample,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active ? p.pistachioSoft : p.subtle,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? p.pistachioInk : p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                if (active) Icon(Icons.check_rounded, size: 16, color: p.pistachioInk),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              sample,
              style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportBody(PBankPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_copiedSupportInfo.isNotEmpty) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: p.pistachioSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _copiedSupportInfo,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: p.pistachioInk,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      shape: BoxShape.circle,
                    ),
                    child: SupportHeadsetIconSvg(size: 21, color: p.pistachioInk),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                'پشتیبانی ۲۴ ساعته پی‌بانک',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const TelegramVerifiedBadgeSvg(size: 15),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'پاسخگویی مستقیم به زبان‌های فارسی دری و پشتو',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PBankPrimaryPillButton(
                height: 46,
                usePistachio: true,
                icon: Icons.chat_bubble_outline_rounded,
                label: 'شروع گفتگوی آنلاین',
                onPressed: () => _setSubView('support_chat'),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: p.border),
              _secTapRow(
                p,
                Icons.phone_outlined,
                'مرکز تماس ۲۴ ساعته',
                '1524',
                ltrVal: true,
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: '1524')).catchError((_) {});
                  setState(() => _copiedSupportInfo = 'شماره مرکز تماس (۱۵۲۴) کپی شد.');
                },
              ),
              Divider(height: 1, color: p.border),
              _secTapRow(
                p,
                Icons.mail_outline_rounded,
                'ایمیل پشتیبانی',
                'support@pbank.af',
                ltrVal: true,
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: 'support@pbank.af'))
                      .catchError((_) {});
                  setState(() => _copiedSupportInfo = 'ایمیل support@pbank.af کپی شد.');
                },
              ),
              Divider(height: 1, color: p.border),
              _secTapRow(
                p,
                Icons.account_balance_outlined,
                'شعبه مرکزی',
                'کابل، شهرنو',
                onTap: () {
                  Clipboard.setData(
                    const ClipboardData(text: 'کابل، شهرنو، چهارراهی انصاری، ساختمان مرکزی پی‌بانک'),
                  ).catchError((_) {});
                  setState(() => _copiedSupportInfo = 'آدرس شعبه مرکزی کپی شد.');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: InkWell(
            onTap: () => setState(() {
              _emergencyCardFrozen = !_emergencyCardFrozen;
              _copiedSupportInfo = _emergencyCardFrozen
                  ? 'کارت دیجیتال شما به صورت اضطراری مسدود موقت شد.'
                  : 'مسدودیت اضطراری کارت برداشته شد.';
            }),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      _emergencyCardFrozen ? Icons.lock_rounded : Icons.lock_outline_rounded,
                      size: 20,
                      color: p.dangerRed,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'مسدودسازی اضطراری کارت',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.dangerRed,
                      ),
                    ),
                  ],
                ),
                Text(
                  _emergencyCardFrozen ? 'مسدود شد ✓' : 'قفل فوری',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.dangerRed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSupportChatBody(PBankPalette p) {
    void sendMsg(String raw) {
      final t = raw.trim();
      if (t.isEmpty) return;
      final code = 'PB-${(DateTime.now().millisecondsSinceEpoch % 9000) + 1000}';
      setState(() {
        _chatMessages.add((true, t, 'الان'));
        _chatMessages.add((
          false,
          'پیام شما با کد پیگیری $code ثبت شد. کارشناس حساب در حال بررسی درخواست شماست.',
          'الان',
        ));
        _supportChatCtrl.clear();
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(14),
          borderRadius: 22,
          child: Column(
            children: _chatMessages.map(((bool, String, String) m) {
              final isUser = m.$1;
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 300),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFFA3E063) : p.subtle,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    m.$2,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: isUser ? FontWeight.w700 : FontWeight.w500,
                      height: 1.55,
                      color: isUser ? const Color(0xFF0E2412) : p.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <String>['پیگیری تراکنش', 'مشکل بل برشنا', 'راهنمای سقف حساب']
              .map((String chip) {
            return GestureDetector(
              onTap: () => sendMsg(chip),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: p.pistachioSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  chip,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.border),
                ),
                child: TextField(
                  controller: _supportChatCtrl,
                  onSubmitted: sendMsg,
                  decoration: InputDecoration(
                    hintText: 'پیام خود را بنویسید...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    hintStyle: TextStyle(fontFamily: 'Vazirmatn', color: p.textSecondary),
                  ),
                  style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, color: p.textPrimary),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => sendMsg(_supportChatCtrl.text),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFA3E063),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.send_rounded, size: 19, color: Color(0xFF0E2412)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFaqBody(PBankPalette p) {
    const faqs = <(String, String, String, String)>[
      (
        'f1',
        'transfer',
        'آیا انتقال پول بین کاربران پی‌بانک کارمزد دارد؟',
        'خیر، تمامی انتقال‌های پول داخلی بین حساب‌های پی‌بانک (از طریق نام کاربری، شماره موبایل، شماره حساب یا کد QR) کاملاً رایگان (۰ افغانی) و در کمتر از نیم ثانیه تسویه می‌شوند.',
      ),
      (
        'f2',
        'transfer',
        'چطور بدون شماره حساب برای دیگران پول بفرستم؟',
        'کافی است در بخش ارسال پول، نام کاربری (@username) یا شماره موبایل گیرنده را وارد کنید و یا کد QR او را اسکن نمایید تا نام کامل و هویت او پیش از تأیید نهایی نمایش داده شود.',
      ),
      (
        'f3',
        'transfer',
        'اگر اشتباهاً مبلغی را بفرستم، امکان لغو وجود دارد؟',
        'بله، پیش از ارسال نهایی یک برگهٔ تأیید دو مرحله‌ای نمایش داده می‌شود؛ همچنین پس از ارسال، تا چند ثانیه امکان «لغو فوری انتقال» در نوار پایین صفحهٔ خانه فعال است.',
      ),
      (
        'f4',
        'card',
        'چطور کارت اف‌پی (AfPay) پی‌بانک را فعال کنم؟',
        'پس از دریافت پاکت پلمپ‌شدهٔ کارت از نمایندگی یا باجهٔ رسمی پی‌بانک، در بخش «کارت پی‌بانک» گزینهٔ «اسکن کد QR یک‌بارمصرف» را لمس کرده و رمز ۴ رقمی کارت خود را تعیین کنید.',
      ),
      (
        'f5',
        'card',
        'چگونه خرید فروشگاهی (POS) یا پرداخت بی‌سیم (NFC) را ببندم؟',
        'در بخش «کارت پی‌بانک» می‌توانید هر یک از کانال‌های خرید فروشگاهی، پرداخت بی‌سیم NFC، خرید اینترنتی و برداشت از خودپرداز را به‌صورت مستقل و آنی روشن یا خاموش کنید.',
      ),
      (
        'f6',
        'card',
        'آیا برای خرید اینترنتی رمز یک‌بارمصرف سه بعدی (3DS) صادر می‌شود؟',
        'بله، در بخش کارت پی‌بانک، رمز امنیتی 3D-Secure هر ۳۰ ثانیه با الگوریتم رمزنگاری تولید می‌شود و فقط برای یک تراکنش اینترنتی اعتبار دارد.',
      ),
      (
        'f7',
        'kyc',
        'سطوح احراز هویت در پی‌بانک چگونه است؟',
        'سطح ۱ با ثبت‌نام شماره موبایل فعال می‌شود (سقف ۵۰ هزار افغانی). سطح ۲ با اسکن تذکره الکترونیکی و تراشهٔ NFC تا ۵۰۰ هزار افغانی باز می‌شود و سطح ۳ با مراجعهٔ حضوری به نمایندگی سقف ۵ میلیون افغانی را فعال می‌سازد.',
      ),
      (
        'f8',
        'kyc',
        'تأیید تذکره الکترونیکی چقدر زمان می‌برد؟',
        'با اسکن نوری تذکره الکترونیکی، خوانش تراشهٔ NFC و بررسی زنده بودن چهره (Liveness)، احراز هویت سطح ۲ به صورت خودکار و در کمتر از ۲ دقیقه تأیید می‌گردد.',
      ),
      (
        'f9',
        'security',
        'پرداخت بل برق برشنا و خرید کریدت موبایل چطور انجام می‌شود؟',
        'در تب «خدمات»، با وارد کردن نمبر حساب برشنا یا شماره موبایل (روشن، اتصالات، افغان بیسیم، سلام و ام‌تی‌ان)، مبلغ بدون هیچ کارمزدی پرداخت شده و رسید رسمی صادر می‌گردد.',
      ),
      (
        'f10',
        'security',
        'اگر گوشی من مفقود شود، چطور حسابم را ایمن کنم؟',
        'با تماس فوری با مرکز ۱۵۲۴ یا ورود از دستگاه دیگر به بخش «حریم خصوصی و امنیت > دستگاه‌های متصل»، دسترسی گوشی قبلی را در یک لحظه قطع و کارت خود را مسدود کنید.',
      ),
      (
        'f11',
        'security',
        'امتیازهای بخش پاداش‌ها چگونه به پول نقد افغانی تبدیل می‌شوند؟',
        'با انجام مأموریت‌های بانکی، پرداخت بل برشنا یا دعوت دوستان، پاداش نقدی مستقیماً در خزانهٔ پاداش شما ذخیره شده و با یک لمس به موجودی اصلی افغانی واریز می‌شود.',
      ),
      (
        'f12',
        'transfer',
        'آیا رسیدهای پی‌بانک در صرافی‌ها و ادارات معتبر است؟',
        'بله، تمامی رسیدهای صادرشده دارای کد پیگیری یکتا، امضای رمزنگاری پی‌بانک، تاریخ هجری شمسی و مبلغ به حروف دری هستند و از طریق کد QR قابل استعلام می‌باشند.',
      ),
    ];

    const cats = <(String, String)>[
      ('all', 'همه (۱۲)'),
      ('transfer', 'انتقال پول'),
      ('card', 'کارت اف‌پی'),
      ('kyc', 'احراز هویت'),
      ('security', 'امنیت و برشنا'),
    ];

    const catLabels = <String, String>{
      'transfer': 'انتقال و تسویه',
      'card': 'کارت AfPay',
      'kyc': 'احراز و سقف',
      'security': 'امنیت و خدمات',
    };

    final q = _faqSearchCtrl.text.trim();
    final filtered = faqs.where(((String, String, String, String) f) {
      if (_faqCategory != 'all' && f.$2 != _faqCategory) return false;
      if (q.isEmpty) return true;
      return f.$3.contains(q) || f.$4.contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'مرکز راهنما و پرسش‌های متداول',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${AfghanDariFormatters.toPersianDigits(filtered.length.toString())} پرسش',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.search_rounded, size: 19, color: p.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _faqSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'جستجو در پرسش‌ها (مثلاً: تذکره، کارت، برشنا)...',
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          hintStyle: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    if (q.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _faqSearchCtrl.clear()),
                        child: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: cats.map(((String, String) c) {
                    final active = _faqCategory == c.$1;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onTap: () => setState(() => _faqCategory = c.$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? p.pistachioInk : p.subtle,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: active ? p.pistachioInk : p.border,
                            ),
                          ),
                          child: Text(
                            c.$2,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                              color: active
                                  ? (Theme.of(context).brightness == Brightness.dark
                                      ? const Color(0xFF0B1F0E)
                                      : Colors.white)
                                  : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        for (var i = 0; i < filtered.length; i++) ...<Widget>[
          Builder(
            builder: (_) {
              final item = filtered[i];
              final isOpen = _expandedFaqId == item.$1;
              final tagLabel = catLabels[item.$2] ?? 'راهنما';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isOpen ? p.pistachioInk.withValues(alpha: 0.55) : p.border,
                      width: isOpen ? 1.4 : 1.0,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _expandedFaqId = isOpen ? null : item.$1),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isOpen ? const Color(0xFFA3E063) : p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  AfghanDariFormatters.toPersianDigits('${i + 1}'),
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: isOpen ? const Color(0xFF0B1F0E) : p.pistachioInk,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.$3,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13.8,
                                        fontWeight: FontWeight.w800,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      tagLabel,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.subtle,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isOpen
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 19,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ],
                          ),
                          if (isOpen) ...<Widget>[
                            const SizedBox(height: 12),
                            Divider(height: 1, color: p.border),
                            const SizedBox(height: 12),
                            Text(
                              item.$4,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13,
                                height: 1.68,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],

        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 20,
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.pistachioSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: SupportHeadsetIconSvg(size: 20, color: p.pistachioInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'پاسخ پرسش خود را نیافتید؟',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'پشتیبانی ۲۴ ساعته پی‌بانک (مرکز تماس ۱۵۲۴) آماده پاسخگویی است',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _setSubView('support'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3E063),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'گفتگو',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0B1F0E),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoIdentityRow(
    PBankPalette p, {
    required IconData icon,
    required String value,
    required String label,
    required Widget trailing,
    bool ltr = false,
  }) {
    final valText = Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: ltr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: ltr ? 13.5 : 14.5,
        fontWeight: FontWeight.w700,
        color: p.textPrimary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: p.pistachioSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: p.pistachioInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ltr ? Directionality(textDirection: TextDirection.ltr, child: valText) : valText,
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 11.5, color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }

  Widget _secTapRow(
    PBankPalette p,
    IconData icon,
    String title,
    String val, {
    required VoidCallback onTap,
    bool ltrVal = false,
  }) {
    final v = Text(
      val,
      style: TextStyle(
        fontFamily: ltrVal ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: p.pistachioInk,
      ),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 19, color: p.textPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ltrVal ? Directionality(textDirection: TextDirection.ltr, child: v) : v,
          ],
        ),
      ),
    );
  }

  Widget _switchRow(
    PBankPalette p, {
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(!value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 50,
                height: 29,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: value
                      ? const LinearGradient(
                          colors: <Color>[Color(0xFFA3E063), Color(0xFF7CCB3B)],
                        )
                      : null,
                  color: value
                      ? null
                      : (p.isDark ? const Color(0xFF232B25) : const Color(0xFFDCE2DD)),
                  border: Border.all(
                    color: value ? const Color(0xFF67B826) : p.border,
                    width: 1.1,
                  ),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: value ? const Color(0xFF0B1F0E) : Colors.white,
                    ),
                    child: Icon(
                      value ? Icons.check_rounded : Icons.remove_rounded,
                      size: 13,
                      color: value ? const Color(0xFFA3E063) : p.textTertiary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _radioCircle(PBankPalette p, bool selected) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? p.pistachioInk : p.textSecondary,
          width: 2,
        ),
      ),
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: p.pistachioInk,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}
