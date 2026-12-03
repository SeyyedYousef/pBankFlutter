import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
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

class _TicketItem {
  _TicketItem({
    required this.id,
    required this.code,
    required this.title,
    required this.categoryFa,
    required this.dateFa,
    required this.userText,
    required this.bankReply,
  });

  final String id;
  final String code;
  final String title;
  final String categoryFa;
  final String dateFa;
  String userText;
  String bankReply;
}

/// 1:1 Pixel-Exact Clone of `src/components/ProfileTab.tsx` (`حساب من`).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.wallet,
    required this.selectedThemeIndex,
    required this.onSelectThemeIndex,
    required this.onOpenKyc,
    required this.onOpenWhiteCard,
    required this.onOpenPremium,
    this.transactions = const <TransactionRecordEntity>[],
    this.whiteCardBuilder,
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
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final int selectedThemeIndex; // 0 = light, 1 = dark, 2 = amoled
  final ValueChanged<int> onSelectThemeIndex;
  final VoidCallback onOpenKyc;
  final VoidCallback onOpenWhiteCard;
  final VoidCallback onOpenPremium;
  final WidgetBuilder? whiteCardBuilder;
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
  String? _usernameError;

  late final TextEditingController _fullNameCtrl =
      TextEditingController(text: widget.wallet.fullNameDari);
  late final TextEditingController _bioCtrl = TextEditingController(text: widget.wallet.bioDari);
  late final TextEditingController _usernameCtrl = TextEditingController(
    text: widget.wallet.pbankAlias.replaceFirst('@', ''),
  );

  // Appearance state
  bool _autoNightEnabled = true;
  String _autoNightMode = 'scheduled'; // 'scheduled' | 'system' | 'battery'
  String _selectedAppIcon = 'classic'; // 'classic' | 'obsidian' | 'crystal' | 'gold'
  String _appIconNotice = '';
  int _fontScale = 100; // 90 | 100 | 110 | 120
  bool _boldAmounts = true;
  bool _highRefreshRate = true;
  bool _reducedBlur = false;

  // Privacy & Security state
  late bool _twoFactorLocal = widget.twoFactorEnabled;
  bool _pinLockEnabled = false;
  bool _passkeyEnabled = false;
  bool _streetModeEnabled = false;
  int _streetModeCapAfn = 10000;
  final String _securityEmail = '';
  String _selfDestructMonths = '12';
  final Map<String, String> _privacyRules = <String, String>{
    'phone': 'مخاطبین من',
    'lastSeen': 'هیچ‌کس',
    'avatar': 'همه',
    'birthdate': 'مخاطبین من',
    'bio': 'همه',
  };

  // Notifications state (driven by real transactions + system security status)
  bool _txPushAlerts = true;
  bool _depositAlerts = true;
  bool _withdrawAlerts = true;
  bool _weeklySummaryAlerts = true;
  bool _showAmountOnLockScreen = true;
  bool _showSenderOnLockScreen = true;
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
        body: 'اتصال رمزنگاری‌شده حساب افغانی شما برقرار است و تمام اعلان‌های مالی در این بخش ثبت می‌شوند.',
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
  bool _newDeviceBiometricGuard = true;

  // Language & Regional state
  String _selectedLang = 'fa';
  String _numeralFormat = 'persian';
  String _calendarFormat = 'shamsi';
  String _weekStartDay = 'saturday';
  bool _spellOutAmounts = true;
  bool _autoTranslateMerchants = true;
  String _langNotice = '';

  // Support & FAQ state (clean zero-mock tickets)
  String _copiedSupportInfo = '';
  bool _emergencyCardFrozen = false;
  final TextEditingController _supportChatCtrl = TextEditingController();
  final List<(bool isUser, String text, String time)> _chatMessages = <(bool, String, String)>[
    (
      false,
      'سلام، به پشتیبانی ۲۴ ساعته پی‌بانک خوش آمدید. سوال یا درخواست خود را بنویسید تا کارشناسان حساب پاسخگوی شما باشند.',
      'آنلاین',
    ),
  ];
  final List<_TicketItem> _tickets = <_TicketItem>[];
  final TextEditingController _faqSearchCtrl = TextEditingController();
  String _faqCategory = 'all';
  String? _expandedFaqId = 'f1';
  final Map<String, String> _faqHelpful = <String, String>{};

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _bioCtrl.dispose();
    _usernameCtrl.dispose();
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
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'موجودی افغانی و اطلاعات حساب شما کاملاً محفوظ است. برای ورود دوباره به کد تأیید شماره موبایل نیاز خواهید داشت.',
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
                            fontWeight: FontWeight.w900,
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

  void _openOfficialCertificateSheet(PBankPalette p) {
    final fullShare =
        'مشخصات حساب رسمی پی‌بانک (افغانی)\nصاحب حساب: ${widget.wallet.fullNameDari}\nشماره حساب (IBAN): ${widget.wallet.afghanIban}\nشناسه پی‌بانک: @$_cleanUsername\nشماره موبایل: $_formattedPhone';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
            return Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      PBankCircleIconButton(
                        size: 34,
                        backgroundColor: p.subtle,
                        onTap: () => Navigator.of(sheetCtx).pop(),
                        child: Icon(Icons.close_rounded, size: 17, color: p.textSecondary),
                      ),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      const SizedBox(width: 34),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PBankPlatinumCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 36,
                                  height: 36,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: const Color(0x2EA8E66B),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: const Color(0x59A8E66B)),
                                  ),
                                  child: const Text(
                                    'P',
                                    style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFFA8E66B),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'گواهی رسمی حساب بانکی',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'پیشگام بانک افغانستان · IBAN رسمی',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        color: Color(0xFF9EA9A1),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0x2EA8E66B),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'معتبر ✓',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFA8E66B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(height: 1, color: Colors.white12),
                        const SizedBox(height: 12),
                        _certRow('صاحب حساب:', widget.wallet.fullNameDari),
                        const SizedBox(height: 8),
                        _certRow('واحد پول و نوع حساب:', 'حساب جاری افغانی (AFN)'),
                        const SizedBox(height: 8),
                        _certRow('شناسه دریافت فوری:', '@$_cleanUsername', isGreenLtr: true),
                        const SizedBox(height: 10),
                        Container(height: 1, color: Colors.white12),
                        const SizedBox(height: 10),
                        const Text(
                          'شماره حساب استاندارد بانکی (IBAN):',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            color: Color(0xFF9EA9A1),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            widget.wallet.afghanIban,
                            style: const TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                              color: Color(0xFFA8E66B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PBankPrimaryPillButton(
                          height: 48,
                          usePistachio: true,
                          icon: Icons.copy_rounded,
                          label: _copiedAccountSummary ? 'کپی شد ✓' : 'کپی متن گواهی',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: fullShare));
                            setState(() => _copiedAccountSummary = true);
                            setSheetState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PBankPrimaryPillButton(
                          height: 48,
                          usePistachio: false,
                          icon: Icons.qr_code_2_rounded,
                          label: 'نمایش کد QR',
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            widget.onOpenQr?.call();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _certRow(String label, String val, {bool isGreenLtr = false}) {
    final textWidget = Text(
      val,
      style: TextStyle(
        fontFamily: isGreenLtr ? 'JetBrainsMono' : 'Vazirmatn',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: isGreenLtr ? const Color(0xFFA8E66B) : Colors.white,
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 13,
            color: Color(0xFF9EA9A1),
          ),
        ),
        isGreenLtr
            ? Directionality(textDirection: TextDirection.ltr, child: textWidget)
            : textWidget,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_subView != 'main') {
      return _buildActiveSubView(context, p, isDark);
    }

    final kycStatus = widget.wallet.kycStatus;
    final isVerified = widget.wallet.isKycVerified;

    final appearanceSub = switch (widget.selectedThemeIndex) {
      2 => 'مشکی مطلق OLED · آیکون و اندازه متن',
      1 => 'حالت تیره · حالت شب خودکار · آیکون برنامه',
      _ => 'حالت روشن · حالت شب خودکار · آیکون برنامه',
    };

    final notifSub = _unreadNotifCount > 0
        ? '${AfghanDariFormatters.toPersianDigits('$_unreadNotifCount')} پیام جدید · تاریخچه، صدای اعلان و صفحه قفل'
        : 'تاریخچه اعلان‌ها · حریم خصوصی صفحه قفل و صداها';

    final langSub = switch (_selectedLang) {
      'ps' => 'پشتو · تقویم هجری شمسی',
      'en' => 'English · International',
      _ => 'فارسی دری · تقویم هجری شمسی',
    };

    final mainRows = <({
      String id,
      String title,
      String subtitle,
      IconData icon,
      Color bg,
      Color fg,
    })>[
      (
        id: 'account',
        title: 'حساب کاربری',
        subtitle: 'نام و نام خانوادگی، شماره حساب، تاریخ تولد',
        icon: Icons.person_outline_rounded,
        bg: isDark ? const Color(0xFFA8E66B) : const Color(0xFF111512),
        fg: isDark ? const Color(0xFF0B1F0E) : const Color(0xFFA8E66B),
      ),
      (
        id: 'cards',
        title: 'کارت‌ها و سقف تراکنش',
        subtitle: 'کارت سفید، اتصال با کد QR، سقف روزانه و ماهانه',
        icon: Icons.credit_card_rounded,
        bg: isDark ? const Color(0x2EA8E66B) : const Color(0xFF215928),
        fg: isDark ? const Color(0xFFA8E66B) : Colors.white,
      ),
      (
        id: 'security',
        title: 'حریم خصوصی و امنیت',
        subtitle: 'آخرین بازدید، دستگاه‌ها، کلیدهای عبور',
        icon: Icons.vpn_key_outlined,
        bg: p.pistachioSoft,
        fg: p.pistachioInk,
      ),
      (
        id: 'appearance',
        title: 'تنظیمات ظاهر',
        subtitle: appearanceSub,
        icon: Icons.palette_outlined,
        bg: p.subtle,
        fg: p.textPrimary,
      ),
      (
        id: 'notifications',
        title: 'اعلان‌ها و صداها',
        subtitle: notifSub,
        icon: Icons.notifications_none_rounded,
        bg: p.pistachioSoft,
        fg: p.pistachioInk,
      ),
      (
        id: 'devices',
        title: 'دستگاه‌ها',
        subtitle:
            '${AfghanDariFormatters.toPersianDigits('${widget.activeDevices.isEmpty ? 1 : widget.activeDevices.length}')} نشست فعال · مدیریت دسترسی دستگاه‌ها',
        icon: Icons.devices_rounded,
        bg: p.subtle,
        fg: p.textPrimary,
      ),
      (
        id: 'language',
        title: 'زبان و فرمت نمایش',
        subtitle: langSub,
        icon: Icons.language_rounded,
        bg: p.pistachioSoft,
        fg: p.pistachioInk,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: <Widget>[
        // Top Floating Action Row (`ProfileTab.tsx` lines 8588–8614)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            PBankCircleIconButton(
              semanticLabel: 'تغییر تم روشن و تاریک',
              onTap: () => widget.onSelectThemeIndex(isDark ? 0 : 1),
              child: Icon(
                isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                size: 19,
                color: p.textPrimary,
              ),
            ),
            PBankCircleIconButton(
              semanticLabel: 'بارکد QR من',
              onTap: () => widget.onOpenQr?.call(),
              child: Icon(Icons.qr_code_2_rounded, size: 20, color: p.textPrimary),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Centered Hero Identity (`92x92` Avatar + Camera Badge + Name + Verified + Phone/@username + Bio)
        Column(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: p.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                  child: UserAvatarRender(
                    customPhotoAsset: widget.wallet.avatarAsset.isNotEmpty
                        ? widget.wallet.avatarAsset
                        : null,
                    fallbackName: widget.wallet.displayNameDari,
                    size: 92,
                  ),
                ),
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: () => setState(() => _showAvatarPicker = !_showAvatarPicker),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFA3E063),
                        shape: BoxShape.circle,
                        border: Border.all(color: p.canvas, width: 2),
                      ),
                      child: const Icon(
                        Icons.camera_alt_outlined,
                        size: 16,
                        color: Color(0xFF0E2412),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  widget.wallet.displayNameDari,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                  ),
                ),
                if (isVerified) ...<Widget>[
                  const SizedBox(width: 6),
                  const TelegramVerifiedBadgeSvg(size: 18),
                ],
              ],
            ),
            const SizedBox(height: 3),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '$_formattedPhone · @$_cleanUsername',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ),
            if (_bioCtrl.text.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _bioCtrl.text.trim(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    height: 1.55,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),

        if (_showAvatarPicker) ...<Widget>[
          const SizedBox(height: 12),
          PBankSurfaceCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GestureDetector(
                  onTap: () {
                    widget.onUpdateAvatar?.call('assets/avatars/user-yousef.jpg');
                    setState(() => _showAvatarPicker = false);
                  },
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.file_upload_outlined, size: 17, color: p.pistachioInk),
                        const SizedBox(width: 6),
                        Text(
                          'انتخاب عکس از گالری',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.wallet.avatarAsset.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      widget.onUpdateAvatar?.call('');
                      setState(() => _showAvatarPicker = false);
                    },
                    child: Container(
                      height: 40,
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
                            'حذف عکس (نمایش حرف اول نام)',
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
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),

        // CARD 1: `احراز هویت حساب`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'احراز هویت حساب',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: p.pistachioInk,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isVerified ? p.pistachioSoft : p.subtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isVerified
                          ? 'تأیید شده'
                          : kycStatus == 'pending'
                              ? 'در حال بررسی'
                              : kycStatus == 'rejected'
                                  ? 'نیازمند اصلاح'
                                  : 'تأیید نشده',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isVerified ? p.pistachioInk : p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: widget.onOpenKyc,
                borderRadius: BorderRadius.circular(14),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFFA8E66B) : const Color(0xFF215928),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.verified_user_outlined,
                        size: 20,
                        color: isDark ? const Color(0xFF0B1F0E) : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isVerified
                                ? 'هویت بانکی شما تأیید شده است'
                                : 'تأیید هویت با تذکره الکترونیکی',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isVerified
                                ? 'نام رسمی ثبت شده و تمام خدمات ارسال پول فعال است'
                                : 'کمتر از ۲ دقیقه زمان می‌برد؛ ارسال پول را فعال کنید',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 20, color: p.textSecondary),
                  ],
                ),
              ),
              if (!isVerified) ...<Widget>[
                const SizedBox(height: 12),
                PBankPrimaryPillButton(
                  height: 50,
                  usePistachio: true,
                  icon: Icons.verified_user_outlined,
                  label: 'شروع احراز هویت',
                  onPressed: widget.onOpenKyc,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // CARD 2: 7 Core Wallet Settings Rows (`ProfileTab.tsx` lines 8795–8828)
        PBankSurfaceCard(
          padding: const EdgeInsets.all(8),
          borderRadius: 24,
          child: Column(
            children: List<Widget>.generate(mainRows.length, (int idx) {
              final row = mainRows[idx];
              return Column(
                children: <Widget>[
                  if (idx > 0)
                    Divider(height: 1, indent: 56, endIndent: 8, color: p.border),
                  InkWell(
                    onTap: () => _setSubView(row.id),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: row.bg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(row.icon, size: 19, color: row.fg),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  row.title,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  row.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 19, color: p.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        // CARD 3: `پی‌بانک پریمیوم`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(8),
          borderRadius: 24,
          child: InkWell(
            onTap: widget.onOpenPremium,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.auto_awesome_outlined, size: 19, color: p.pistachioInk),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text(
                              'پی‌بانک پریمیوم',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 5),
                            const TelegramVerifiedBadgeSvg(size: 16),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: p.pistachioSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                widget.wallet.isPremium ? 'فعال' : '۵۵٪ تخفیف ۶ ماهه',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.pistachioInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'تیک آبی · هاله نورانی · رادار آنلاین و ۹ قابلیت ویژه',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 19, color: p.textSecondary),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // CARD 4: `راهنمایی و پشتیبانی` + `خروج از حساب کاربری`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'راهنمایی و پشتیبانی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _setSubView('support'),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.pistachioSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.chat_bubble_outline_rounded, size: 19, color: p.pistachioInk),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'پشتیبانی ۲۴ ساعته پی‌بانک',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'گفتگوی آنلاین · پیگیری تراکنش · تماس مستقیم ۱۵۲۴',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 19, color: p.textSecondary),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: p.border),
              InkWell(
                onTap: () => _setSubView('faq'),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.help_outline_rounded, size: 19, color: p.textPrimary),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'پرسش‌های متداول پی‌بانک',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'راهنمای کارمزدها · تذکره الکترونیکی · امنیت حساب',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 19, color: p.textSecondary),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: p.border),
              InkWell(
                onTap: () => _openLogoutConfirmSheet(p),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.only(top: 11, bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.dangerRed.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.logout_rounded, size: 19, color: p.dangerRed),
                      ),
                      const SizedBox(width: 13),
                      Text(
                        'خروج از حساب کاربری',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: p.dangerRed,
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

  // ===========================================================================
  // INLINE SUB-VIEWS (`account`, `username_edit`, `cards`, `security`,
  // `appearance`, `notifications`, `notif_history`, `devices`, `language`,
  // `support`, `support_chat`, `faq`)
  // ===========================================================================
  Widget _buildActiveSubView(BuildContext context, PBankPalette p, bool isDark) {
    if (_subView == 'account') return _buildAccountSubView(p);
    if (_subView == 'username_edit') return _buildUsernameEditSubView(p);

    final title = switch (_subView) {
      'cards' => 'کارت‌ها و سقف تراکنش',
      'security' => 'حریم خصوصی و امنیت',
      'appearance' => 'تنظیمات ظاهر',
      'notifications' => 'اعلان‌ها و صداها',
      'notif_history' => 'تاریخچه اعلان‌ها',
      'devices' => 'دستگاه‌ها',
      'language' => 'زبان و فرمت نمایش',
      'support' => 'پشتیبانی ۲۴ ساعته',
      'support_chat' => 'گفتگوی آنلاین پشتیبانی',
      'faq' => 'پرسش‌های متداول',
      _ => 'تنظیمات',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: <Widget>[
        // Clean Sub-View Header
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.7))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              PBankCircleIconButton(
                size: 40,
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
                      fontWeight: FontWeight.w900,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 40),
            ],
          ),
        ),
        const SizedBox(height: 16),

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
                size: 40,
                onTap: () => _setSubView('main'),
                child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
              ),
              Text(
                'حساب کاربری',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton(
                  onPressed: () {
                    final nextName = _fullNameCtrl.text.trim();
                    widget.onUpdateProfile?.call(
                      fullNameDari: nextName.isNotEmpty ? nextName : null,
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
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'نام نمایشی صاحب حساب',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  Row(
                    children: <Widget>[
                      Icon(Icons.verified_user_outlined, size: 14, color: p.pistachioInk),
                      const SizedBox(width: 4),
                      Text(
                        'حساب رسمی',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _fullNameCtrl,
                onChanged: (_) => setState(() => _savedBioToast = false),
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'نام و تخلص خود را وارد کنید...',
                  filled: true,
                  fillColor: p.subtle,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          borderRadius: 24,
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _bioCtrl,
                  maxLength: 70,
                  onChanged: (_) => setState(() => _savedBioToast = false),
                  decoration: InputDecoration(
                    hintText: 'بیوگرافی شما...',
                    counterText: '',
                    border: InputBorder.none,
                    hintStyle: TextStyle(fontFamily: 'Vazirmatn', color: p.textSecondary),
                  ),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Text(
                AfghanDariFormatters.toPersianDigits('$remainingChars'),
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'می‌توانید یک جمله کوتاه درباره شخصیت، دیدگاه یا حرفه خودتان بنویسید و دکمه «ذخیره» را بزنید.',
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, color: p.textSecondary),
          ),
        ),
        const SizedBox(height: 14),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 24,
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'اطلاعات حساب و هویت',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openOfficialCertificateSheet(p),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.description_outlined, size: 15, color: p.pistachioInk),
                        const SizedBox(width: 4),
                        Text(
                          'گواهی رسمی حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _infoIdentityRow(
                p,
                icon: Icons.phone_outlined,
                value: _formattedPhone,
                label: 'شماره موبایل ثبت‌شده',
                ltr: true,
                trailing: Icon(Icons.lock_outline_rounded, size: 16, color: p.textSecondary),
              ),
              Divider(height: 18, color: p.border),
              InkWell(
                onTap: () => _setSubView('username_edit'),
                child: _infoIdentityRow(
                  p,
                  icon: Icons.alternate_email_rounded,
                  value: '@$_cleanUsername',
                  label: 'نام کاربری و لینک دریافت پول',
                  ltr: true,
                  trailing: Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
                ),
              ),
              Divider(height: 18, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.cake_outlined,
                value: widget.wallet.birthDateDari,
                label: 'تاریخ تولد (استخراج‌شده از تذکره)',
                trailing: Icon(Icons.lock_outline_rounded, size: 16, color: p.textSecondary),
              ),
              Divider(height: 18, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.account_balance_outlined,
                value: widget.wallet.afghanIban,
                label: 'شماره حساب افغانی (IBAN)',
                ltr: true,
                trailing: GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: widget.wallet.afghanIban));
                    setState(() => _copiedIban = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      _copiedIban ? 'کپی شد' : 'کپی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.pistachioInk,
                      ),
                    ),
                  ),
                ),
              ),
              Divider(height: 18, color: p.border),
              _infoIdentityRow(
                p,
                icon: Icons.verified_user_outlined,
                value: AfghanDariFormatters.toPersianDigits(widget.wallet.tazkiraNumber),
                label: 'شماره تذکره الکترونیکی (e-Tazkira)',
                ltr: true,
                trailing: Icon(Icons.lock_outline_rounded, size: 16, color: p.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(
                            text: '${widget.wallet.fullNameDari} | ${widget.wallet.afghanIban}',
                          ),
                        );
                        setState(() => _copiedAccountSummary = true);
                      },
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          _copiedAccountSummary ? 'مشخصات کپی شد ✓' : 'کپی مشخصات حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _openOfficialCertificateSheet(p),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.pistachioSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'گواهی شماره حساب',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUsernameEditSubView(PBankPalette p) {
    final clean = _usernameCtrl.text.trim().replaceFirst('@', '').toLowerCase();
    // Silent O(1) on-device Bloom Filter check (Telegram-style, zero technical noise shown to user)
    final bloomProbe = PBankUsernameBloomDirectory.instance.probeUsername(
      clean,
      currentOwnHandle: _cleanUsername,
    );
    final isTaken = clean.length >= 5 && bloomProbe.possiblyTakenInFilter;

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
                size: 40,
                onTap: () => _setSubView('account'),
                child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
              ),
              Text(
                'نام کاربری',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton(
                  onPressed: () {
                    if (!RegExp(r'^[a-z0-9_]{5,24}$').hasMatch(clean)) {
                      setState(
                        () => _usernameError =
                            'نام کاربری باید بین ۵ تا ۲۴ کاراکتر انگلیسی کوچک، عدد یا زیرخط باشد.',
                      );
                      return;
                    }
                    if (isTaken) {
                      setState(
                        () => _usernameError = 'این نام کاربری قبلاً توسط کاربر دیگری ثبت شده است.',
                      );
                      return;
                    }
                    setState(() => _usernameError = null);
                    widget.onUpdateProfile?.call(pbankAlias: '@$clean');
                    _setSubView('account');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA3E063),
                    foregroundColor: const Color(0xFF0E2412),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'ذخیره',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'نام کاربری اختصاصی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  Text(
                    clean.length < 5
                        ? 'حداقل ۵ حرف'
                        : isTaken
                            ? 'قبلاً ثبت شده است'
                            : 'این نام کاربری آزاد است ✓',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: clean.length < 5
                          ? p.textSecondary
                          : (isTaken ? p.dangerRed : p.pistachioInk),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: <Widget>[
                      Text(
                        'pbank.af/',
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _usernameCtrl,
                          onChanged: (_) => setState(() => _usernameError = null),
                          decoration: const InputDecoration(border: InputBorder.none),
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (bloomProbe.confusableWarningDari != null && clean.length >= 5) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  bloomProbe.confusableWarningDari!,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.dangerRed,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: 'https://pbank.af/$clean'));
                  setState(() => _copiedUsernameLink = true);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        _copiedUsernameLink ? 'لینک کپی شد ✓' : 'کپی لینک دریافت مستقیم',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: p.pistachioInk,
                        ),
                      ),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          'pbank.af/$clean',
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_usernameError != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _usernameError!,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.dangerRed,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'با انتخاب نام کاربری، دوستان و مشتریان شما می‌توانند بدون نیاز به شماره حساب طولانی یا شماره موبایل، مستقیماً از طریق لینک بالا برایتان پول بفرستند.',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              height: 1.6,
              color: p.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppearanceBody(PBankPalette p) {
    const themeModes = <(int, String, String)>[
      (0, 'روشن (روز)', 'پس‌زمینه روشن و استاندارد پی‌بانک'),
      (1, 'تیره (شب)', 'رنگ‌بندی تیره و ملایم برای مطالعه در شب'),
      (2, 'مشکی مطلق (AMOLED)', 'خاموشی کامل پیکسل‌ها و کاهش مصرف باتری'),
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
        // Card 1: `حالت نمایش صفحه`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'حالت نمایش صفحه',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < themeModes.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 16, color: p.border),
                InkWell(
                  onTap: () => widget.onSelectThemeIndex(themeModes[i].$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                themeModes[i].$2,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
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
                        _radioCircle(p, widget.selectedThemeIndex == themeModes[i].$1),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 2: `تغییر خودکار پوسته`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'تغییر خودکار پوسته',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'حالت شب خودکار',
                subtitle: _autoNightEnabled ? 'فعال از غروب تا طلوع آفتاب' : 'غیرفعال',
                value: _autoNightEnabled,
                onChanged: (bool v) => setState(() => _autoNightEnabled = v),
              ),
              if (_autoNightEnabled) ...<Widget>[
                Divider(height: 18, color: p.border),
                _autoNightOption(p, 'scheduled', 'بر اساس غروب و طلوع آفتاب', '۱۷:۱۵ تا ۰۶:۱۰'),
                Divider(height: 18, color: p.border),
                _autoNightOption(p, 'system', 'هماهنگ با پوسته سیستم گوشی', 'اندروید'),
                Divider(height: 18, color: p.border),
                _autoNightOption(p, 'battery', 'هنگام کاهش شارژ باتری زیر ۲۰٪', 'مشکی مطلق'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 3: `آیکون برنامه`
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
                      fontWeight: FontWeight.w800,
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
                        _appIconNotice = 'آیکون «${item.$2}» انتخاب شد';
                      }),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: active ? p.pistachioSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: active ? p.pistachioInk : p.border,
                          ),
                        ),
                        child: Column(
                          children: <Widget>[
                            Container(
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: item.$3,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                'P',
                                style: TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: item.$4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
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

        // Card 4: `اندازه متن` + `درشت‌نمایی مبالغ بانکی`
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
                    'اندازه متن',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  Text(
                    fontSteps.firstWhere(((int, String) s) => s.$1 == _fontScale).$2,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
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
                      onTap: () => setState(() => _fontScale = st.$1),
                      child: Container(
                        height: 36,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(11),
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
        const SizedBox(height: 12),

        // Card 5: `پویانمایی و عملکرد`
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'پویانمایی و عملکرد',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'پویانمایی روان ۱۲۰ هرتز',
                subtitle: 'حرکت نرم صفحات در نمایشگرهای سریع',
                value: _highRefreshRate,
                onChanged: (bool v) => setState(() => _highRefreshRate = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'کاهش افکت‌های شیشه‌ای',
                subtitle: 'بهینه‌سازی سرعت و کاهش مصرف باتری',
                value: _reducedBlur,
                onChanged: (bool v) => setState(() => _reducedBlur = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _autoNightOption(PBankPalette p, String id, String label, String meta) {
    final active = _autoNightMode == id;
    return InkWell(
      onTap: () => setState(() => _autoNightMode = id),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: p.textPrimary),
            ),
          ),
          Text(
            meta,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, color: p.textSecondary),
          ),
          const SizedBox(width: 8),
          _radioCircle(p, active),
        ],
      ),
    );
  }

  Widget _buildSecurityBody(PBankPalette p) {
    const privacyFields = <(String, String)>[
      ('phone', 'شماره موبایل'),
      ('lastSeen', 'آخرین بازدید و آنلاین بودن'),
      ('avatar', 'عکس‌های پروفایل'),
      ('birthdate', 'تاریخ تولد'),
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
                'امنیت',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _secTapRow(
                p,
                Icons.verified_user_outlined,
                'تأیید دو مرحله‌ای',
                _twoFactorLocal ? 'فعال' : 'غیرفعال',
                onTap: () {
                  setState(() => _twoFactorLocal = !_twoFactorLocal);
                  widget.onToggleSecurityFlag?.call(twoFactor: _twoFactorLocal);
                },
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.lock_outline_rounded,
                'قفل با گذرواژه',
                _pinLockEnabled ? 'فعال' : 'غیرفعال',
                onTap: () => setState(() => _pinLockEnabled = !_pinLockEnabled),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.vpn_key_outlined,
                'کلیدهای عبور',
                _passkeyEnabled ? '۱ فعال' : 'غیرفعال',
                onTap: () => setState(() => _passkeyEnabled = !_passkeyEnabled),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.mail_outline_rounded,
                'ایمیل بازیابی حساب',
                _securityEmail.isEmpty ? 'ثبت نشده' : _maskEmail(_securityEmail),
                ltrVal: _securityEmail.isNotEmpty,
                onTap: () {},
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.devices_rounded,
                'دستگاه‌ها',
                AfghanDariFormatters.toPersianDigits(
                  '${widget.activeDevices.isEmpty ? 1 : widget.activeDevices.length}',
                ),
                onTap: () => _setSubView('devices'),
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
                'حریم خصوصی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < privacyFields.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 18, color: p.border),
                InkWell(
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
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        privacyFields[i].$2,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        _privacyRules[privacyFields[i].$1] ?? 'همه',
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
                'محافظت از اطلاعات مالی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'مخفی‌سازی موجودی حساب',
                subtitle: 'پوشاندن مبلغ موجودی افغانی با ستاره در صفحه خانه',
                value: widget.balanceHidden,
                onChanged: (_) => widget.onToggleBalanceHidden?.call(),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'محافظت در برابر اسکرین‌شات امنیتی',
                subtitle: 'جلوگیری از ثبت تصویر صفحه در بخش‌های رمز و اطلاعات کارت',
                value: widget.screenshotProtectionEnabled,
                onChanged: (bool v) => widget.onToggleSecurityFlag?.call(screenshotGuard: v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'حالت حفاظت بیرون از خانه (Street Mode)',
                subtitle: _streetModeEnabled
                    ? 'سقف مجاز خارج از وای‌فای امن: ${AfghanDariFormatters.formatWebAfn(_streetModeCapAfn)} افغانی (نیازمند چهره زنده برای مبالغ بیشتر)'
                    : 'غیرفعال · بدون محدودیت مکانی',
                value: _streetModeEnabled,
                onChanged: (bool v) => setState(() => _streetModeEnabled = v),
              ),
              if (_streetModeEnabled) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  children: <int>[5000, 10000, 25000].map((int cap) {
                    final active = _streetModeCapAfn == cap;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _streetModeCapAfn = cap),
                        child: Container(
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? p.pistachioSoft : p.subtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active ? p.pistachioInk : p.border,
                            ),
                          ),
                          child: Text(
                            '${AfghanDariFormatters.formatWebAfn(cap)} ؋',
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
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: InkWell(
            onTap: () {
              setState(() {
                _selfDestructMonths = _selfDestructMonths == '12'
                    ? '6'
                    : _selfDestructMonths == '6'
                        ? '24'
                        : '12';
              });
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'اگر آنلاین نباشم به مدت',
                  style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14.5, color: p.textPrimary),
                ),
                Text(
                  _selfDestructMonths == '6'
                      ? '۶ ماه'
                      : _selfDestructMonths == '24'
                          ? '۲ سال'
                          : '۱ سال',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationsBody(PBankPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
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
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    Text(
                      _unreadNotifCount > 0
                          ? '${AfghanDariFormatters.toPersianDigits('$_unreadNotifCount')} پیام جدید'
                          : '${AfghanDariFormatters.toPersianDigits('${_liveNotifications.length}')} پیام',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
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
                'اعلان‌های مالی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'اعلان لحظه‌ای تراکنش‌ها',
                subtitle: 'با هر تغییر در موجودی حساب، همان ثانیه باخبر شوید',
                value: _txPushAlerts,
                onChanged: (bool v) => setState(() => _txPushAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'اعلان واریز به حساب',
                subtitle: 'هنگام دریافت وجه از دیگران یا اسکن کد QR',
                value: _depositAlerts,
                onChanged: (bool v) => setState(() => _depositAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'اعلان برداشت و پرداخت بل',
                subtitle: 'ارسال پول، خرید کریدت و پرداخت بل برق برشنا',
                value: _withdrawAlerts,
                onChanged: (bool v) => setState(() => _withdrawAlerts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'گزارش هفتگی پالس مالی',
                subtitle: 'خلاصه مجموع واریز و برداشت در پایان هر هفته',
                value: _weeklySummaryAlerts,
                onChanged: (bool v) => setState(() => _weeklySummaryAlerts = v),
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
                'حریم خصوصی صفحه قفل',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              _switchRow(
                p,
                title: 'نمایش مبلغ در صفحه قفل',
                subtitle: 'مخفی کردن رقم افغانی تا باز شدن قفل گوشی',
                value: _showAmountOnLockScreen,
                onChanged: (bool v) => setState(() => _showAmountOnLockScreen = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'نمایش نام فرستنده یا گیرنده',
                subtitle: 'نمایش نام طرف مقابل در اعلان بالای صفحه',
                value: _showSenderOnLockScreen,
                onChanged: (bool v) => setState(() => _showSenderOnLockScreen = v),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'فیلتر و جستجو',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  if (_unreadNotifCount > 0)
                    GestureDetector(
                      onTap: () => setState(() {
                        for (final n in _liveNotifications) {
                          _readNotifIds.add(n.id);
                        }
                      }),
                      child: Text(
                        'خواندن همه (${AfghanDariFormatters.toPersianDigits('$_unreadNotifCount')})',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.pistachioInk,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TextField(
                  controller: _notifSearchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'جستجو در عنوان یا شرح اعلان...',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: p.textSecondary,
                    ),
                  ),
                  style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13, color: p.textPrimary),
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
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.pistachioInk : p.subtle,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          tab.$2,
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
                                    child: Row(
                                      children: <Widget>[
                                        if (!item.isRead) ...<Widget>[
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: p.pistachioInk,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (item.amountFa != null)
                                    Text(
                                      item.amountFa!,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: item.isPositive ? p.pistachioInk : p.textPrimary,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.body,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12.5,
                                  height: 1.55,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.timeFa} · ${item.tagFa}',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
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
                    'نشست فعال',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  Text(
                    'آنلاین ✓',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.pistachioInk,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.smartphone_rounded,
                      size: 22,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF0B1F0E)
                          : Colors.white,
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
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          currentDevice?.platformDari ?? 'اپلیکیشن رسمی پی‌بانک · نشست امن فعلی',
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
                          Icon(Icons.pan_tool_outlined, size: 19, color: p.dangerRed),
                          const SizedBox(width: 8),
                          Text(
                            'خاتمه دادن به همه نشست‌های دیگر',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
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
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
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
                  'دستگاه‌های متصل',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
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
                            Text(
                              others[i].canTransferMoney
                                  ? 'مجاز به انتقال وجه'
                                  : 'فقط مشاهده موجودی',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => widget.onToggleDeviceTransfer?.call(others[i].id),
                        icon: Icon(
                          others[i].canTransferMoney
                              ? Icons.toggle_on_rounded
                              : Icons.toggle_off_outlined,
                          size: 30,
                          color: others[i].canTransferMoney ? p.pistachioInk : p.textSecondary,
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
                'خاتمه خودکار و امنیت نشست‌ها',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () {
                  setState(() {
                    _autoTerminateMonths = _autoTerminateMonths == '6'
                        ? '3'
                        : _autoTerminateMonths == '3'
                            ? '1'
                            : '6';
                  });
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'اگر غیرفعال باشد به مدت',
                      style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14.5, color: p.textPrimary),
                    ),
                    Text(
                      _autoTerminateMonths == '1'
                          ? '۱ ماه'
                          : _autoTerminateMonths == '3'
                              ? '۳ ماه'
                              : '۶ ماه',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.pistachioInk,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'محدودیت ۲۴ ساعته دستگاه جدید',
                subtitle: 'جلوگیری از انتقال مبالغ درشت در ۲۴ ساعت اول اتصال دستگاه جدید',
                value: _newDeviceTransferGuard,
                onChanged: (bool v) => setState(() => _newDeviceTransferGuard = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'تأیید بیومتریک برای نشست جدید',
                subtitle: 'الزام تأیید چهره یا اثر انگشت هنگام ورود روی گوشی دیگر',
                value: _newDeviceBiometricGuard,
                onChanged: (bool v) => setState(() => _newDeviceBiometricGuard = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageBody(PBankPalette p) {
    const langs = <(String, String, String, String)>[
      ('fa', 'دری', 'فارسی دری (افغانستان)', 'فارسی دری · زبان رسمی و پیش‌فرض پی‌بانک'),
      ('ps', 'پښتو', 'پشتو (افغانستان)', 'پښتو · د پی‌بانک رسمي ژبه'),
      ('en', 'EN', 'انگلیسی (بین‌المللی)', 'English · International Banking'),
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
                'زبان نمایش پی‌بانک',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < langs.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 18, color: p.border),
                InkWell(
                  onTap: () => setState(() {
                    _selectedLang = langs[i].$1;
                    _langNotice = 'زبان برنامه روی «${langs[i].$3}» تنظیم شد.';
                  }),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _selectedLang == langs[i].$1 ? p.pistachioSoft : p.subtle,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Text(
                          langs[i].$2,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _selectedLang == langs[i].$1
                                ? p.pistachioInk
                                : p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              langs[i].$3,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              langs[i].$4,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _radioCircle(p, _selectedLang == langs[i].$1),
                    ],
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
                'نمایش ارقام و تقویم',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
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
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _choiceBox(
                      p,
                      title: 'هجری شمسی افغانی',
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
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: Column(
            children: <Widget>[
              _switchRow(
                p,
                title: 'نمایش معادل حروفی مبالغ',
                subtitle: 'نوشتن مبلغ به حروف دری هنگام انتقال وجه برای جلوگیری از اشتباه',
                value: _spellOutAmounts,
                onChanged: (bool v) => setState(() => _spellOutAmounts = v),
              ),
              Divider(height: 18, color: p.border),
              _switchRow(
                p,
                title: 'بومی‌سازی نام فروشگاه‌ها در صورت‌حساب',
                subtitle: 'نمایش نام درگاه‌ها و پذیرندگان به خط فارسی دری',
                value: _autoTranslateMerchants,
                onChanged: (bool v) => setState(() => _autoTranslateMerchants = v),
              ),
              Divider(height: 18, color: p.border),
              InkWell(
                onTap: () => setState(
                  () => _weekStartDay = _weekStartDay == 'saturday' ? 'monday' : 'saturday',
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'روز اول هفته در گزارش‌های مالی',
                      style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: p.textPrimary),
                    ),
                    Text(
                      _weekStartDay == 'saturday' ? 'شنبه (رسمی افغانستان)' : 'دوشنبه',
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
                      fontWeight: FontWeight.w800,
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'مرکز پشتیبانی ۲۴ ساعته پی‌بانک',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                  Text(
                    'پاسخگویی زیر ۱ دقیقه',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: p.pistachioInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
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
                          child: SupportHeadsetIconSvg(size: 22, color: p.pistachioInk),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Text(
                                    'پشتیبانی تخصصی حساب‌های پی‌بانک',
                                    style: TextStyle(
                                      fontFamily: 'Vazirmatn',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const TelegramVerifiedBadgeSvg(size: 15),
                                ],
                              ),
                              Text(
                                'پاسخگویی مستقیم ۲۴ ساعته به زبان‌های فارسی دری و پشتو',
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
                    const SizedBox(height: 12),
                    PBankPrimaryPillButton(
                      height: 44,
                      usePistachio: true,
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'شروع گفتگوی آنلاین با کارشناس',
                      onPressed: () => _setSubView('support_chat'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: '1524'));
                  setState(
                    () => _copiedSupportInfo = 'شماره مرکز تماس ۲۴ ساعته کابل (۱۵۲۴) کپی شد.',
                  );
                },
                child: _secTapRow(
                  p,
                  Icons.phone_outlined,
                  'تماس مستقیم با مرکز کابل',
                  '1524',
                  ltrVal: true,
                  onTap: () {
                    Clipboard.setData(const ClipboardData(text: '1524'));
                    setState(
                      () => _copiedSupportInfo = 'شماره مرکز تماس ۲۴ ساعته کابل (۱۵۲۴) کپی شد.',
                    );
                  },
                ),
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.mail_outline_rounded,
                'ایمیل رسمی پشتیبانی',
                'support@pbank.af',
                ltrVal: true,
                onTap: () {
                  Clipboard.setData(const ClipboardData(text: 'support@pbank.af'));
                  setState(
                    () => _copiedSupportInfo = 'آدرس ایمیل رسمی support@pbank.af کپی شد.',
                  );
                },
              ),
              Divider(height: 18, color: p.border),
              _secTapRow(
                p,
                Icons.account_balance_outlined,
                'شعبه مرکزی پیشگام بانک (کابل، شهرنو)',
                '۸ صبح تا ۴ عصر',
                onTap: () {},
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
                'درخواست‌ها و پیگیری‌های شما',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              if (_tickets.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'هنوز درخواست یا تیکتی ثبت نشده است. در صورت شروع گفتگو با پشتیبانی، سوابق شما در این بخش ذخیره می‌شوند.',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      height: 1.55,
                      color: p.textSecondary,
                    ),
                  ),
                )
              else
                for (var i = 0; i < _tickets.length; i++) ...<Widget>[
                  if (i > 0) Divider(height: 20, color: p.border),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              _tickets[i].title,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            'ثبت شد ✓',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: p.pistachioInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _tickets[i].bankReply,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          height: 1.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 22,
          child: InkWell(
            onTap: () => setState(() {
              _emergencyCardFrozen = true;
              _copiedSupportInfo = 'کارت دیجیتال شما به صورت اضطراری قفل و مسدود موقت شد.';
            }),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.lock_outline_rounded, size: 20, color: p.dangerRed),
                    const SizedBox(width: 10),
                    Text(
                      'قفل اضطراری کارت و تراکنش‌ها',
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
                  _emergencyCardFrozen ? 'قفل شد ✓' : 'قفل فوری',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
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
        _tickets.insert(
          0,
          _TicketItem(
            id: code,
            code: code,
            title: t.length > 36 ? '${t.substring(0, 36)}…' : t,
            categoryFa: 'گفتگوی پشتیبانی',
            dateFa: 'امروز',
            userText: t,
            bankReply: 'ثبت‌شده با کد پیگیری $code · در دست بررسی کارشناس پشتیبانی پی‌بانک.',
          ),
        );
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
                    fontWeight: FontWeight.w800,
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
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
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
                    border: InputBorder.none,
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
                width: 46,
                height: 46,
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
        'خیر، تمامی انتقال‌های پول داخلی بین حساب‌های پی‌بانک در سراسر افغانستان کاملاً رایگان، فوری و ۲۴ ساعته انجام می‌شود.',
      ),
      (
        'f2',
        'kyc',
        'چرا نام، نام خانوادگی و تاریخ تولد قابل ویرایش نیست؟',
        'برای حفظ امنیت بانکی و جلوگیری از جعل هویت، مشخصات فردی مستقیماً از سامانه تذکره الکترونیکی (e-Tazkira) استخراج و در حساب شما ثبت می‌شود.',
      ),
      (
        'f3',
        'kyc',
        'چگونه سقف انتقال روزانه خود را به ۲ میلیون افغانی برسانم؟',
        'از صفحه «حساب من» وارد بخش «احراز هویت حساب» شوید و مرحله سطح ۳ را تکمیل نمایید تا سقف روزانه شما بلافاصله به ۲,۰۰۰,۰۰۰ افغانی ارتقا یابد.',
      ),
      (
        'f4',
        'transfer',
        'چطور بدون شماره حساب، برای دیگران پول بفرستم؟',
        'در پی‌بانک نیازی به حفظ کردن شماره حساب طولانی نیست؛ می‌توانید تنها با وارد کردن نام کاربری (@username)، شماره موبایل یا اسکن کد QR طرف مقابل، مبلغ را فوری منتقل کنید.',
      ),
      (
        'f5',
        'transfer',
        'پرداخت بل برق برشنا و خرید کریدت موبایل چقدر زمان می‌برد؟',
        'پرداخت بل برق شرکت برشنا (DABS) و ارسال مستقیم کریدت به سیم‌کارت‌های روشن، اتصالات، افغان‌بیسیم، اتوما و سلام در همان لحظه انجام شده و رسید رسمی صادر می‌گردد.',
      ),
      (
        'f6',
        'security',
        'اگر گوشی من مفقود شود، چطور حسابم را ایمن کنم؟',
        'می‌توانید با تماس با خط ویژه ۱۵۲۴ یا ورود از دستگاه دیگر به بخش «دستگاه‌ها»، دسترسی گوشی قبلی را در یک لحظه قطع کرده و کارت دیجیتال خود را مسدود موقت کنید.',
      ),
    ];

    const cats = <(String, String)>[
      ('all', 'همه'),
      ('transfer', 'انتقال پول'),
      ('kyc', 'تذکره و سطح'),
      ('security', 'کارت و امنیت'),
    ];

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
            children: <Widget>[
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TextField(
                  controller: _faqSearchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'جستجو در پرسش‌های متداول پی‌بانک...',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: p.textSecondary,
                    ),
                  ),
                  style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13, color: p.textPrimary),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: cats.map(((String, String) c) {
                  final active = _faqCategory == c.$1;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _faqCategory = c.$1),
                      child: Container(
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? p.pistachioInk : p.subtle,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          c.$2,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 11.5,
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
                'پرسش‌ها و پاسخ‌های رسمی',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.pistachioInk,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < filtered.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 20, color: p.border),
                Builder(
                  builder: (_) {
                    final item = filtered[i];
                    final isOpen = _expandedFaqId == item.$1;
                    final vote = _faqHelpful[item.$1];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        InkWell(
                          onTap: () => setState(() => _expandedFaqId = isOpen ? null : item.$1),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  item.$3,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                isOpen
                                    ? Icons.keyboard_arrow_down_rounded
                                    : Icons.chevron_right_rounded,
                                size: 20,
                                color: p.pistachioInk,
                              ),
                            ],
                          ),
                        ),
                        if (isOpen) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            item.$4,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12.5,
                              height: 1.6,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'آیا این پاسخ برایتان مفید بود؟',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                              Row(
                                children: <Widget>[
                                  GestureDetector(
                                    onTap: () => setState(() => _faqHelpful[item.$1] = 'yes'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: vote == 'yes' ? p.pistachioSoft : p.subtle,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'بلی ✓',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: vote == 'yes' ? p.pistachioInk : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setState(() => _faqHelpful[item.$1] = 'no'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: vote == 'no'
                                            ? p.dangerRed.withValues(alpha: 0.14)
                                            : p.subtle,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'نیاز به راهنمایی',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: vote == 'no' ? p.dangerRed : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        PBankSurfaceCard(
          padding: const EdgeInsets.all(16),
          borderRadius: 22,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'پاسخ سؤال خود را پیدا نکردید؟',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'کارشناسان ما به صورت ۲۴ ساعته آماده گفتگو با شما هستند',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _setSubView('support_chat'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3E063),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'گفتگوی آنلاین',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0E2412),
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
    return Row(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: p.pistachioSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 19, color: p.pistachioInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ltr ? Directionality(textDirection: TextDirection.ltr, child: valText) : valText,
              Text(
                label,
                style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
        ),
        trailing,
      ],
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
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: p.pistachioInk,
      ),
    );
    return InkWell(
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: p.textPrimary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ltrVal ? Directionality(textDirection: TextDirection.ltr, child: v) : v,
        ],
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
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: Colors.white,
          activeTrackColor: p.pistachioInk,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _radioCircle(PBankPalette p, bool selected) {
    return Container(
      width: 21,
      height: 21,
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
