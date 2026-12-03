import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/utilities_usecase.dart';

class _DailyToolMeta {
  const _DailyToolMeta({
    required this.id,
    required this.category,
    required this.shortTitleFa,
    required this.titleFa,
    required this.subtitleFa,
    required this.descriptionFa,
    required this.icon,
    required this.lightBg,
    required this.darkBg,
    required this.lightIcon,
    required this.darkIcon,
    required this.guideTitle,
    required this.guideBullets,
  });

  final String id;
  final String category;
  final String shortTitleFa;
  final String titleFa;
  final String subtitleFa;
  final String descriptionFa;
  final IconData icon;
  final Color lightBg;
  final Color darkBg;
  final Color lightIcon;
  final Color darkIcon;
  final String guideTitle;
  final List<String> guideBullets;
}

/// 1:1 Pixel-Exact Clone of `src/components/AfghanDailyTools.tsx` (Hub + All 12 Interactive Calculators).
class AfghanDailyToolsScreen extends StatefulWidget {
  const AfghanDailyToolsScreen({
    super.key,
    this.onBackToServices,
  });

  final VoidCallback? onBackToServices;

  @override
  State<AfghanDailyToolsScreen> createState() => _AfghanDailyToolsScreenState();
}

class _AfghanDailyToolsScreenState extends State<AfghanDailyToolsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _inputCtrl = TextEditingController(text: '100');
  final CalculateAfghanUtilitiesUseCase _calc = const CalculateAfghanUtilitiesUseCase();

  String _category = 'all';
  String? _activeToolId;
  int _subOption = 0;
  bool _guideOpen = true;
  bool _copiedResult = false;

  static const List<_DailyToolMeta> _tools = <_DailyToolMeta>[
    _DailyToolMeta(
      id: 'fx_exchange',
      category: 'finance',
      shortTitleFa: 'نرخ اسعار',
      titleFa: 'مشاهده نرخ اسعار',
      subtitleFa: 'نرخ خرید و فروش سرای شهزاده و مبدل ارز',
      descriptionFa:
          'نرخ‌های ارز را در بازارهای معتبر افغانستان مشاهده کنید یا از مبدل برای محاسبه دقیق خرید و فروش ارزهای خارجی استفاده کنید.',
      icon: Icons.swap_horiz_rounded,
      lightBg: Color(0xFFEAF6DF),
      darkBg: Color(0x24A8E66B),
      lightIcon: Color(0xFF215928),
      darkIcon: Color(0xFFA8E66B),
      guideTitle: 'راهنمای نرخ اسعار در بازارهای صرافی افغانستان',
      guideBullets: <String>[
        'نرخ خرید مبلغی است که صرافی ارز خارجی شما را به افغانی خریداری می‌کند.',
        'نرخ فروش مبلغی است که صرافی ارز خارجی را به شما می‌فروشد.',
        'کلدار پاکستان، ریال و روپیه هند در بازار بر مبنای هر ۱,۰۰۰ واحد قیمت‌گذاری می‌شوند.',
      ],
    ),
    _DailyToolMeta(
      id: 'afghan_tax',
      category: 'finance',
      shortTitleFa: 'محاسبه مالیات',
      titleFa: 'محاسبه مالیات',
      subtitleFa: 'معاش، پیمانکار و اجاره طبق مقررات وزارت مالیه',
      descriptionFa:
          'مالیات معاش، قرارداد پیمانکاری و کرایه جایداد را که باید قبل از پرداخت طبق مقررات وزارت مالیه کسر شود، محاسبه کنید.',
      icon: Icons.calculate_outlined,
      lightBg: Color(0x1F3B82F6),
      darkBg: Color(0x333B82F6),
      lightIcon: Color(0xFF2563EB),
      darkIcon: Color(0xFF60A5FA),
      guideTitle: 'راهنمای پله‌های مالیاتی وزارت مالیه افغانستان',
      guideBullets: <String>[
        'معاش ماهانه تا ۵,۰۰۰ افغانی معاف از مالیات است.',
        'از ۵,۰۰۱ تا ۱۲,۵۰۰ افغانی ۲٪، تا ۱۰۰,۰۰۰ افغانی ۱۰٪ و مازاد بر ۱۰۰,۰۰۰ افغانی ۲۰٪ محاسبه می‌شود.',
        'پیمانکاران دارای جواز رسمی مشمول ۲٪ مالیات موضوعی و بدون جواز مشمول ۷٪ هستند.',
      ],
    ),
    _DailyToolMeta(
      id: 'afghan_weather',
      category: 'daily',
      shortTitleFa: 'آب‌وهوا',
      titleFa: 'هوا',
      subtitleFa: 'دمای محسوس، رطوبت، باد و پیش‌بینی ۱۰ روزه',
      descriptionFa:
          'وضعیت جوی، دمای محسوس، سرعت باد و ساعات مفید تابش آفتاب در ولایات مهم کشور را بررسی کنید.',
      icon: Icons.wb_sunny_outlined,
      lightBg: Color(0x1F0EA5E9),
      darkBg: Color(0x330EA5E9),
      lightIcon: Color(0xFF0284C7),
      darkIcon: Color(0xFF38BDF8),
      guideTitle: 'راهنمای وضعیت هوا و انرژی آفتابی ولایات',
      guideBullets: <String>[
        'ساعات اوج تابش در کابل و قندهار برای شارژ سولر بین ۰۹:۳۰ صبح تا ۰۳:۳۰ بعدازظهر است.',
        'در فصل زمستان کوتل سالنگ و بامیان نیازمند بررسی روزانه یخ‌بندان هستند.',
      ],
    ),
    _DailyToolMeta(
      id: 'afghan_calendar',
      category: 'daily',
      shortTitleFa: 'مبدل تقویم',
      titleFa: 'مبدل تقویم',
      subtitleFa: 'تبدیل همزمان شمسی (برجی)، میلادی و قمری',
      descriptionFa:
          'تاریخ‌های رسمی هجری شمسی افغانستان (حمل تا حوت) را به‌صورت همزمان به میلادی و هجری قمری تبدیل کنید.',
      icon: Icons.calendar_today_rounded,
      lightBg: Color(0x1FF59E0B),
      darkBg: Color(0x33F59E0B),
      lightIcon: Color(0xFFD97706),
      darkIcon: Color(0xFFFBBF24),
      guideTitle: 'راهنمای ماه‌های رسمی هجری شمسی افغانستان',
      guideBullets: <String>[
        'شش ماه اول سال (حمل، ثور، جوزا، سرطان، اسد، سنبله) ۳۱ روزه هستند.',
        'پنج ماه بعدی (میزان، عقرب، قوس، جدی، دلو) ۳۰ روزه و ماه حوت ۲۹ روزه (در سال کبیسه ۳۰ روزه) است.',
      ],
    ),
    _DailyToolMeta(
      id: 'land_jerib',
      category: 'measurement',
      shortTitleFa: 'تبدیل مساحت',
      titleFa: 'تبدیل مساحت و زمین',
      subtitleFa: 'متر مربع، بسوه، بسواسه، جریب و قیمت زمین',
      descriptionFa:
          'واحدهای رسمی زمین و املاک افغانستان (جریب، بسوه، بسواسه و مترمربع) را به یکدیگر تبدیل کنید.',
      icon: Icons.straighten_rounded,
      lightBg: Color(0x1F10B981),
      darkBg: Color(0x3310B981),
      lightIcon: Color(0xFF059669),
      darkIcon: Color(0xFF34D399),
      guideTitle: 'معیارهای رسمی مساحت زمین در قباله‌های شرعی افغانستان',
      guideBullets: <String>[
        '۱ جریب استاندارد معادل ۲,۰۰۰ مترمربع و برابر با ۲۰ بسوه است.',
        'هر ۱ بسوه معادل ۱۰۰ مترمربع و برابر با ۲۰ بسواسه (هر بسواسه ۵ مترمربع) می‌باشد.',
      ],
    ),
    _DailyToolMeta(
      id: 'afghan_weight',
      category: 'measurement',
      shortTitleFa: 'سیر و چارک',
      titleFa: 'تبدیل وزن و نرخ بار',
      subtitleFa: 'سیر کابلی، چارک، پاو، خروار و کیلوگرام',
      descriptionFa:
          'وزن اجناس و غله‌جات را بر اساس سیر کابلی (۷.۰۶۶ کیلوگرام)، چارک، پاو و خروار محاسبه نمایید.',
      icon: Icons.scale_outlined,
      lightBg: Color(0xFFEAF6DF),
      darkBg: Color(0x24A8E66B),
      lightIcon: Color(0xFF215928),
      darkIcon: Color(0xFFA8E66B),
      guideTitle: 'راهنمای اوزان سنتی بازارهای افغانستان',
      guideBullets: <String>[
        '۱ سیر کابلی معادل ۱۶ پاو = ۴ چارک = ۷.۰۶۶ کیلوگرام است.',
        '۱ خروار کابلی معادل ۸۰ سیر (۵۶۵.۲۸ کیلوگرام) و ۱ من هرات معادل ۴ کیلوگرام است.',
      ],
    ),
    _DailyToolMeta(
      id: 'gold_jewelry',
      category: 'finance',
      shortTitleFa: 'طلا و توله',
      titleFa: 'محاسبه طلا و توله',
      subtitleFa: 'قیمت طلا به توله، گرام، مثقال و مزد ساخت',
      descriptionFa:
          'ارزش دقیق طلا را بر اساس توله بازار زرگری کابل (۱۱.۶۶۴ گرام)، مثقال و عیارهای ۲۴، ۲۱ و ۱۸ محاسبه کنید.',
      icon: Icons.paid_outlined,
      lightBg: Color(0x1FEAB308),
      darkBg: Color(0x33EAB308),
      lightIcon: Color(0xFFCA8A04),
      darkIcon: Color(0xFFFACC15),
      guideTitle: 'راهنمای محاسبه طلا و توله در زرگری‌های افغانستان',
      guideBullets: <String>[
        'هر ۱ توله رسمی طلا معادل ۱۱.۶۶۳۸ گرام است.',
        'طلای عیار ۲۱ پرکاربردترین عیار زیورات در بازارهای کابل، هرات و مزار شریف است.',
      ],
    ),
    _DailyToolMeta(
      id: 'breshna_estimator',
      category: 'daily',
      shortTitleFa: 'برق برشنا',
      titleFa: 'محاسبه صرفیه برق برشنا',
      subtitleFa: 'محاسبه پلکانی بِل برق از روی میتر یا کیلووات',
      descriptionFa:
          'مبلغ تقریبی دوره دوماهه برق رهایشی یا تجارتی برشنا را از روی مصرف کیلووات‌ساعت محاسبه نمایید.',
      icon: Icons.bolt_rounded,
      lightBg: Color(0x1FF97316),
      darkBg: Color(0x33F97316),
      lightIcon: Color(0xFFEA580C),
      darkIcon: Color(0xFFFB923C),
      guideTitle: 'راهنمای تعرفه پلکانی د افغانستان برشنا شرکت',
      guideBullets: <String>[
        'تعرفه برق رهایشی به‌صورت پلکانی محاسبه می‌شود؛ صرفه‌جویی زیر ۲۰۰ کیلووات هزینه را به شکل چشمگیری کاهش می‌دهد.',
        'برق تجارتی و صنعتی با نرخ ثابت مصوب بدون پله یارانه‌ای محاسبه می‌گردد.',
      ],
    ),
    _DailyToolMeta(
      id: 'solar_planner',
      category: 'measurement',
      shortTitleFa: 'سولر و بطری',
      titleFa: 'مهندسی سولر و بطری خانه',
      subtitleFa: 'تعداد تخته سولر، آمپر بطری، کنترولر و انورتر',
      descriptionFa:
          'ظرفیت دقیق تخته‌های سولر، بطری ۱۲ ولت، کنترولر شارژ و انورتر مورد نیاز منزل خود را محاسبه کنید.',
      icon: Icons.wb_twilight_rounded,
      lightBg: Color(0x1F10B981),
      darkBg: Color(0x3310B981),
      lightIcon: Color(0xFF059669),
      darkIcon: Color(0xFF34D399),
      guideTitle: 'راهنمای انتخاب سیستم برق آفتابی خانگی',
      guideBullets: <String>[
        'برای محافظت از عمر بطری‌های لیتیومی و تیزابی، عمق تخلیه مجاز (DoD) رعایت شده است.',
        'استفاده از کنترولر MPPT راندمان شارژ در هوای ابری زمستان را تا ۲۵٪ افزایش می‌دهد.',
      ],
    ),
    _DailyToolMeta(
      id: 'prayer_qibla',
      category: 'daily',
      shortTitleFa: 'اوقات شرعی',
      titleFa: 'اوقات شرعی و قبله‌نما',
      subtitleFa: 'وقت اذان و قطب‌نمای تصویری قبله ولایات',
      descriptionFa:
          'اوقات شرعی اذان به افق ولایات افغانستان (همراه با وقت عصر حنفی) و زاویه دقیق قبله را مشاهده کنید.',
      icon: Icons.explore_outlined,
      lightBg: Color(0x1F14B8A6),
      darkBg: Color(0x3314B8A6),
      lightIcon: Color(0xFF0D9488),
      darkIcon: Color(0xFF2DD4BF),
      guideTitle: 'راهنمای اوقات شرعی و جهت قبله در افغانستان',
      guideBullets: <String>[
        'زاویه قبله در کابل ۲۵۰.۴ درجه و در هرات ۲۴۱.۸ درجه از شمال به سمت غرب (جنوب‌غربی) است.',
        'وقت نماز عصر بر اساس مذهب حنفی (مثلین سایه شاخص) محاسبه شده است.',
      ],
    ),
    _DailyToolMeta(
      id: 'zakat_ushr',
      category: 'finance',
      shortTitleFa: 'زکات و عشر',
      titleFa: 'محاسبه زکات و عشر شرعی',
      subtitleFa: 'حد نصاب ۸۵ گرام طلا، زکات مال و عشر زراعت',
      descriptionFa:
          'زکات سالانه پول نقد و طلا (۲.۵٪ پس از عبور از حد نصاب ۸۵ گرام طلا) و عشر محصولات زراعتی را محاسبه نمایید.',
      icon: Icons.volunteer_activism_outlined,
      lightBg: Color(0x1FEC4899),
      darkBg: Color(0x33EC4899),
      lightIcon: Color(0xFFDB2777),
      darkIcon: Color(0xFFF472B6),
      guideTitle: 'احکام حد نصاب زکات مال و عشر زراعتی',
      guideBullets: <String>[
        'زکات مال زمانی واجب می‌شود که مجموع دارایی نقدی و طلا به ارزش ۸۵ گرام طلا برسد و یک سال قمری بر آن بگذرد.',
        'عشر زمین للمی (بارانی) یک‌دهم (۱۰٪) و زمین آبیاری‌شده با مصرف تیل و واترپمپ نیم‌عشر (۵٪) است.',
      ],
    ),
    _DailyToolMeta(
      id: 'afghan_highways',
      category: 'daily',
      shortTitleFa: 'راه و مسافت',
      titleFa: 'فاصله، تیل و کرایه شاهراه‌ها',
      subtitleFa: 'مسافت، وضعیت کوتل‌ها، مصرف تیل و کرایه',
      descriptionFa:
          'مسافت دقیق شاهراه‌های کشور، زمان سفر، مصرف تیل موتر و کرایه متعارف مسیرهای ولایتی را برآورد کنید.',
      icon: Icons.place_outlined,
      lightBg: Color(0x1F6366F1),
      darkBg: Color(0x336366F1),
      lightIcon: Color(0xFF4F46E5),
      darkIcon: Color(0xFF818CF8),
      guideTitle: 'راهنمای سفر در شاهراه‌های افغانستان',
      guideBullets: <String>[
        'مصرف تیل بر اساس میانگین موتر کرولا در مسیر کوهستانی (۷.۵ لیتر در هر ۱۰۰ کیلومتر) محاسبه شده است.',
        'پیش از حرکت در مسیر سالنگ و غوربند از باز بودن مسیر اطمینان حاصل کنید.',
      ],
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  double get _numVal =>
      double.tryParse(AfghanDariFormatters.toEnglishDigits(_inputCtrl.text.trim())) ?? 0;

  void _openTool(String id) {
    setState(() {
      _activeToolId = id;
      _subOption = 0;
      _copiedResult = false;
      _guideOpen = true;
      _inputCtrl.text = switch (id) {
        'afghan_tax' => '25000',
        'zakat_ushr' => '500000',
        'land_jerib' => '2',
        'afghan_weight' => '10',
        'gold_jewelry' => '2',
        'breshna_estimator' => '240',
        'solar_planner' => '6',
        'afghan_calendar' => '10',
        _ => '100',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);

    if (_activeToolId != null) {
      final meta = _tools.firstWhere(
        (_DailyToolMeta t) => t.id == _activeToolId,
        orElse: () => _tools.first,
      );
      return _buildToolDetailView(p, meta);
    }

    final q = _searchCtrl.text.trim();
    final filtered = _tools.where((_DailyToolMeta t) {
      final catOk = _category == 'all' || t.category == _category;
      if (!catOk) return false;
      if (q.isEmpty) return true;
      return t.titleFa.contains(q) || t.shortTitleFa.contains(q) || t.subtitleFa.contains(q);
    }).toList();

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: <Widget>[
            // 1. Top Navigation Row (`صفحه اصلی خدمات`)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                PBankCircleIconButton(
                  size: 40,
                  onTap: () {
                    if (widget.onBackToServices != null) {
                      widget.onBackToServices!();
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'صفحه اصلی خدمات',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
            const SizedBox(height: 16),

            // 2. Editorial Header
            Text(
              'ابزارهای روزمره افغانستان',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'مجموعهٔ ۱۲ ابزار دقیق مالی، تجارتی، تقویمی و مهندسی منطبق با معیارهای بازار، وزارت مالیه و فرهنگ مردم افغانستان.',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                height: 1.55,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 14),

            // 3. Search Input
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'جستجوی ابزار (مثلاً اسعار، مالیات، جریب، تقویم...)',
                prefixIcon: Icon(Icons.search_rounded, size: 17, color: p.textTertiary),
                filled: true,
                fillColor: p.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.pistachioInk),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 4. 4-Column Category Filter Bar
            Row(
              children: <Widget>[
                for (var i = 0; i < 4; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        final cat = const <(String, String)>[
                          ('all', 'همه (۱۲)'),
                          ('finance', 'مالی و بازار'),
                          ('measurement', 'زمین و مقیاس'),
                          ('daily', 'زندگی و سفر'),
                        ][i];
                        final active = _category == cat.$1;
                        return GestureDetector(
                          onTap: () => setState(() => _category = cat.$1),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? p.pistachioFill : p.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: active ? null : Border.all(color: p.border),
                            ),
                            child: Text(
                              cat.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: active ? p.pistachioOnFill : p.textSecondary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // 5. 2-Column Tools Grid (`grid-cols-2 gap-3`)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.18,
              ),
              itemBuilder: (_, int idx) {
                final tool = filtered[idx];
                return PBankSurfaceCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.all(14),
                  onTap: () => _openTool(tool.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: p.isDark ? tool.darkBg : tool.lightBg,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              tool.icon,
                              size: 22,
                              color: p.isDark ? tool.darkIcon : tool.lightIcon,
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 18, color: p.textTertiary),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            tool.shortTitleFa,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tool.subtitleFa,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              height: 1.35,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolDetailView(PBankPalette p, _DailyToolMeta meta) {
    final (calcWidget, copyText) = _buildCalculatorContent(p, meta);

    return ColoredBox(
      color: p.canvas,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
          children: <Widget>[
            // 1. Top Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                PBankCircleIconButton(
                  size: 40,
                  onTap: () => setState(() => _activeToolId = null),
                  child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                ),
                Text(
                  'صفحه اصلی ابزارها',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 40),
              ],
            ),
            const SizedBox(height: 12),

            // 2. Horizontal 12-Pill Quick-Jump Switcher Bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final t in _tools)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onTap: () => _openTool(t.id),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.id == meta.id ? p.pistachioFill : p.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: t.id == meta.id ? null : Border.all(color: p.border),
                          ),
                          child: Text(
                            t.shortTitleFa,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: t.id == meta.id ? p.pistachioOnFill : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 3. Editorial Tool Header
            Text(
              meta.titleFa,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              meta.descriptionFa,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 12.5,
                height: 1.55,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // 4. Interactive Calculator Card
            PBankSurfaceCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(16),
              child: calcWidget,
            ),
            const SizedBox(height: 12),

            // 5. Copy Calculation Button
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Clipboard.setData(ClipboardData(text: copyText));
                setState(() => _copiedResult = true);
              },
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _copiedResult ? const Color(0x2610B981) : p.subtle,
                  borderRadius: BorderRadius.circular(16),
                  border: _copiedResult
                      ? Border.all(color: const Color(0x4D10B981))
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      _copiedResult ? Icons.check_rounded : Icons.copy_rounded,
                      size: 15,
                      color: _copiedResult ? const Color(0xFF10B981) : p.pistachioInk,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _copiedResult
                          ? 'نتیجه محاسبه با موفقیت کپی شد ✓'
                          : 'کپی نتیجه ${meta.shortTitleFa}',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _copiedResult ? const Color(0xFF10B981) : p.pistachioInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 6. Tool Guide Accordion (Expanded by default!)
            PBankSurfaceCard(
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  InkWell(
                    onTap: () => setState(() => _guideOpen = !_guideOpen),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.info_outline_rounded, size: 16, color: p.pistachioInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              meta.guideTitle,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          Icon(
                            _guideOpen
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: p.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_guideOpen) ...<Widget>[
                    Divider(height: 1, color: p.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Column(
                        children: <Widget>[
                          for (final bullet in meta.guideBullets)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    width: 6,
                                    height: 6,
                                    margin: const EdgeInsets.only(top: 7, left: 8),
                                    decoration: BoxDecoration(
                                      color: p.pistachioInk,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      bullet,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        height: 1.5,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  (Widget, String) _buildCalculatorContent(PBankPalette p, _DailyToolMeta meta) {
    switch (meta.id) {
      case 'fx_exchange':
        const markets = <(String, double)>[
          ('سرای شهزاده کابل', 0.0),
          ('مارکیت خراسان هرات', 0.10),
          ('مارکیت کفایت مزار شریف', 0.15),
          ('صرافی چوک شهدا قندهار', 0.12),
        ];
        final spread = markets[_subOption.clamp(0, 3)].$2;
        final usdBuy = 66.20 + spread;
        final usdSell = 66.25 + spread;
        final eurBuy = 73.30 + spread;
        final pkrBuy = 241.50 + spread;
        final sarBuy = 17.60 + spread;
        final convertedAfn = (_numVal * usdBuy).round();
        final summary =
            'نرخ اسعار (${markets[_subOption.clamp(0, 3)].$1}): ${_numVal.toStringAsFixed(0)} USD = ${AfghanDariFormatters.formatWebAfn(convertedAfn)} افغانی';
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List<Widget>.generate(markets.length, (int i) {
                  return ChoiceChip(
                    label: Text(markets[i].$1, style: const TextStyle(fontSize: 11.5)),
                    selected: _subOption == i,
                    selectedColor: p.pistachioFill,
                    onSelected: (_) => setState(() => _subOption = i),
                  );
                }),
              ),
              const SizedBox(height: 12),
              _numField(p, 'مقدار دالر امریکا (USD)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'معادل: ${AfghanDariFormatters.formatWebAfn(convertedAfn)} افغانی',
                secondary:
                    'خرید USD: ${usdBuy.toStringAsFixed(2)} | فروش: ${usdSell.toStringAsFixed(2)} · یورو: ${eurBuy.toStringAsFixed(2)} · هزار کلدار: ${pkrBuy.toStringAsFixed(1)} · ریال سعودی: ${sarBuy.toStringAsFixed(2)}',
              ),
            ],
          ),
          summary,
        );

      case 'afghan_tax':
        final gross = _numVal.round();
        final tax = _subOption == 0
            ? _calc.calculateMonthlySalaryTaxAfn(gross)
            : (_subOption == 1
                ? _calc.calculateMonthlyRentTaxAfn(gross)
                : (gross * 0.02).round());
        final net = gross - tax;
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['معاش', 'اجاره', 'پیمانکار (۲٪)'], 3),
              const SizedBox(height: 12),
              _numField(p, 'درآمد ناخالص (قبل از مالیات - افغانی)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'مالیات قابل کسر: ${AfghanDariFormatters.formatWebAfn(tax)} افغانی',
                secondary:
                    'خالص قابل پرداخت: ${AfghanDariFormatters.formatWebAfn(net)} افغانی',
              ),
            ],
          ),
          'مالیات وزارت مالیه: ناخالص $gross افغانی | مالیات: $tax افغانی | خالص: $net افغانی',
        );

      case 'gold_jewelry':
        final tola = _numVal;
        final grams = tola * 11.664;
        final rate = _subOption == 0 ? 5120 : (_subOption == 1 ? 5850 : 4390);
        final totalAfn = (grams * (rate + 350)).round();
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['عیار ۲۱', 'عیار ۲۴', 'عیار ۱۸'], 3),
              const SizedBox(height: 12),
              _numField(p, 'وزن طلا به توله (۱ توله = ۱۱.۶۶۴ گرام)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'ارزش کل با مزد ساخت: ${AfghanDariFormatters.formatWebAfn(totalAfn)} افغانی',
                secondary: 'وزن دقیق: ${grams.toStringAsFixed(2)} گرام',
              ),
            ],
          ),
          'ارزش طلا ($tola توله): $totalAfn افغانی',
        );

      case 'zakat_ushr':
        final cash = _numVal.round();
        final zakat = _calc.calculateShariaZakatAfn(cashAfn: cash, goldGrams: 0);
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _numField(p, 'مجموع پول نقد و پس‌انداز سالانه (افغانی)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: zakat > 0
                    ? 'زکات واجب (۲.۵٪): ${AfghanDariFormatters.formatWebAfn(zakat)} افغانی'
                    : 'زیر حد نصاب شرعی (۴۳۵,۲۰۰ افغانی معادل ۸۵ گرام طلا)',
                secondary: 'عشر زمین للمی ۱۰٪ و زمین آبیاری‌شده با مصرف واترپمپ ۵٪ است.',
              ),
            ],
          ),
          'زکات شرعی برای $cash افغانی: $zakat افغانی',
        );

      case 'land_jerib':
        final jeribs = _numVal;
        final sqm = (jeribs * 2000).round();
        final beswa = (jeribs * 20).round();
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _numField(p, 'مساحت زمین به جریب'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary:
                    '${AfghanDariFormatters.formatWebAfn(sqm)} متر مربع (${AfghanDariFormatters.toDariDigits(beswa.toString())} بسوه)',
                secondary: '۱ جریب = ۲۰ بسوه = ۴۰۰ بسواسه = ۲,۰۰۰ متر مربع',
              ),
            ],
          ),
          '$jeribs جریب = $sqm متر مربع ($beswa بسوه)',
        );

      case 'afghan_weight':
        final seers = _numVal;
        final kg = seers * 7.066;
        final charaks = seers * 4;
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _numField(p, 'وزن بار به سیر کابلی'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'معادل: ${kg.toStringAsFixed(2)} کیلوگرام',
                secondary:
                    '${charaks.toStringAsFixed(1)} چارک · ۱ خروار = ۸۰ سیر (۵۶۵.۲۸ کیلوگرام)',
              ),
            ],
          ),
          '$seers سیر کابلی = ${kg.toStringAsFixed(2)} کیلوگرام',
        );

      case 'breshna_estimator':
        final kwh = _numVal.round();
        final bill = _calc.estimateBreshnaCycleBillAfn(
          kwh: kwh,
          isCommercial: _subOption == 1,
        );
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['رهایشی (خانه)', 'تجارتی (دکان)'], 2),
              const SizedBox(height: 12),
              _numField(p, 'مصرف دوره دوماهه (کیلووات ساعت kWh)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'تخمین بل برق: ${AfghanDariFormatters.formatWebAfn(bill)} افغانی',
                secondary: 'محاسبه پلکانی برشنا همراه با کمیشن بانکی و قرطاسیه',
              ),
            ],
          ),
          'صرفیه برق برشنا ($kwh kWh): $bill افغانی',
        );

      case 'solar_planner':
        final lights = _numVal.round().clamp(1, 40);
        final plan = _calc.calculateHomeSolar(
          lightsCount: lights,
          fansCount: 2,
          hasTv: true,
          hasFridge: _subOption == 1,
          backupHours: 6,
          panelWatts: 550,
        );
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['بدون یخچال', 'شامل یخچال خانگی'], 2),
              const SizedBox(height: 12),
              _numField(p, 'تعداد گروپ روشنایی (۱۵ وات)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary:
                    '${AfghanDariFormatters.toDariDigits(plan.panelCount.toString())} تخته سولر ۵۵۰ وات + بطری ${AfghanDariFormatters.toDariDigits(plan.batteryAh12V.toString())} آمپر',
                secondary:
                    'انورتر پیشنهادی: ${plan.inverterWatts}W · کنترولر شارژ: ${plan.controllerAmps}A',
              ),
            ],
          ),
          'سیستم سولر: ${plan.panelCount} تخته 550W + بطری ${plan.batteryAh12V}Ah',
        );

      case 'afghan_calendar':
        final shamsiDay = _numVal.round().clamp(1, 30);
        final greg = AfghanDariFormatters.shamsiToGregorian(1405, 9, shamsiDay);
        final qamari = AfghanDariFormatters.approximateHijriQamariLabel(greg);
        final shamsiStr = AfghanDariFormatters.formatAfghanSolarDate(
          day: shamsiDay,
          monthIndex1Based: 9,
          year: 1405,
        );
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _numField(p, 'روز ماه قوس ۱۴۰۵ (۱ تا ۳۰)'),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'هجری شمسی: $shamsiStr',
                secondary:
                    'میلادی: ${greg.day} ${AfghanDariFormatters.gregorianMonthsDari[greg.month - 1]} ${greg.year} · هجری قمری: $qamari',
              ),
            ],
          ),
          '$shamsiStr = ${greg.year}-${greg.month}-${greg.day} = $qamari',
        );

      case 'prayer_qibla':
        const cities = <(String, String, String)>[
          ('کابل', '۲۵۰.۴ درجه جنوب‌غربی', 'صبح ۰۵:۱۸ · ظهر ۱۱:۴۸ · عصر حنفی ۱۵:۱۸ · مغرب ۱۶:۵۲'),
          ('هرات', '۲۴۱.۸ درجه جنوب‌غربی', 'صبح ۰۵:۴۶ · ظهر ۱۲:۱۶ · عصر حنفی ۱۵:۴۸ · مغرب ۱۷:۲۲'),
          ('مزار شریف', '۲۴۶.۱ درجه جنوب‌غربی', 'صبح ۰۵:۲۴ · ظهر ۱۱:۵۴ · عصر حنفی ۱۵:۲۱ · مغرب ۱۶:۵۵'),
          ('قندهار', '۲۵۱.۹ درجه جنوب‌غربی', 'صبح ۰۵:۳۱ · ظهر ۱۲:۰۳ · عصر حنفی ۱۵:۳۹ · مغرب ۱۷:۱۴'),
        ];
        final city = cities[_subOption.clamp(0, 3)];
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['کابل', 'هرات', 'مزار شریف', 'قندهار'], 4),
              const SizedBox(height: 12),
              _ResultBanner(
                primary: 'زاویه قبله ${city.$1}: ${city.$2}',
                secondary: city.$3,
              ),
            ],
          ),
          'اوقات شرعی ${city.$1}: ${city.$3} | قبله: ${city.$2}',
        );

      case 'afghan_weather':
        const wx = <(String, String, String)>[
          ('کابل', '۹°C · آفتابی ملایم', 'رطوبت ۳۴٪ · باد ۱۲ km/h · تابش سولر: ۶.۸ ساعت'),
          ('هرات', '۱۶°C · صاف', 'رطوبت ۲۸٪ · باد ۱۸ km/h · تابش سولر: ۷.۲ ساعت'),
          ('مزار شریف', '۱۵°C · نیمه‌ابری', 'رطوبت ۳۹٪ · باد ۱۰ km/h · تابش سولر: ۶.۵ ساعت'),
          ('قندهار', '۲۲°C · آفتابی', 'رطوبت ۲۲٪ · باد ۹ km/h · تابش سولر: ۷.۹ ساعت'),
        ];
        final w = wx[_subOption.clamp(0, 3)];
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _segmentedOptions(p, const <String>['کابل', 'هرات', 'مزار شریف', 'قندهار'], 4),
              const SizedBox(height: 12),
              _ResultBanner(primary: '${w.$1}: ${w.$2}', secondary: w.$3),
            ],
          ),
          'وضعیت هوای ${w.$1}: ${w.$2}',
        );

      default:
        const routes = <(String, int, String, int)>[
          ('کابل - مزار (سالنگ)', 425, '۷ ساعت و ۳۰ دقیقه', 1200),
          ('کابل - هرات', 1060, '۱۶ ساعت', 2800),
          ('کابل - قندهار', 485, '۷ ساعت', 1300),
          ('کابل - جلال‌آباد', 150, '۳ ساعت و ۱۵ دقیقه', 500),
        ];
        final rt = routes[_subOption.clamp(0, 3)];
        final liters = ((rt.$2 / 100.0) * 7.5).round();
        final fuelAfn = liters * 64;
        return (
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List<Widget>.generate(routes.length, (int i) {
                  return ChoiceChip(
                    label: Text(routes[i].$1, style: const TextStyle(fontSize: 11.5)),
                    selected: _subOption == i,
                    selectedColor: p.pistachioFill,
                    onSelected: (_) => setState(() => _subOption = i),
                  );
                }),
              ),
              const SizedBox(height: 12),
              _ResultBanner(
                primary:
                    'مسافت: ${AfghanDariFormatters.toDariDigits(rt.$2.toString())} کیلومتر · مصرف تیل: ${AfghanDariFormatters.formatWebAfn(fuelAfn)} افغانی',
                secondary:
                    'مدت سفر: ${rt.$3} · کرایه متعارف موتر: ${AfghanDariFormatters.formatWebAfn(rt.$4)} افغانی',
              ),
            ],
          ),
          '${rt.$1}: ${rt.$2} کیلومتر | تیل: $fuelAfn افغانی',
        );
    }
  }

  Widget _segmentedOptions(PBankPalette p, List<String> labels, int count) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.subtle, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: List<Widget>.generate(count, (int i) {
          final active = _subOption == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _subOption = i),
              child: Container(
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? p.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: active ? p.textPrimary : p.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _numField(PBankPalette p, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: _inputCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() => _copiedResult = false),
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
            ),
            decoration: InputDecoration(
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
        ),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.primary, required this.secondary});

  final String primary;
  final String secondary;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.pistachioSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.pistachioInk.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            primary,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: p.pistachioInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            secondary,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              height: 1.5,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
