import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/utilities_usecase.dart';

enum _ToolCategory { all, finance, scale, lifestyle }

class _AfghanToolMeta {
  const _AfghanToolMeta({
    required this.id,
    required this.titleDari,
    required this.subtitleDari,
    required this.badgeDari,
    required this.category,
    required this.icon,
    required this.quickFactDari,
    required this.guideStepsDari,
  });

  final String id;
  final String titleDari;
  final String subtitleDari;
  final String badgeDari;
  final _ToolCategory category;
  final IconData icon;
  final String quickFactDari;
  final List<String> guideStepsDari;
}

const List<_AfghanToolMeta> _kAllAfghanTools = <_AfghanToolMeta>[
  _AfghanToolMeta(
    id: 'fx_exchange',
    titleDari: 'نرخ اسعار سرای شهزاده',
    subtitleDari: 'دالر، یورو، کلدار و ریال به افغانی',
    badgeDari: 'نرخ زنده بازار',
    category: _ToolCategory.finance,
    icon: Icons.currency_exchange_rounded,
    quickFactDari: 'نرخ مرجع: سرای شهزاده کابل، خراسان هرات و کفایت مزار شریف',
    guideStepsDari: <String>[
      'ارز مورد نظر (دالر امریکا، یورو، کلدار پاکستان یا ریال سعودی) و بازار مرجع را انتخاب کنید.',
      'مبلغ را وارد کنید یا از دکمه‌های سریع استفاده نمایید تا معادل خرید و فروش به افغانی محاسبه شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'gold_tola',
    titleDari: 'محاسبه‌گر طلا و توله',
    subtitleDari: 'توله افغانی (۱۱.۶۶ گرم) و عیارهای ۲۴، ۲۱ و ۱۸',
    badgeDari: '۱ توله = ۱۱.۶۶ گرم',
    category: _ToolCategory.finance,
    icon: Icons.diamond_outlined,
    quickFactDari: 'در بازار طلای کابل و هرات هر ۱ توله معادل ۱۱.۶۶۳۸ گرم و ۱۲ ماشه است',
    guideStepsDari: <String>[
      'مقدار طلا را به «توله» یا «گرم» همراه با عیار (۲۴، ۲۱ یا ۱۸ عیار) مشخص کنید.',
      'ارزش خالص طلا بر اساس نرخ روز هر گرم طلای ۲۴ عیار در بازار کابل محاسبه می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'zakat_ushr',
    titleDari: 'محاسبه‌گر زکات و عشر',
    subtitleDari: 'نصاب شرعی فقه حنفی (۸۵ گرم طلا) و ۲.۵٪ زکات',
    badgeDari: 'فقه حنفی',
    category: _ToolCategory.finance,
    icon: Icons.volunteer_activism_outlined,
    quickFactDari: 'نصاب زکات معادل ارزش ۸۵ گرم طلای ۲۱ عیار (~۴۳۵٬۲۰۰ افغانی) است',
    guideStepsDari: <String>[
      'مجموع دارایی نقدی، پس‌انداز و ارزش طلای سالانه خود را به افغانی وارد کنید.',
      'سیستم وضعیت رسیدن به حد نصاب شرعی، زکات واجب (۲.۵٪) و عشر زراعتی را محاسبه می‌کند.',
    ],
  ),
  _AfghanToolMeta(
    id: 'customs_calc',
    titleDari: 'محاسبه‌گر محصول گمرکی',
    subtitleDari: 'تعرفه گمرکی، مالیات بر ارزش افزوده و خدمات گمرک',
    badgeDari: 'گمرکات افغانستان',
    category: _ToolCategory.finance,
    icon: Icons.local_shipping_outlined,
    quickFactDari: 'شامل تعرفه گمرکی بر اساس نوع کالا + ۲٪ مالیات + ۱٪ خدمات بندری',
    guideStepsDari: <String>[
      'ارزش محموله را به دالر امریکا وارد کرده و طبقه تعرفه گمرکی کالا را انتخاب کنید.',
      'مجموع محصول گمرکی، مالیات و هزینه نهایی ترخیص به افغانی نمایش داده می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'hawala_fee',
    titleDari: 'کارمزد حواله ولایتی',
    subtitleDari: 'مقایسه انتقال رایگان PBank با کارمزد صرافی سنتی',
    badgeDari: 'PBank: رایگان',
    category: _ToolCategory.finance,
    icon: Icons.send_to_mobile_rounded,
    quickFactDari: 'انتقال PBank بین تمام ۳۴ ولایت کشور ۰ افغانی کارمزد دارد',
    guideStepsDari: <String>[
      'مبلغ حواله به ولایات را وارد نمایید.',
      'صرفه‌جویی دقیق شما در PBank نسبت به کارمزد صرافی‌های سنتی محاسبه می‌گردد.',
    ],
  ),
  _AfghanToolMeta(
    id: 'land_jerib',
    titleDari: 'تبدیل مساحت و زمین',
    subtitleDari: 'جریب، بسوه، بسواسه و متر مربع رسمی افغانستان',
    badgeDari: '۱ جریب = ۲۰۰۰ m²',
    category: _ToolCategory.scale,
    icon: Icons.landscape_outlined,
    quickFactDari: 'مقیاس رسمی املاک افغانستان: ۱ جریب = ۲۰ بسوه = ۴۰۰ بسواسه = ۲٬۰۰۰ متر مربع',
    guideStepsDari: <String>[
      'واحد ورودی (جریب، بسوه یا متر مربع) را انتخاب کرده و مقدار زمین را وارد کنید.',
      'معادل دقیق در تمام واحدهای رسمی قباله شرعی و عرفی افغانستان نمایش داده می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'afghan_weight',
    titleDari: 'مبدل وزن (سیر و چارک)',
    subtitleDari: 'سیر کابلی (۷ کیلو)، خروار، چارک، پاو و من هرات',
    badgeDari: '۱ سیر = ۷ کیلو',
    category: _ToolCategory.scale,
    icon: Icons.scale_outlined,
    quickFactDari: '۱ خروار = ۸۰ سیر کابلی (۵۶۰ کیلو) | ۱ سیر = ۴ چارک = ۱۶ پاو = ۷ کیلوگرام',
    guideStepsDari: <String>[
      'واحد ورودی (سیر کابلی، کیلوگرام یا خروار) را انتخاب کنید.',
      'معادل دقیق به کیلوگرام، سیر کابلی، چارک، پاو و من هرات محاسبه می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'breshna_tariff',
    titleDari: 'تخمین بل برق برشنا',
    subtitleDari: 'محاسبه پلکانی مصرف برق رهایشی و تجارتی برشنا',
    badgeDari: 'تعرفه پلکانی',
    category: _ToolCategory.scale,
    icon: Icons.bolt_rounded,
    quickFactDari: 'پله ۱ (۰ تا ۲۰۰ kWh): ۲.۵ AFN | پله ۲ (۲۰۱ تا ۴۰۰ kWh): ۳.۷۵ AFN | پله ۳: ۶.۵ AFN',
    guideStepsDari: <String>[
      'مقدار مصرف دوماهه میتر را به کیلووات ساعت (kWh) وارد نمایید.',
      'بل تخمینی بر اساس پلکان رسمی شرکت برشنا به تفکیک هر پله محاسبه می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'solar_system',
    titleDari: 'محاسبه‌گر سیستم سولر خانگی',
    subtitleDari: 'تعداد پنل سولر، ظرفیت بطری و اینورتر مورد نیاز',
    badgeDari: 'پنل ۵۵۰ وات',
    category: _ToolCategory.scale,
    icon: Icons.wb_sunny_outlined,
    quickFactDari: 'بر اساس میانگین ۵.۵ ساعت تابش آفتاب مفید در ولایات افغانستان',
    guideStepsDari: <String>[
      'مصرف روزانه منزل یا دفتر خود را به کیلووات ساعت (kWh) وارد کنید.',
      'تعداد پنل ۵۵۰ وات، ظرفیت بطری لیتیوم/اسیدی و قدرت اینورتر پیشنهاد می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'afghan_calendar',
    titleDari: 'مبدل تقویم افغانستان',
    subtitleDari: 'هجری شمسی (حمل تا حوت) به میلادی و قمری',
    badgeDari: 'حمل تا حوت',
    category: _ToolCategory.lifestyle,
    icon: Icons.calendar_month_outlined,
    quickFactDari: 'ماه‌های رسمی افغانستان: حمل، ثور، جوزا، سرطان، اسد، سنبله، میزان، عقرب، قوس، جدی، دلو، حوت',
    guideStepsDari: <String>[
      'سال، ماه هجری شمسی (حمل تا حوت) و روز را انتخاب کنید.',
      'تاریخ معادل میلادی و هجری قمری بلافاصله نمایش داده می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'prayer_qibla',
    titleDari: 'اوقات شرعی و قبله‌نما',
    subtitleDari: 'اذان ۵ گانه به افق ولایات (فقه حنفی) و زاویه قبله',
    badgeDari: '۳۴ ولایت',
    category: _ToolCategory.lifestyle,
    icon: Icons.explore_outlined,
    quickFactDari: 'محاسبه وقت عصر بر اساس مذهب حنفی (مثلین) تنظیم شده است',
    guideStepsDari: <String>[
      'ولایت خود را از فهرست انتخاب نمایید.',
      'اوقات دقیق نمازهای پنج‌گانه و زاویه قبله نسبت به شمال حقیقی نمایش داده می‌شود.',
    ],
  ),
  _AfghanToolMeta(
    id: 'telecom_tax',
    titleDari: 'محاسبه مالیات ۱۰٪ کریدیت',
    subtitleDari: 'خالص کریدیت دریافتی پس از کسر ۱۰٪ مالیات مخابراتی اترا',
    badgeDari: '۱۰٪ مالیات اترا',
    category: _ToolCategory.lifestyle,
    icon: Icons.sim_card_outlined,
    quickFactDari: 'طبق مقررات اترا، از هر کریدیت موبایل ۱۰٪ مالیات مخابراتی وضع می‌گردد',
    guideStepsDari: <String>[
      'مبلغ کارت کریدیت یا شارژ مستقیم را وارد نمایید.',
      'مبلغ خالص دریافتی در سیم‌کارت و مبلغ دقیق مالیات اترا نمایش داده می‌شود.',
    ],
  ),
];

/// Ultra-minimal 2026 Quiet-Luxury Afghan Daily Tools hub & calculators.
/// Cohesive Pistachio + Porcelain/Obsidian design with zero rainbow clutter.
class AfghanDailyToolsScreen extends StatefulWidget {
  const AfghanDailyToolsScreen({
    super.key,
    required this.onBackToServices,
    this.initialToolId,
  });

  final VoidCallback onBackToServices;
  final String? initialToolId;

  @override
  State<AfghanDailyToolsScreen> createState() => _AfghanDailyToolsScreenState();
}

class _AfghanDailyToolsScreenState extends State<AfghanDailyToolsScreen> {
  static const CalculateAfghanUtilitiesUseCase _calc = CalculateAfghanUtilitiesUseCase();

  _ToolCategory _selectedCategory = _ToolCategory.all;
  String? _activeToolId;
  bool _guideOpen = false;
  final TextEditingController _searchCtrl = TextEditingController();

  // Interactive Calculator Inputs
  final TextEditingController _primaryInputCtrl = TextEditingController(text: '100');
  String _fxCurrency = 'USD'; // USD, EUR, PKR, SAR
  String _fxMarket = 'سرای شهزاده کابل';
  String _goldUnit = 'tola'; // tola | gram
  int _goldKarat = 24; // 24 | 21 | 18
  double _customsRatePct = 10.0; // 5% | 10% | 16%
  String _landUnit = 'jerib'; // jerib | beswa | sqm
  String _weightUnit = 'seer'; // seer | kg | kharwar
  int _calendarMonth = 9; // 1..12 (حمل..حوت)
  int _calendarDay = 15; // 1..31
  String _selectedCity = 'کابل';

  @override
  void initState() {
    super.initState();
    if (widget.initialToolId != null &&
        _kAllAfghanTools.any((_AfghanToolMeta t) => t.id == widget.initialToolId)) {
      _activeToolId = widget.initialToolId;
      _setDefaultForTool(widget.initialToolId!);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _primaryInputCtrl.dispose();
    super.dispose();
  }

  void _setDefaultForTool(String id) {
    _guideOpen = false;
    switch (id) {
      case 'fx_exchange':
        _primaryInputCtrl.text = '100';
      case 'gold_tola':
        _primaryInputCtrl.text = '2';
      case 'zakat_ushr':
        _primaryInputCtrl.text = '650000';
      case 'customs_calc':
        _primaryInputCtrl.text = '2500';
      case 'hawala_fee':
        _primaryInputCtrl.text = '50000';
      case 'land_jerib':
        _primaryInputCtrl.text = '2.5';
      case 'afghan_weight':
        _primaryInputCtrl.text = '10';
      case 'breshna_tariff':
        _primaryInputCtrl.text = '350';
      case 'solar_system':
        _primaryInputCtrl.text = '6';
      case 'afghan_calendar':
        _primaryInputCtrl.text = '1405';
      case 'telecom_tax':
        _primaryInputCtrl.text = '250';
      default:
        _primaryInputCtrl.text = '100';
    }
  }

  void _openTool(_AfghanToolMeta tool) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeToolId = tool.id;
      _setDefaultForTool(tool.id);
    });
  }

  List<_AfghanToolMeta> get _filteredTools {
    final String query = AfghanDariFormatters.toEnglishDigits(_searchCtrl.text.trim());
    return _kAllAfghanTools.where((_AfghanToolMeta tool) {
      final bool matchesCategory =
          _selectedCategory == _ToolCategory.all || tool.category == _selectedCategory;
      final bool matchesQuery = query.isEmpty ||
          tool.titleDari.contains(query) ||
          tool.subtitleDari.contains(query) ||
          tool.badgeDari.contains(query);
      return matchesCategory && matchesQuery;
    }).toList(growable: false);
  }

  double get _parsedPrimaryValue {
    final String normalized = AfghanDariFormatters.toEnglishDigits(_primaryInputCtrl.text.trim())
        .replaceAll(',', '')
        .replaceAll('٬', '');
    return double.tryParse(normalized) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final PBankPalette p = PBankPalette.of(context);

    if (_activeToolId != null) {
      final _AfghanToolMeta tool = _kAllAfghanTools.firstWhere(
        (_AfghanToolMeta t) => t.id == _activeToolId,
        orElse: () => _kAllAfghanTools.first,
      );
      return _buildToolDetailScreen(context, p, tool);
    }

    final List<_AfghanToolMeta> visibleTools = _filteredTools;

    return SingleChildScrollView(
      key: const Key('afghan-daily-tools-screen'),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 132),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Minimal Top Bar
          Row(
            children: <Widget>[
              InkWell(
                key: const Key('daily-tools-back-btn'),
                onTap: widget.onBackToServices,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.arrow_back_ios_new_rounded, size: 13, color: p.textPrimary),
                      const SizedBox(width: 6),
                      Text(
                        'خدمات',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ابزارهای روزمره افغانستان',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      '۱۲ محاسبه‌گر رسمی بازار، املاک و زندگی روزمره',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Minimal Search Input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: TextField(
              key: const Key('daily-tools-search-input'),
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                icon: Icon(Icons.search_rounded, color: p.textTertiary, size: 19),
                hintText: 'جستجوی ابزار (سرای شهزاده، طلا، جریب، سیر، زکات...)',
                hintStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: p.textTertiary,
                ),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.close_rounded, size: 17, color: p.textTertiary),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Category Filter Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: <Widget>[
                _buildCategoryChip(p, _ToolCategory.all, 'همه (۱۲)'),
                const SizedBox(width: 8),
                _buildCategoryChip(p, _ToolCategory.finance, 'مالی و بازار (۵)'),
                const SizedBox(width: 8),
                _buildCategoryChip(p, _ToolCategory.scale, 'زمین و مقیاس (۴)'),
                const SizedBox(width: 8),
                _buildCategoryChip(p, _ToolCategory.lifestyle, 'زندگی و تقویم (۳)'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Clean 2-Column Minimal Bento Grid
          if (visibleTools.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: <Widget>[
                  Icon(Icons.search_off_rounded, size: 32, color: p.textTertiary),
                  const SizedBox(height: 8),
                  Text(
                    'ابزاری با این عنوان یافت نشد',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleTools.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 124,
              ),
              itemBuilder: (BuildContext context, int index) {
                final _AfghanToolMeta tool = visibleTools[index];
                return _buildMinimalToolTile(p, tool);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(PBankPalette p, _ToolCategory cat, String label) {
    final bool active = _selectedCategory == cat;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedCategory = cat);
      },
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? p.textPrimary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? p.textPrimary : p.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: active ? p.canvas : p.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalToolTile(PBankPalette p, _AfghanToolMeta tool) {
    return PBankSurfaceCard(
      key: Key('afghan-tool-card-${tool.id}'),
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      onTap: () => _openTool(tool),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.pistachioSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(tool.icon, color: p.pistachioInk, size: 19),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    tool.badgeDari,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                tool.titleDari,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tool.subtitleDari,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: p.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Active Calculator Screen
  // ===========================================================================
  Widget _buildToolDetailScreen(BuildContext context, PBankPalette p, _AfghanToolMeta tool) {
    final String summaryResult = _computePrimaryResultSummary(tool.id);

    return SingleChildScrollView(
      key: Key('afghan-tool-detail-${tool.id}'),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 132),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Top Back Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              InkWell(
                key: const Key('tool-detail-back-btn'),
                onTap: () {
                  if (widget.initialToolId != null) {
                    widget.onBackToServices();
                  } else {
                    setState(() => _activeToolId = null);
                  }
                },
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.arrow_back_ios_new_rounded, size: 13, color: p.textPrimary),
                      const SizedBox(width: 6),
                      Text(
                        widget.initialToolId != null ? 'بازگشت به خدمات' : 'همه ابزارها',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                key: const Key('tool-detail-toggle-guide-btn'),
                onTap: () => setState(() => _guideOpen = !_guideOpen),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: _guideOpen ? p.pistachioSoft : p.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _guideOpen ? p.pistachioFill : p.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.help_outline_rounded,
                        size: 14,
                        color: _guideOpen ? p.pistachioInk : p.textTertiary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'راهنما',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _guideOpen ? p.pistachioInk : p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Compact Tool Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: p.pistachioSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(tool.icon, color: p.pistachioInk, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            tool.titleDari,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tool.subtitleDari,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.verified_outlined, size: 15, color: p.pistachioInk),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tool.quickFactDari,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_guideOpen) ...<Widget>[
                  const SizedBox(height: 12),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: 10),
                  ...tool.guideStepsDari.asMap().entries.map((MapEntry<int, String> entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${AfghanDariFormatters.toPersianDigits((entry.key + 1).toString())}. ',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: p.pistachioInk,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Calculator Body + Live Output
          PBankSurfaceCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildInteractiveBody(p, tool.id),
                const SizedBox(height: 14),
                // Copy Result Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'محاسبه آنی بر اساس معیارهای رسمی افغانستان',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: p.textTertiary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      key: const Key('tool-copy-result-btn'),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: summaryResult));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('نتیجه کپی شد: $summaryResult'),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.copy_rounded, size: 13, color: p.textPrimary),
                            const SizedBox(width: 5),
                            Text(
                              'کپی نتیجه',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Quick Switch to Other Tools
          Text(
            'سایر ابزارهای پرکاربرد',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: _kAllAfghanTools
                  .where((_AfghanToolMeta t) => t.id != tool.id)
                  .take(6)
                  .map((_AfghanToolMeta other) {
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: InkWell(
                    onTap: () => _openTool(other),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(other.icon, size: 15, color: p.pistachioInk),
                          const SizedBox(width: 6),
                          Text(
                            other.titleDari,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  String _computePrimaryResultSummary(String id) {
    final double val = _parsedPrimaryValue;
    switch (id) {
      case 'fx_exchange':
        final Map<String, double> rates = <String, double>{
          'USD': 68.50,
          'EUR': 74.20,
          'PKR': 0.246,
          'SAR': 18.25,
        };
        final double buyAfn = val * (rates[_fxCurrency] ?? 68.50);
        return '${AfghanDariFormatters.formatAfn(buyAfn.round())} ($_fxMarket)';
      case 'gold_tola':
        final double tolaCount = _goldUnit == 'tola' ? val : (val / 11.6638);
        final double grams = tolaCount * 11.6638;
        final int ratePerGram24 = 5850;
        final int estimatedAfn = (grams * ratePerGram24 * (_goldKarat / 24.0)).round();
        return AfghanDariFormatters.formatAfn(estimatedAfn);
      case 'zakat_ushr':
        final int zakatAfn = _calc.calculateShariaZakatAfn(
          cashAfn: val.round(),
          goldGrams: 0,
        );
        return 'زکات: ${AfghanDariFormatters.formatAfn(zakatAfn)}';
      case 'customs_calc':
        final int goodsValueAfn = (val * 68.50).round();
        final int tariffAfn = (goodsValueAfn * (_customsRatePct / 100.0)).round();
        final int serviceAndVatAfn = (goodsValueAfn * 0.03).round();
        return 'محصول گمرکی: ${AfghanDariFormatters.formatAfn(tariffAfn + serviceAndVatAfn)}';
      case 'hawala_fee':
        final int traditionalFee = math.max(50, (val * 0.008).round());
        return 'صرفه‌جویی PBank: ${AfghanDariFormatters.formatAfn(traditionalFee)}';
      case 'land_jerib':
        final double jeribs = _landUnit == 'jerib'
            ? val
            : (_landUnit == 'beswa' ? val / 20.0 : val / 2000.0);
        final int sqm = (jeribs * 2000.0).round();
        return '${AfghanDariFormatters.formatAfn(sqm, includeUnit: false)} متر مربع';
      case 'afghan_weight':
        final double seers = _weightUnit == 'seer'
            ? val
            : (_weightUnit == 'kg' ? val / 7.0 : val * 80.0);
        final double kg = seers * 7.0;
        return '${AfghanDariFormatters.toPersianDigits(kg.toStringAsFixed(1))} کیلوگرام';
      case 'breshna_tariff':
        final int totalAfn = _calc.estimateBreshnaCycleBillAfn(
          kwh: val.round(),
          isCommercial: false,
        );
        return AfghanDariFormatters.formatAfn(totalAfn);
      case 'solar_system':
        final int panels = math.max(1, ((val * 1000 * 1.25) / (550 * 5.5)).ceil());
        return '${AfghanDariFormatters.toPersianDigits(panels.toString())} پنل ۵۵۰ وات';
      case 'afghan_calendar':
        final int year = val.round().clamp(1300, 1500);
        final String shamsi = AfghanDariFormatters.formatAfghanSolarDate(
          day: _calendarDay,
          monthIndex1Based: _calendarMonth,
          year: year,
        );
        return shamsi;
      case 'prayer_qibla':
        return 'اوقات شرعی $_selectedCity';
      case 'telecom_tax':
        final int topUp = val.round();
        final int netAfn = topUp - (topUp ~/ 10);
        return 'خالص دریافتی: ${AfghanDariFormatters.formatAfn(netAfn)}';
      default:
        return '';
    }
  }

  Widget _buildInteractiveBody(PBankPalette p, String id) {
    final double val = _parsedPrimaryValue;

    switch (id) {
      case 'fx_exchange':
        final Map<String, ({String name, double buy, double sell})> fxMap =
            <String, ({String name, double buy, double sell})>{
          'USD': (name: 'دالر امریکا (USD)', buy: 68.50, sell: 68.70),
          'EUR': (name: 'یورو اروپا (EUR)', buy: 74.20, sell: 74.55),
          'PKR': (name: 'کلدار پاکستان (PKR)', buy: 0.246, sell: 0.250),
          'SAR': (name: 'ریال سعودی (SAR)', buy: 18.25, sell: 18.35),
        };
        final ({String name, double buy, double sell}) rate = fxMap[_fxCurrency]!;
        final int buyTotal = (val * rate.buy).round();
        final int sellTotal = (val * rate.sell).round();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: 'USD', label: 'دالر USD'),
                (id: 'EUR', label: 'یورو EUR'),
                (id: 'PKR', label: 'کلدار PKR'),
                (id: 'SAR', label: 'ریال SAR'),
              ],
              selectedId: _fxCurrency,
              onSelect: (String v) => setState(() => _fxCurrency = v),
            ),
            const SizedBox(height: 10),
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: 'سرای شهزاده کابل', label: 'سرای شهزاده کابل'),
                (id: 'خراسان هرات', label: 'خراسان هرات'),
                (id: 'کفایت مزار', label: 'کفایت مزار'),
              ],
              selectedId: _fxMarket,
              onSelect: (String v) => setState(() => _fxMarket = v),
            ),
            const SizedBox(height: 12),
            _buildNumberInputField(
              p,
              label: 'مبلغ (${rate.name})',
              presets: const <String>['100', '500', '1000', '5000'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'معادل خرید نقدی در $_fxMarket',
              value: AfghanDariFormatters.formatAfn(buyTotal),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'معادل فروش (${AfghanDariFormatters.toPersianDigits(rate.sell.toString())})',
              AfghanDariFormatters.formatAfn(sellTotal),
            ),
            _buildResultLine(
              p,
              'نرخ ۱ واحد ${rate.name}',
              'خرید ${AfghanDariFormatters.toPersianDigits(rate.buy.toString())} | فروش ${AfghanDariFormatters.toPersianDigits(rate.sell.toString())} AFN',
            ),
          ],
        );

      case 'gold_tola':
        final double tolaCount = _goldUnit == 'tola' ? val : (val / 11.6638);
        final double grams = tolaCount * 11.6638;
        final double mashaCount = tolaCount * 12.0;
        const int ratePerGram24 = 5850;
        final int estimatedValueAfn = (grams * ratePerGram24 * (_goldKarat / 24.0)).round();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _buildSegmentedRow(
                    p,
                    options: const <({String id, String label})>[
                      (id: 'tola', label: 'بر اساس توله'),
                      (id: 'gram', label: 'بر اساس گرم'),
                    ],
                    selectedId: _goldUnit,
                    onSelect: (String v) => setState(() => _goldUnit = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSegmentedRow(
                    p,
                    options: const <({String id, String label})>[
                      (id: '24', label: '۲۴ عیار'),
                      (id: '21', label: '۲۱ عیار'),
                      (id: '18', label: '۱۸ عیار'),
                    ],
                    selectedId: _goldKarat.toString(),
                    onSelect: (String v) => setState(() => _goldKarat = int.parse(v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildNumberInputField(
              p,
              label: _goldUnit == 'tola' ? 'مقدار طلا (توله افغانی)' : 'وزن طلا (گرم)',
              presets: _goldUnit == 'tola'
                  ? const <String>['1', '2', '5', '10']
                  : const <String>['5', '11.66', '25', '50'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'ارزش تخمینی طلا (${AfghanDariFormatters.toPersianDigits(_goldKarat.toString())} عیار)',
              value: AfghanDariFormatters.formatAfn(estimatedValueAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'معادل به گرم و توله',
              '${AfghanDariFormatters.toPersianDigits(grams.toStringAsFixed(2))} گرم (${AfghanDariFormatters.toPersianDigits(tolaCount.toStringAsFixed(2))} توله)',
            ),
            _buildResultLine(
              p,
              'معادل به ماشه',
              '${AfghanDariFormatters.toPersianDigits(mashaCount.toStringAsFixed(1))} ماشه',
            ),
          ],
        );

      case 'zakat_ushr':
        final int wealthAfn = val.round();
        const int nisabThresholdAfn = 85 * 5120; // 435,200 AFN
        final int zakatDueAfn = _calc.calculateShariaZakatAfn(
          cashAfn: wealthAfn,
          goldGrams: 0,
        );
        final int ushrNaturalAfn = (wealthAfn * 0.10).round();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'مجموع دارایی نقدی، طلا و اموال تجارتی (افغانی)',
              presets: const <String>['300000', '550000', '1000000', '2500000'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: zakatDueAfn > 0
                  ? 'مبلغ زکات واجب سالانه (۲.۵٪)'
                  : 'کمتر از حد نصاب شرعی (زکات واجب نیست)',
              value: AfghanDariFormatters.formatAfn(zakatDueAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'نصاب شرعی فقه حنفی (۸۵ گرم طلای ۲۱ عیار)',
              AfghanDariFormatters.formatAfn(nisabThresholdAfn),
            ),
            _buildResultLine(
              p,
              'عشر محصولات زراعتی آبیاری طبیعی (۱۰٪)',
              AfghanDariFormatters.formatAfn(ushrNaturalAfn),
            ),
          ],
        );

      case 'customs_calc':
        final int goodsValueAfn = (val * 68.50).round();
        final int customsTariffAfn = (goodsValueAfn * (_customsRatePct / 100.0)).round();
        final int vatAndServiceFeeAfn = (goodsValueAfn * 0.03).round();
        final int totalCustomsPayableAfn = customsTariffAfn + vatAndServiceFeeAfn;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: '5.0', label: 'مواد اولیه (۵٪)'),
                (id: '10.0', label: 'کالای عمومی (۱۰٪)'),
                (id: '16.0', label: 'لوازم لوکس (۱۶٪)'),
              ],
              selectedId: _customsRatePct.toStringAsFixed(1),
              onSelect: (String v) => setState(() => _customsRatePct = double.parse(v)),
            ),
            const SizedBox(height: 12),
            _buildNumberInputField(
              p,
              label: 'ارزش گمرکی محموله (دالر امریکا USD)',
              presets: const <String>['1000', '2500', '5000', '10000'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'مجموع محصول و عواید گمرکی قابل پرداخت',
              value: AfghanDariFormatters.formatAfn(totalCustomsPayableAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'ارزش معادل محموله به افغانی',
              AfghanDariFormatters.formatAfn(goodsValueAfn),
            ),
            _buildResultLine(
              p,
              'تعرفه گمرکی + مالیات و خدمات بندری',
              '${AfghanDariFormatters.formatAfn(customsTariffAfn, includeUnit: false)} + ${AfghanDariFormatters.formatAfn(vatAndServiceFeeAfn)}',
            ),
          ],
        );

      case 'hawala_fee':
        final int amountAfn = val.round();
        final int traditionalSarafiFeeAfn = amountAfn <= 0 ? 0 : math.max(50, (amountAfn * 0.008).round());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'مبلغ انتقال به ولایات (افغانی)',
              presets: const <String>['10000', '50000', '100000', '250000'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'صرفه‌جویی خالص شما با انتقال در PBank',
              value: AfghanDariFormatters.formatAfn(traditionalSarafiFeeAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'کارمزد انتقال آنی در PBank (۳۴ ولایت)',
              '۰ افغانی (کاملاً رایگان)',
            ),
            _buildResultLine(
              p,
              'کارمزد صرافی سنتی بازار',
              AfghanDariFormatters.formatAfn(traditionalSarafiFeeAfn),
            ),
          ],
        );

      case 'land_jerib':
        final double jeribs = _landUnit == 'jerib'
            ? val
            : (_landUnit == 'beswa' ? val / 20.0 : val / 2000.0);
        final double sqm = jeribs * 2000.0;
        final double beswa = jeribs * 20.0;
        final double beswasa = jeribs * 400.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: 'jerib', label: 'ورودی به جریب'),
                (id: 'beswa', label: 'ورودی به بسوه'),
                (id: 'sqm', label: 'ورودی به متر مربع'),
              ],
              selectedId: _landUnit,
              onSelect: (String v) => setState(() => _landUnit = v),
            ),
            const SizedBox(height: 12),
            _buildNumberInputField(
              p,
              label: _landUnit == 'jerib'
                  ? 'مساحت زمین (جریب)'
                  : (_landUnit == 'beswa' ? 'مساحت زمین (بسوه)' : 'مساحت زمین (متر مربع)'),
              presets: _landUnit == 'sqm'
                  ? const <String>['500', '1000', '2000', '5000']
                  : const <String>['1', '2.5', '5', '10'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'مساحت معادل به متر مربع',
              value: '${AfghanDariFormatters.formatAfn(sqm.round(), includeUnit: false)} متر مربع (m²)',
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'معادل به جریب رسمی',
              '${AfghanDariFormatters.toPersianDigits(jeribs.toStringAsFixed(2))} جریب',
            ),
            _buildResultLine(
              p,
              'معادل به بسوه و بسواسه',
              '${AfghanDariFormatters.toPersianDigits(beswa.toStringAsFixed(1))} بسوه | ${AfghanDariFormatters.formatAfn(beswasa.round(), includeUnit: false)} بسواسه',
            ),
          ],
        );

      case 'afghan_weight':
        final double seerKabul = _weightUnit == 'seer'
            ? val
            : (_weightUnit == 'kg' ? val / 7.0 : val * 80.0);
        final double kilograms = seerKabul * 7.0;
        final double charak = seerKabul * 4.0;
        final double kharwar = seerKabul / 80.0;
        final double mannHerat = kilograms / 4.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: 'seer', label: 'سیر کابلی (۷ کیلو)'),
                (id: 'kg', label: 'کیلوگرام'),
                (id: 'kharwar', label: 'خروار (۸۰ سیر)'),
              ],
              selectedId: _weightUnit,
              onSelect: (String v) => setState(() => _weightUnit = v),
            ),
            const SizedBox(height: 12),
            _buildNumberInputField(
              p,
              label: _weightUnit == 'seer'
                  ? 'مقدار وزن (سیر کابلی)'
                  : (_weightUnit == 'kg' ? 'مقدار وزن (کیلوگرام)' : 'مقدار وزن (خروار)'),
              presets: const <String>['1', '5', '10', '50'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'وزن معادل به کیلوگرام',
              value: '${AfghanDariFormatters.toPersianDigits(kilograms.toStringAsFixed(1))} کیلوگرام',
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'معادل به سیر و چارک کابلی',
              '${AfghanDariFormatters.toPersianDigits(seerKabul.toStringAsFixed(2))} سیر | ${AfghanDariFormatters.toPersianDigits(charak.toStringAsFixed(1))} چارک',
            ),
            _buildResultLine(
              p,
              'معادل به خروار و من هرات (۴ کیلو)',
              '${AfghanDariFormatters.toPersianDigits(kharwar.toStringAsFixed(3))} خروار | ${AfghanDariFormatters.toPersianDigits(mannHerat.toStringAsFixed(1))} من هرات',
            ),
          ],
        );

      case 'breshna_tariff':
        final int kwh = val.round().clamp(0, 100000);
        final int b1 = math.min(kwh, 200);
        final int b2 = kwh > 200 ? math.min(kwh - 200, 200) : 0;
        final int b3 = kwh > 400 ? kwh - 400 : 0;
        final int tier1Afn = (b1 * 2.5).round();
        final int tier2Afn = (b2 * 3.75).round();
        final int tier3Afn = (b3 * 6.5).round();
        final int totalAfn = _calc.estimateBreshnaCycleBillAfn(kwh: kwh, isCommercial: false);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'مصرف دوماهه میتر برق برشنا (کیلووات ساعت kWh)',
              presets: const <String>['150', '350', '600', '900'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'مبلغ تخمینی بل برق برشنا (با ۱۰۰ افغانی حق‌العبور میتر)',
              value: AfghanDariFormatters.formatAfn(totalAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'پله اول (۰ تا ۲۰۰ کیلووات × ۲.۵ افغانی)',
              AfghanDariFormatters.formatAfn(tier1Afn),
            ),
            _buildResultLine(
              p,
              'پله دوم (۲۰۱ تا ۴۰۰ کیلووات × ۳.۷۵ افغانی)',
              AfghanDariFormatters.formatAfn(tier2Afn),
            ),
            _buildResultLine(
              p,
              'پله سوم (بالای ۴۰۰ کیلووات × ۶.۵ افغانی)',
              AfghanDariFormatters.formatAfn(tier3Afn),
            ),
          ],
        );

      case 'solar_system':
        final double dailyKwh = val.clamp(0.5, 200.0);
        final int panelCount550W = math.max(1, ((dailyKwh * 1000 * 1.25) / (550 * 5.5)).ceil());
        final int batteryAmpHours12V = math.max(100, (((dailyKwh * 1000) / (12 * 0.75)) / 50).ceil() * 50);
        final double inverterKw = math.max(1.5, ((panelCount550W * 0.55) * 1.25));
        final int estimatedBudgetAfn = (panelCount550W * 9500) + (batteryAmpHours12V * 95) + 18500;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'مصرف برق روزانه منزل یا دفتر (کیلووات ساعت kWh)',
              presets: const <String>['3', '6', '10', '15'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'تعداد پنل سولر ۵۵۰ وات مونوکریستال مورد نیاز',
              value: '${AfghanDariFormatters.toPersianDigits(panelCount550W.toString())} عدد پنل ۵۵۰ وات',
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'ظرفیت بانک بطری پیشنهادی (۱۲ ولت)',
              '${AfghanDariFormatters.formatAfn(batteryAmpHours12V, includeUnit: false)} آمپرساعت (Ah)',
            ),
            _buildResultLine(
              p,
              'قدرت اینورتر سولر هیبرید و بودجه تخمینی',
              '${AfghanDariFormatters.toPersianDigits(inverterKw.toStringAsFixed(1))} کیلووات (~${AfghanDariFormatters.formatAfn(estimatedBudgetAfn)})',
            ),
          ],
        );

      case 'afghan_calendar':
        final int year = val.round().clamp(1300, 1500);
        final String shamsiFormattedDari = AfghanDariFormatters.formatAfghanSolarDate(
          day: _calendarDay,
          monthIndex1Based: _calendarMonth,
          year: year,
        );
        final DateTime greg = AfghanDariFormatters.shamsiToGregorian(
          year,
          _calendarMonth,
          _calendarDay,
        );
        final String gregorianFormattedDari =
            '${AfghanDariFormatters.toPersianDigits(greg.day.toString())} ${AfghanDariFormatters.gregorianMonthsDari[greg.month - 1]} ${AfghanDariFormatters.toPersianDigits(greg.year.toString())}';
        final String hijriQamariApproxDari = AfghanDariFormatters.approximateHijriQamariLabel(greg);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'سال هجری شمسی افغانستان',
              presets: const <String>['1404', '1405', '1406'],
            ),
            const SizedBox(height: 10),
            Text(
              'انتخاب ماه هجری شمسی (حمل تا حوت)',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List<Widget>.generate(
                AfghanDariFormatters.solarHijriMonths.length,
                (int idx) {
                  final int m = idx + 1;
                  final bool selected = _calendarMonth == m;
                  final String mName = AfghanDariFormatters.solarHijriMonths[idx];
                  return InkWell(
                    onTap: () => setState(() => _calendarMonth = m),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? p.textPrimary : p.subtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${AfghanDariFormatters.toPersianDigits(m.toString())}. $mName',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected ? p.canvas : p.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            _buildSegmentedRow(
              p,
              options: const <({String id, String label})>[
                (id: '1', label: 'روز ۱'),
                (id: '10', label: 'روز ۱۰'),
                (id: '15', label: 'روز ۱۵'),
                (id: '25', label: 'روز ۲۵'),
              ],
              selectedId: _calendarDay.toString(),
              onSelect: (String v) => setState(() => _calendarDay = int.parse(v)),
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'تاریخ رسمی هجری شمسی افغانستان',
              value: shamsiFormattedDari,
            ),
            const SizedBox(height: 10),
            _buildResultLine(p, 'معادل میلادی', gregorianFormattedDari),
            _buildResultLine(p, 'معادل هجری قمری', hijriQamariApproxDari),
          ],
        );

      case 'prayer_qibla':
        final Map<String, ({String fajr, String dhuhr, String asr, String maghrib, String isha, String qibla})>
            cityTimes =
            <String, ({String fajr, String dhuhr, String asr, String maghrib, String isha, String qibla})>{
          'کابل': (fajr: '۰۴:۴۸', dhuhr: '۱۲:۱۰', asr: '۱۶:۱۵', maghrib: '۱۸:۰۵', isha: '۱۹:۳۰', qibla: '۲۵۱ درجه'),
          'هرات': (fajr: '۰۵:۱۸', dhuhr: '۱۲:۴۰', asr: '۱۶:۴۵', maghrib: '۱۸:۳۵', isha: '۲۰:۰۰', qibla: '۲۴۱ درجه'),
          'مزار شریف': (fajr: '۰۴:۵۲', dhuhr: '۱۲:۱۸', asr: '۱۶:۲۲', maghrib: '۱۸:۱۲', isha: '۱۹:۳۸', qibla: '۲۴۷ درجه'),
          'قندهار': (fajr: '۰۵:۰۵', dhuhr: '۱۲:۲۴', asr: '۱۶:۲۸', maghrib: '۱۸:۲۰', isha: '۱۹:۴۵', qibla: '۲۵۰ درجه'),
          'جلال‌آباد': (fajr: '۰۴:۴۳', dhuhr: '۱۲:۰۵', asr: '۱۶:۱۰', maghrib: '۱۸:۰۰', isha: '۱۹:۲۵', qibla: '۲۵۲ درجه'),
        };
        final ({String fajr, String dhuhr, String asr, String maghrib, String isha, String qibla}) t =
            cityTimes[_selectedCity]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSegmentedRow(
              p,
              options: cityTimes.keys
                  .map((String c) => (id: c, label: c))
                  .toList(growable: false),
              selectedId: _selectedCity,
              onSelect: (String v) => setState(() => _selectedCity = v),
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'زاویه قبله $_selectedCity نسبت به شمال حقیقی',
              value: '${t.qibla} جنوب غربی',
            ),
            const SizedBox(height: 10),
            _buildResultLine(p, 'اذان صبح (فجر)', t.fajr),
            _buildResultLine(p, 'اذان ظهر', t.dhuhr),
            _buildResultLine(p, 'اذان عصر (مذهب حنفی)', t.asr),
            _buildResultLine(p, 'اذان مغرب (افطار)', t.maghrib),
            _buildResultLine(p, 'اذان عشاء', t.isha),
          ],
        );

      case 'telecom_tax':
        final int topUpAfn = val.round().clamp(0, 1000000);
        final int atraTaxAfn = topUpAfn ~/ 10;
        final int netCreditReceivedAfn = topUpAfn - atraTaxAfn;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildNumberInputField(
              p,
              label: 'مبلغ خرید کریدیت موبایل (افغانی)',
              presets: const <String>['50', '100', '250', '500', '1000'],
            ),
            const SizedBox(height: 12),
            _buildHeroResultBanner(
              p,
              label: 'خالص کریدیت دریافتی در سیم‌کارت (۹۰٪)',
              value: AfghanDariFormatters.formatAfn(netCreditReceivedAfn),
            ),
            const SizedBox(height: 10),
            _buildResultLine(
              p,
              'مالیات ۱۰٪ مخابراتی اترا (ATRA)',
              AfghanDariFormatters.formatAfn(atraTaxAfn),
            ),
            _buildResultLine(
              p,
              'کارمزد خرید مستقیم در PBank',
              '۰ افغانی (بدون کارمزد اضافی)',
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildSegmentedRow(
    PBankPalette p, {
    required List<({String id, String label})> options,
    required String selectedId,
    required ValueChanged<String> onSelect,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.subtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: options.map((({String id, String label}) opt) {
          final bool active = opt.id == selectedId;
          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(opt.id);
              },
              borderRadius: BorderRadius.circular(9),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                decoration: BoxDecoration(
                  color: active ? p.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Text(
                  opt.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                    color: active ? p.textPrimary : p.textTertiary,
                  ),
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }

  Widget _buildNumberInputField(
    PBankPalette p, {
    required String label,
    required List<String> presets,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: p.subtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: TextField(
            key: const Key('afghan-tool-primary-input'),
            controller: _primaryInputCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
            ),
            decoration: const InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 11),
            ),
          ),
        ),
        if (presets.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            children: presets.map((String val) {
              final bool selected =
                  AfghanDariFormatters.toEnglishDigits(_primaryInputCtrl.text.trim()) == val;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _primaryInputCtrl.text = val);
                    },
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? p.textPrimary : p.subtle,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: selected ? p.textPrimary : p.border),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        AfghanDariFormatters.toPersianDigits(val),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected ? p.canvas : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
        ],
      ],
    );
  }

  Widget _buildHeroResultBanner(
    PBankPalette p, {
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.pistachioSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.pistachioFill.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: p.pistachioInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultLine(PBankPalette p, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: p.textTertiary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
