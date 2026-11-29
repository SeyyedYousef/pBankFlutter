import React, { useState } from 'react';
import {
  ArrowDownUp,
  ArrowLeft,
  ArrowRight,
  ArrowRightLeft,
  Calendar,
  Calculator,
  Check,
  ChevronDown,
  ChevronLeft,
  Clock,
  Cloud,
  CloudRain,
  CloudSun,
  Coins,
  Compass,
  Copy,
  Droplets,
  HeartHandshake,
  Info,
  MapPin,
  RefreshCw,
  Ruler,
  Scale,
  Search,
  Sparkles,
  Store,
  Sun,
  Thermometer,
  TrendingUp,
  Wind,
  Zap,
} from 'lucide-react';
import {
  formatAFN,
  toEnglishDigits,
  toPersianDigits,
} from '../utils/pbankLogic';

export type AfghanToolId =
  | 'all_tools'
  | 'fx_exchange'
  | 'land_jerib'
  | 'afghan_calendar'
  | 'afghan_tax'
  | 'afghan_weather'
  | 'afghan_weight'
  | 'gold_jewelry'
  | 'breshna_estimator'
  | 'solar_planner'
  | 'prayer_qibla'
  | 'zakat_ushr'
  | 'afghan_highways';

export type ToolCategory = 'all' | 'finance' | 'measurement' | 'daily';

export interface AfghanToolMeta {
  id: Exclude<AfghanToolId, 'all_tools'>;
  category: Exclude<ToolCategory, 'all'>;
  titleFa: string;
  shortTitleFa: string;
  subtitleFa: string;
  descriptionFa: string;
  icon: React.ComponentType<{ className?: string; strokeWidth?: number }>;
  iconColorClass: string;
}

export const AFGHAN_DAILY_TOOLS: AfghanToolMeta[] = [
  {
    id: 'fx_exchange',
    category: 'finance',
    titleFa: 'مشاهده نرخ اسعار',
    shortTitleFa: 'نرخ اسعار',
    subtitleFa: 'نرخ خرید و فروش سرای شهزاده و مبدل ارز',
    descriptionFa:
      'نرخ‌های ارز را در بازارهای معتبر افغانستان مشاهده کنید یا از مبدل برای محاسبه دقیق خرید و فروش ارزهای خارجی استفاده کنید.',
    icon: ArrowRightLeft,
    iconColorClass:
      'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]',
  },
  {
    id: 'afghan_tax',
    category: 'finance',
    titleFa: 'محاسبه مالیات',
    shortTitleFa: 'محاسبه مالیات',
    subtitleFa: 'معاش، پیمانکار و اجاره طبق مقررات وزارت مالیه',
    descriptionFa:
      'مالیات معاش، قرارداد پیمانکاری و کرایه جایداد را که باید قبل از پرداخت طبق مقررات وزارت مالیه کسر شود، به‌سادگی و با حالت معکوس محاسبه کنید.',
    icon: Calculator,
    iconColorClass:
      'bg-[#3B82F6]/12 dark:bg-[#3B82F6]/20 text-[#2563EB] dark:text-[#60A5FA]',
  },
  {
    id: 'afghan_weather',
    category: 'daily',
    titleFa: 'هوا',
    shortTitleFa: 'آب‌وهوا',
    subtitleFa: 'دمای محسوس، رطوبت، باد و پیش‌بینی ۱۰ روزه',
    descriptionFa:
      'وضعیت آب و هوا، دمای محسوس، رطوبت، سرعت باد، شاخص سولر و پیش‌بینی کامل ۱۰ روزه را در ولایات مختلف افغانستان بررسی کنید.',
    icon: CloudSun,
    iconColorClass:
      'bg-[#0EA5E9]/12 dark:bg-[#0EA5E9]/20 text-[#0284C7] dark:text-[#38BDF8]',
  },
  {
    id: 'afghan_calendar',
    category: 'daily',
    titleFa: 'مبدل تقویم',
    shortTitleFa: 'مبدل تقویم',
    subtitleFa: 'تبدیل همزمان شمسی (برجی)، میلادی و قمری',
    descriptionFa:
      'تبدیل دقیق و سه طرفه بین تقویم هجری شمسی (ماه‌های برجی افغانستان)، تقویم میلادی و تقویم هجری قمری به همراه مناسبت‌ها و فاصله زمانی.',
    icon: Calendar,
    iconColorClass:
      'bg-[#F59E0B]/12 dark:bg-[#F59E0B]/20 text-[#D97706] dark:text-[#FBBF24]',
  },
  {
    id: 'land_jerib',
    category: 'measurement',
    titleFa: 'تبدیل مساحت و زمین',
    shortTitleFa: 'تبدیل مساحت',
    subtitleFa: 'متر مربع، بسوه، بسواسه، جریب و قیمت زمین',
    descriptionFa:
      'مساحت زمین، باغ و حویلی را بین متر مربع، بسوه، بسواسه، جریب و هکتار یا از روی طول و عرض زمین به همراه تخمین ارزش کل زمین محاسبه کنید.',
    icon: Ruler,
    iconColorClass:
      'bg-[#10B981]/12 dark:bg-[#10B981]/20 text-[#059669] dark:text-[#34D399]',
  },
  {
    id: 'afghan_weight',
    category: 'measurement',
    titleFa: 'تبدیل وزن و نرخ بار',
    shortTitleFa: 'سیر و چارک',
    subtitleFa: 'سیر کابلی، چارک، پاو، خروار و کیلوگرام',
    descriptionFa:
      'واحدهای سنتی وزن در بازارهای افغانستان (سیر کابلی ۷ کیلویی، چارک، پاو، من هرات و خروار) را به کیلوگرام تبدیل کرده و قیمت کل بار را محاسبه کنید.',
    icon: Scale,
    iconColorClass:
      'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]',
  },
  {
    id: 'gold_jewelry',
    category: 'finance',
    titleFa: 'محاسبه طلا و توله',
    shortTitleFa: 'طلا و توله',
    subtitleFa: 'قیمت طلا به توله، گرام، مثقال و مزد ساخت',
    descriptionFa:
      'ارزش خرید زیورات نو یا فروش طلای شکسته را بر اساس واحد توله (۱۱.۶۶۴ گرام)، گرام و مثقال در عیارهای ۲۱، ۲۴ و ۱۸ بازار زرگری کابل محاسبه کنید.',
    icon: Coins,
    iconColorClass:
      'bg-[#EAB308]/12 dark:bg-[#EAB308]/20 text-[#CA8A04] dark:text-[#FACC15]',
  },
  {
    id: 'breshna_estimator',
    category: 'daily',
    titleFa: 'محاسبه صرفیه برق برشنا',
    shortTitleFa: 'برق برشنا',
    subtitleFa: 'محاسبه پلکانی بِل برق از روی میتر یا کیلووات',
    descriptionFa:
      'مبلغ صرفیه دوره دوماهه برق برشنا را از روی ارقام قبلی و فعلی میتر یا کیلووات مصرفی با تفکیک دقیق پلکانی مسکونی و تجارتی محاسبه کنید.',
    icon: Zap,
    iconColorClass:
      'bg-[#F97316]/12 dark:bg-[#F97316]/20 text-[#EA580C] dark:text-[#FB923C]',
  },
  {
    id: 'solar_planner',
    category: 'measurement',
    titleFa: 'مهندسی سولر و بطری خانه',
    shortTitleFa: 'سولر و بطری',
    subtitleFa: 'تعداد تخته سولر، آمپر بطری، کنترولر و انورتر',
    descriptionFa:
      'بر اساس وسایل برقی منزل و ساعات نیاز در شب، تعداد دقیق تخته‌های سولر (۲۵۰ یا ۵۵۰ وات)، ظرفیت بطری، کنترولر چارج و انورتر را محاسبه کنید.',
    icon: Sun,
    iconColorClass:
      'bg-[#10B981]/12 dark:bg-[#10B981]/20 text-[#059669] dark:text-[#34D399]',
  },
  {
    id: 'prayer_qibla',
    category: 'daily',
    titleFa: 'اوقات شرعی و قبله‌نما',
    shortTitleFa: 'اوقات شرعی',
    subtitleFa: 'وقت اذان و قطب‌نمای تصویری قبله ولایات',
    descriptionFa:
      'اوقات دقیق اذان صبح، طلوع، ظهر، عصر (به فقه حنفی)، مغرب و عشاء و قطب‌نمای تصویری زاویه قبله را برای ولایات افغانستان مشاهده کنید.',
    icon: Compass,
    iconColorClass:
      'bg-[#14B8A6]/12 dark:bg-[#14B8A6]/20 text-[#0D9488] dark:text-[#2DD4BF]',
  },
  {
    id: 'zakat_ushr',
    category: 'finance',
    titleFa: 'محاسبه زکات و عشر شرعی',
    shortTitleFa: 'زکات و عشر',
    subtitleFa: 'حد نصاب ۸۵ گرام طلا، زکات مال و عشر زراعت',
    descriptionFa:
      'مقدار زکات واجب بر پول نقد، اسعار، طلا و اموال تجارتی (پس از کسر قرض‌ها و بررسی حد نصاب شرعی) و عشر محصولات زراعتی را محاسبه کنید.',
    icon: HeartHandshake,
    iconColorClass:
      'bg-[#EC4899]/12 dark:bg-[#EC4899]/20 text-[#DB2777] dark:text-[#F472B6]',
  },
  {
    id: 'afghan_highways',
    category: 'daily',
    titleFa: 'فاصله، تیل و کرایه شاهراه‌ها',
    shortTitleFa: 'راه و مسافت',
    subtitleFa: 'مسافت، وضعیت کوتل‌ها، مصرف تیل و کرایه',
    descriptionFa:
      'فاصله دقیق بین ولایات، وضعیت کوتل‌ها، کرایه موترهای مسافربری و هزینه دقیق تیل سفر با موتر شخصی را بر اساس نوع موتر محاسبه کنید.',
    icon: MapPin,
    iconColorClass:
      'bg-[#6366F1]/12 dark:bg-[#6366F1]/20 text-[#4F46E5] dark:text-[#818CF8]',
  },
];

// ============================================================================
// DATA CONSTANTS FOR AFGHAN DAILY TOOLS
// ============================================================================
interface MarketCurrency {
  code: string;
  unit: number;
  nameEn: string;
  nameFa: string;
  buyAFN: number;
  sellAFN: number;
  changePct: string;
}

const AFGHAN_MARKETS: Record<
  string,
  { id: string; nameEn: string; nameFa: string; spreadOffset: number }
> = {
  sarai_shahzada: {
    id: 'sarai_shahzada',
    nameEn: 'Sarai Shahzada',
    nameFa: 'سرای شهزاده کابل',
    spreadOffset: 0,
  },
  khorasan_herat: {
    id: 'khorasan_herat',
    nameEn: 'Khorasan Market',
    nameFa: 'مارکیت خراسان هرات',
    spreadOffset: 0.1,
  },
  kefayat_mazar: {
    id: 'kefayat_mazar',
    nameEn: 'Kefayat Market',
    nameFa: 'مارکیت کفایت مزار شریف',
    spreadOffset: 0.15,
  },
  shuhada_kandahar: {
    id: 'shuhada_kandahar',
    nameEn: 'Chowk Shuhada',
    nameFa: 'صرافی چوک شهدا قندهار',
    spreadOffset: 0.12,
  },
};

const BASE_CURRENCIES: MarketCurrency[] = [
  {
    code: 'USD',
    unit: 1,
    nameEn: 'US Dollar',
    nameFa: 'دالر امریکا',
    buyAFN: 66.2,
    sellAFN: 66.25,
    changePct: '+0.08%',
  },
  {
    code: 'EUR',
    unit: 1,
    nameEn: 'Euro',
    nameFa: 'یورو اروپا',
    buyAFN: 73.3,
    sellAFN: 73.5,
    changePct: '+0.14%',
  },
  {
    code: 'GBP',
    unit: 1,
    nameEn: 'British Pound',
    nameFa: 'پوند بریتانیا',
    buyAFN: 85.4,
    sellAFN: 85.6,
    changePct: '+0.11%',
  },
  {
    code: 'INR',
    unit: 1000,
    nameEn: 'Indian Rupee',
    nameFa: 'هزار روپیه هند',
    buyAFN: 709.0,
    sellAFN: 709.5,
    changePct: '+0.05%',
  },
  {
    code: 'PKR',
    unit: 1000,
    nameEn: 'Pakistani Rupee',
    nameFa: 'هزار کلدار پاکستان',
    buyAFN: 241.5,
    sellAFN: 242.5,
    changePct: '-0.12%',
  },
  {
    code: 'IRR',
    unit: 1000,
    nameEn: 'Iranian Rial',
    nameFa: 'هزار ریال ایران',
    buyAFN: 0.25,
    sellAFN: 0.26,
    changePct: '-0.20%',
  },
  {
    code: 'SAR',
    unit: 1,
    nameEn: 'Saudi Riyal',
    nameFa: 'ریال سعودی',
    buyAFN: 17.6,
    sellAFN: 17.7,
    changePct: '+0.04%',
  },
  {
    code: 'AED',
    unit: 1,
    nameEn: 'UAE Dirham',
    nameFa: 'درهم امارات',
    buyAFN: 18.02,
    sellAFN: 18.1,
    changePct: '+0.06%',
  },
];

const AFGHAN_SOLAR_MONTHS = [
  'حمل',
  'ثور',
  'جوزا',
  'سرطان',
  'اسد',
  'سنبله',
  'میزان',
  'عقرب',
  'قوس',
  'جدی',
  'دلو',
  'حوت',
];

const AFGHAN_MONTH_DETAILS: Record<
  number,
  { seasonFa: string; occasionFa: string }
> = {
  1: { seasonFa: 'فصل بهار', occasionFa: '۱ حمل: جشن نوروز و آغاز سال نو خورشیدی و دهقان' },
  2: { seasonFa: 'فصل بهار', occasionFa: '۸ ثور: روز پیروزی جهاد مردم افغانستان' },
  3: { seasonFa: 'فصل بهار', occasionFa: 'فصل شکوفایی باغ‌ها و برداشت توت و زردآلو در ولایات' },
  4: { seasonFa: 'فصل تابستان', occasionFa: 'آغاز گرمای تابستان و فصل درو گندم در ولایات مرکزی' },
  5: { seasonFa: 'فصل تابستان', occasionFa: '۲۸ اسد: روز استرداد استقلال افغانستان' },
  6: { seasonFa: 'فصل تابستان', occasionFa: 'فصل برداشت انگور، خربزه و انار در قندهار، هرات و شمالی' },
  7: { seasonFa: 'فصل خزان', occasionFa: 'آغاز سال تعلیمی در مناطق گرمسیر و فصل خزان' },
  8: { seasonFa: 'فصل خزان', occasionFa: 'فصل برداشت زعفران در ولایت هرات و بادام در دایکندی' },
  9: { seasonFa: 'فصل خزان', occasionFa: 'آغاز سرما و آمادگی زمستانی در ولایات کوهستانی' },
  10: { seasonFa: 'فصل زمستان', occasionFa: 'اول جدی: شب چله (یلدا) و آغاز زمستان (چله بزرگ)' },
  11: { seasonFa: 'فصل زمستان', occasionFa: '۲۶ دلو: سالروز خروج قوای خارجی و اوج بارش برف در سالنگ' },
  12: { seasonFa: 'فصل زمستان', occasionFa: 'فصل نهال‌شانی و آمادگی برای جشن نوروز' },
};

const GREGORIAN_MONTHS_FA = [
  'جنوری',
  'فبروری',
  'مارچ',
  'اپریل',
  'می',
  'جون',
  'جولای',
  'اگست',
  'سپتمبر',
  'اکتوبر',
  'نومبر',
  'دسمبر',
];

const HIJRI_QAMARI_MONTHS = [
  'محرم',
  'صفر',
  'ربیع‌الاول',
  'ربیع‌الثانی',
  'جمادی‌الاول',
  'جمادی‌الثانی',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذی‌القعده',
  'ذی‌الحجه',
];

interface CityWeatherProfile {
  id: string;
  nameEn: string;
  nameFa: string;
  temp: number;
  feelsLike: number;
  conditionFa: string;
  humidity: number;
  windKmh: number;
  solarHours: string;
  sunrise: string;
  sunset: string;
  adviceFa: string;
  forecast: {
    dayFa: string;
    high: number;
    low: number;
    type: 'cloud' | 'sun' | 'rain';
  }[];
}

const AFGHAN_CITIES_WEATHER: CityWeatherProfile[] = [
  {
    id: 'kabul',
    nameEn: 'Kabul',
    nameFa: 'کابل',
    temp: 9,
    feelsLike: 5,
    conditionFa: 'ابری',
    humidity: 41,
    windKmh: 6,
    solarHours: '۵.۲ ساعت آفتاب مفید',
    sunrise: '۰۶:۴۴',
    sunset: '۱۷:۰۴',
    adviceFa:
      'هوای کابل در ساعات شب و صبح زود سرد است؛ لباس گرم همراه داشته باشید. برای نصب سولر زاویه ۴۵ درجه جنوبی توصیه می‌شود.',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 11, low: 2, type: 'cloud' },
      { dayFa: 'جمعه', high: 12, low: 3, type: 'cloud' },
      { dayFa: 'شنبه', high: 10, low: 1, type: 'cloud' },
      { dayFa: 'یک‌شنبه', high: 13, low: 3, type: 'sun' },
      { dayFa: 'دوشنبه', high: 14, low: 4, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 9, low: 0, type: 'rain' },
      { dayFa: 'چهارشنبه', high: 11, low: 2, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 13, low: 3, type: 'sun' },
      { dayFa: 'جمعه', high: 12, low: 2, type: 'cloud' },
      { dayFa: 'شنبه', high: 14, low: 3, type: 'sun' },
    ],
  },
  {
    id: 'herat',
    nameEn: 'Herat',
    nameFa: 'هرات',
    temp: 16,
    feelsLike: 14,
    conditionFa: 'صاف و ملایم',
    humidity: 32,
    windKmh: 14,
    solarHours: '۵.۸ ساعت آفتاب مفید',
    sunrise: '۰۷:۱۱',
    sunset: '۱۷:۳۳',
    adviceFa:
      'هوای هرات برای فعالیت‌های زراعتی و برداشت زعفران بسیار مساعد است. وزش باد ملایم در ساعات عصر ادامه دارد.',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 17, low: 6, type: 'sun' },
      { dayFa: 'جمعه', high: 18, low: 7, type: 'sun' },
      { dayFa: 'شنبه', high: 16, low: 5, type: 'cloud' },
      { dayFa: 'یک‌شنبه', high: 17, low: 6, type: 'sun' },
      { dayFa: 'دوشنبه', high: 19, low: 8, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 15, low: 5, type: 'cloud' },
      { dayFa: 'چهارشنبه', high: 17, low: 6, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 18, low: 7, type: 'sun' },
      { dayFa: 'جمعه', high: 16, low: 5, type: 'sun' },
      { dayFa: 'شنبه', high: 17, low: 6, type: 'sun' },
    ],
  },
  {
    id: 'mazar',
    nameEn: 'Mazar-i-Sharif',
    nameFa: 'مزار شریف',
    temp: 15,
    feelsLike: 13,
    conditionFa: 'آفتابی',
    humidity: 36,
    windKmh: 9,
    solarHours: '۵.۵ ساعت آفتاب مفید',
    sunrise: '۰۶:۵۵',
    sunset: '۱۷:۰۷',
    adviceFa:
      'آسمان بلخ و مزار شریف صاف است و تردد در مسیر شاهراه شمال بدون بارندگی گزارش شده است.',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 16, low: 5, type: 'sun' },
      { dayFa: 'جمعه', high: 17, low: 6, type: 'sun' },
      { dayFa: 'شنبه', high: 14, low: 4, type: 'cloud' },
      { dayFa: 'یک‌شنبه', high: 15, low: 4, type: 'sun' },
      { dayFa: 'دوشنبه', high: 17, low: 6, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 13, low: 3, type: 'rain' },
      { dayFa: 'چهارشنبه', high: 15, low: 4, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 16, low: 5, type: 'sun' },
      { dayFa: 'جمعه', high: 15, low: 4, type: 'cloud' },
      { dayFa: 'شنبه', high: 17, low: 6, type: 'sun' },
    ],
  },
  {
    id: 'kandahar',
    nameEn: 'Kandahar',
    nameFa: 'قندهار',
    temp: 22,
    feelsLike: 21,
    conditionFa: 'آفتابی و گرم',
    humidity: 24,
    windKmh: 8,
    solarHours: '۶.۶ ساعت آفتاب مفید',
    sunrise: '۰۶:۵۴',
    sunset: '۱۷:۲۴',
    adviceFa:
      'راندمان تولید برق سولر در قندهار در بالاترین سطح قرار دارد (بیش از ۶.۵ ساعت آفتاب کامل).',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 23, low: 9, type: 'sun' },
      { dayFa: 'جمعه', high: 24, low: 10, type: 'sun' },
      { dayFa: 'شنبه', high: 22, low: 8, type: 'sun' },
      { dayFa: 'یک‌شنبه', high: 23, low: 9, type: 'sun' },
      { dayFa: 'دوشنبه', high: 25, low: 11, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 21, low: 8, type: 'cloud' },
      { dayFa: 'چهارشنبه', high: 23, low: 9, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 24, low: 10, type: 'sun' },
      { dayFa: 'جمعه', high: 23, low: 9, type: 'sun' },
      { dayFa: 'شنبه', high: 24, low: 10, type: 'sun' },
    ],
  },
  {
    id: 'jalalabad',
    nameEn: 'Jalalabad',
    nameFa: 'جلال‌آباد',
    temp: 21,
    feelsLike: 20,
    conditionFa: 'معتدل بهاری',
    humidity: 45,
    windKmh: 5,
    solarHours: '۶.۰ ساعت آفتاب مفید',
    sunrise: '۰۶:۳۹',
    sunset: '۱۷:۰۰',
    adviceFa:
      'هوای ننگرهار و جلال‌آباد کاملاً معتدل و مناسب سفر و تجارت در مسیر تورخم-کابل است.',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 22, low: 11, type: 'sun' },
      { dayFa: 'جمعه', high: 23, low: 12, type: 'sun' },
      { dayFa: 'شنبه', high: 21, low: 10, type: 'cloud' },
      { dayFa: 'یک‌شنبه', high: 22, low: 11, type: 'sun' },
      { dayFa: 'دوشنبه', high: 23, low: 12, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 20, low: 9, type: 'rain' },
      { dayFa: 'چهارشنبه', high: 22, low: 11, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 23, low: 11, type: 'sun' },
      { dayFa: 'جمعه', high: 22, low: 10, type: 'sun' },
      { dayFa: 'شنبه', high: 23, low: 11, type: 'sun' },
    ],
  },
  {
    id: 'bamyan',
    nameEn: 'Bamyan',
    nameFa: 'بامیان',
    temp: 3,
    feelsLike: -2,
    conditionFa: 'سرد کوهستانی',
    humidity: 54,
    windKmh: 12,
    solarHours: '۴.۸ ساعت آفتاب مفید',
    sunrise: '۰۶:۵۰',
    sunset: '۱۷:۱۰',
    adviceFa:
      'در ارتفاعات بامیان و کوتل حاجیگک یخبندان شبانه وجود دارد؛ رانندگان زنجیر چرخ و ضد یخ همراه داشته باشند.',
    forecast: [
      { dayFa: 'پنج‌شنبه', high: 4, low: -5, type: 'cloud' },
      { dayFa: 'جمعه', high: 5, low: -4, type: 'cloud' },
      { dayFa: 'شنبه', high: 2, low: -6, type: 'rain' },
      { dayFa: 'یک‌شنبه', high: 4, low: -5, type: 'sun' },
      { dayFa: 'دوشنبه', high: 6, low: -3, type: 'sun' },
      { dayFa: 'سه‌شنبه', high: 1, low: -7, type: 'rain' },
      { dayFa: 'چهارشنبه', high: 4, low: -5, type: 'sun' },
      { dayFa: 'پنج‌شنبه', high: 5, low: -4, type: 'sun' },
      { dayFa: 'جمعه', high: 4, low: -5, type: 'cloud' },
      { dayFa: 'شنبه', high: 5, low: -4, type: 'sun' },
    ],
  },
];

// ============================================================================
// SLEEK, COMPACT HORIZONTAL BANNER CARD IN SERVICES TAB
// ============================================================================
interface AfghanToolsShowcaseCardProps {
  onSelectTool: (toolId: AfghanToolId) => void;
}

export const AfghanToolsShowcaseCard: React.FC<AfghanToolsShowcaseCardProps> = ({
  onSelectTool,
}) => {
  return (
    <section aria-label="ابزارهای پیشگام">
      <button
        type="button"
        onClick={() => onSelectTool('all_tools')}
        className="w-full min-h-[68px] rounded-[24px] p-3.5 bg-white dark:bg-[#141816] hover:bg-[#FAFBF9] dark:hover:bg-[#191F1C] active:scale-[0.99] border border-black/[0.055] dark:border-white/[0.075] shadow-[0_8px_24px_-8px_rgba(18,15,29,0.05)] dark:shadow-none flex items-center justify-between gap-3.5 text-right transition-all focus:outline-none"
      >
        <div className="flex items-center gap-3.5 min-w-0">
          <div className="w-[54px] h-[54px] rounded-[16px] bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center shrink-0">
            <Sparkles className="w-5.5 h-5.5" strokeWidth={2.1} />
          </div>
          <div className="min-w-0 space-y-0.5">
            <div className="text-[15.5px] font-black tracking-tight text-[#111512] dark:text-[#F3F5F2]">
              ابزارهای کاربردی پیشگام
            </div>
            <div className="text-[12px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
              اسعار، مالیات، هوا، تقویم و ۸ ابزار دیگر
            </div>
          </div>
        </div>

        <div className="flex items-center gap-1 text-[11px] font-extrabold text-[#215928] dark:text-[#A8E66B] shrink-0 whitespace-nowrap">
          <span>۱۲ ابزار</span>
          <ChevronLeft className="w-4 h-4 text-[#B8B4C7] dark:text-[#52525E]" />
        </div>
      </button>
    </section>
  );
};

// ============================================================================
// REUSABLE GUIDE ACCORDION (`ⓘ راهنما و توضیحات کاربردی`)
// ============================================================================
const ToolGuideAccordion: React.FC<{
  title: string;
  items: string[];
}> = ({ title, items }) => {
  const [open, setOpen] = useState(true);
  return (
    <div className="rounded-[22px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] overflow-hidden">
      <button
        type="button"
        onClick={() => setOpen((v) => !v)}
        className="w-full px-4.5 py-3.5 flex items-center justify-between text-right"
      >
        <div className="flex items-center gap-2">
          <Info className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
          <span className="text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2]">
            {title}
          </span>
        </div>
        <ChevronDown
          className={`w-4 h-4 text-[#8E8E99] transition-transform ${
            open ? 'rotate-180' : ''
          }`}
        />
      </button>
      {open && (
        <div className="px-4.5 pb-4 pt-2 border-t border-black/[0.04] dark:border-white/[0.06] space-y-2">
          {items.map((text, idx) => (
            <div
              key={idx}
              className="flex items-start gap-2 text-[11.5px] text-[#505A53] dark:text-[#9CA3AF] leading-relaxed"
            >
              <span className="w-1.5 h-1.5 rounded-full bg-[#215928] dark:bg-[#A8E66B] mt-2 shrink-0" />
              <span>{text}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  );
};

// ============================================================================
// REUSABLE 1-TAP COPY RESULT BUTTON (`کپی نتیجه برای ارسال در تلگرام`)
// ============================================================================
const CopyCalculationButton: React.FC<{
  summaryText: string;
  labelFa?: string;
}> = ({ summaryText, labelFa = 'کپی نتیجه محاسبه برای اشتراک‌گذاری' }) => {
  const [copied, setCopied] = useState(false);
  return (
    <button
      type="button"
      onClick={() => {
        if (navigator.clipboard) {
          navigator.clipboard.writeText(summaryText).catch(() => {});
        }
        setCopied(true);
        setTimeout(() => setCopied(false), 1800);
      }}
      className={`w-full h-10.5 rounded-[16px] text-xs font-extrabold flex items-center justify-center gap-1.5 transition-all ${
        copied
          ? 'bg-[#10B981]/15 text-[#10B981] border border-[#10B981]/30'
          : 'bg-[#ECEEEB] dark:bg-[#1C221F] hover:bg-[#EAF6DF] dark:hover:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]'
      }`}
    >
      {copied ? (
        <>
          <Check className="w-4 h-4" />
          <span>نتیجه محاسبه با موفقیت کپی شد ✓</span>
        </>
      ) : (
        <>
          <Copy className="w-3.5 h-3.5" />
          <span>{labelFa}</span>
        </>
      )}
    </button>
  );
};

// ============================================================================
// MAIN HIGH-VALUE AFGHAN DAILY TOOLS SUITE
// ============================================================================
interface AfghanToolDetailViewProps {
  activeTool: AfghanToolId;
  onSelectTool: (toolId: AfghanToolId) => void;
  onBackToServices: () => void;
}

export const AfghanToolDetailView: React.FC<AfghanToolDetailViewProps> = ({
  activeTool,
  onSelectTool,
  onBackToServices,
}) => {
  // Hub Filter & Search
  const [hubCategory, setHubCategory] = useState<ToolCategory>('all');
  const [hubSearch, setHubSearch] = useState<string>('');

  // 1. FX Exchange States (Matches Reference Screenshots 1 & 2)
  const [fxTab, setFxTab] = useState<'rates' | 'converter'>('rates');
  const [fxMarketId, setFxMarketId] = useState<string>('sarai_shahzada');
  const [fxTradeType, setFxTradeType] = useState<'buy' | 'sell'>('buy');
  const [fxAmount, setFxAmount] = useState<string>('100');
  const [fxFromCode, setFxFromCode] = useState<string>('USD');
  const [fxToCode, setFxToCode] = useState<string>('AFN');
  const [fxUpdatedJustNow, setFxUpdatedJustNow] = useState<boolean>(false);

  // 2. Tax Calculator States (Matches Reference Screenshot 3)
  const [taxCategory, setTaxCategory] = useState<'salary' | 'contractor' | 'rent'>(
    'salary'
  );
  const [contractorLicensed, setContractorLicensed] = useState<boolean>(true);
  const [taxReverseMode, setTaxReverseMode] = useState<boolean>(false);
  const [taxInputAmount, setTaxInputAmount] = useState<string>('25000');

  // 3. Weather States (Matches Reference Screenshot 4)
  const [weatherSearch, setWeatherSearch] = useState<string>('');
  const [weatherCityId, setWeatherCityId] = useState<string>('kabul');

  // 4. Calendar Converter States (Matches Reference Screenshot 5 — True 3-Way Sync)
  const [shamsiYear, setShamsiYear] = useState<number>(1405);
  const [shamsiMonth, setShamsiMonth] = useState<number>(8); // 1-based: 8 = عقرب
  const [shamsiDay, setShamsiDay] = useState<number>(28);

  // 5. Area & Land Price Converter States (Matches Reference Screenshot 6 + Dimensions & Valuation)
  const [areaMode, setAreaMode] = useState<'unit' | 'dimensions'>('unit');
  const [areaAmount, setAreaAmount] = useState<string>('1');
  const [areaFromUnit, setAreaFromUnit] = useState<
    'sqm' | 'jerib' | 'beswa' | 'beswasa' | 'hectare'
  >('jerib');
  const [areaToUnit, setAreaToUnit] = useState<
    'sqm' | 'jerib' | 'beswa' | 'beswasa' | 'hectare'
  >('sqm');
  const [landLengthM, setLandLengthM] = useState<string>('40');
  const [landWidthM, setLandWidthM] = useState<string>('25');
  const [pricePerBeswaAFN, setPricePerBeswaAFN] = useState<string>('150000');

  // 6. Weight & Commodity Price States
  const [weightAmount, setWeightAmount] = useState<string>('2');
  const [weightFromUnit, setWeightFromUnit] = useState<
    'seer_kabul' | 'kg' | 'charak' | 'paw' | 'man_herat' | 'kharwar'
  >('seer_kabul');
  const [weightToUnit, setWeightToUnit] = useState<
    'seer_kabul' | 'kg' | 'charak' | 'paw' | 'man_herat' | 'kharwar'
  >('kg');
  const [pricePerSeerAFN, setPricePerSeerAFN] = useState<string>('240');

  // 7. Gold & Tola States
  const [goldTradeMode, setGoldTradeMode] = useState<'buy_new' | 'sell_scrap'>(
    'buy_new'
  );
  const [goldKarat, setGoldKarat] = useState<21 | 24 | 18>(21);
  const [goldUnit, setGoldUnit] = useState<'tola' | 'gram' | 'mithqal'>('tola');
  const [goldQty, setGoldQty] = useState<string>('1');
  const [goldMakingFeePerGram, setGoldMakingFeePerGram] = useState<string>('350');

  // 8. Breshna Electricity States
  const [breshnaType, setBreshnaType] = useState<'residential' | 'commercial'>(
    'residential'
  );
  const [breshnaInputMode, setBreshnaInputMode] = useState<'kwh' | 'meter'>('kwh');
  const [breshnaKwh, setBreshnaKwh] = useState<string>('320');
  const [breshnaPrevReading, setBreshnaPrevReading] = useState<string>('14200');
  const [breshnaCurrReading, setBreshnaCurrReading] = useState<string>('14520');

  // 9. Solar & Battery Planner States
  const [solarPanelType, setSolarPanelType] = useState<250 | 550>(250);
  const [solarBackupHours, setSolarBackupHours] = useState<number>(6);
  const [solarLights, setSolarLights] = useState<number>(6);
  const [solarFans, setSolarFans] = useState<number>(2);
  const [solarTv, setSolarTv] = useState<boolean>(true);
  const [solarFridge, setSolarFridge] = useState<boolean>(false);

  // 10. Prayer & Qibla States
  const [prayerCity, setPrayerCity] = useState<
    'kabul' | 'herat' | 'mazar' | 'kandahar' | 'jalalabad' | 'bamyan'
  >('kabul');

  // 11. Zakat & Ushr States
  const [zakatTab, setZakatTab] = useState<'wealth' | 'ushr'>('wealth');
  const [zakatCashAFN, setZakatCashAFN] = useState<string>('350000');
  const [zakatGoldGrams, setZakatGoldGrams] = useState<string>('25');
  const [zakatDebtAFN, setZakatDebtAFN] = useState<string>('0');
  const [ushrHarvestAFN, setUshrHarvestAFN] = useState<string>('120000');
  const [ushrIrrigated, setUshrIrrigated] = useState<boolean>(false);

  // 12. Highways & Fuel States
  const [routeIdx, setRouteIdx] = useState<number>(0);
  const [vehicleConsumption, setVehicleConsumption] = useState<number>(8.5);
  const [fuelPricePerLiter, setFuelPricePerLiter] = useState<string>('64');

  // ---------------------------------------------------------------------------
  // VIEW A: ALL 12 TOOLS HUB WITH SEARCH & CATEGORY PILLS
  // ---------------------------------------------------------------------------
  if (activeTool === 'all_tools') {
    const q = hubSearch.trim().toLowerCase();
    const visibleTools = AFGHAN_DAILY_TOOLS.filter((tool) => {
      const matchesCat =
        hubCategory === 'all' || tool.category === hubCategory;
      const matchesQuery =
        !q ||
        tool.titleFa.toLowerCase().includes(q) ||
        tool.shortTitleFa.toLowerCase().includes(q) ||
        tool.subtitleFa.toLowerCase().includes(q);
      return matchesCat && matchesQuery;
    });

    return (
      <div className="pt-2 pb-6 space-y-4">
        <div className="flex items-center justify-between">
          <button
            type="button"
            onClick={onBackToServices}
            className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.06] dark:border-white/[0.08] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
            aria-label="بازگشت به خدمات"
          >
            <ArrowRight className="w-5 h-5" />
          </button>

          <span className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
            صفحه اصلی خدمات
          </span>

          <div className="w-10" />
        </div>

        {/* Editorial Title & Description */}
        <div className="px-0.5">
          <h1 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
            ابزارهای روزمره افغانستان
          </h1>
          <p className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9CA3AF] mt-1 leading-relaxed">
            مجموعهٔ ۱۲ ابزار دقیق مالی، تجارتی، تقویمی و مهندسی منطبق با معیارهای بازار، وزارت مالیه و فرهنگ مردم افغانستان.
          </p>
        </div>

        {/* Clean Search Input */}
        <div className="relative">
          <Search className="w-4 h-4 text-[#8E8E99] absolute right-4 top-1/2 -translate-y-1/2 pointer-events-none" />
          <input
            type="text"
            value={hubSearch}
            onChange={(e) => setHubSearch(e.target.value)}
            placeholder="جستجوی ابزار (مثلاً اسعار، مالیات، جریب، تقویم...)"
            aria-label="جستجوی ابزار"
            className="w-full h-11 pr-11 pl-4 rounded-[18px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] text-xs font-bold text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#8E8E99] focus:outline-none"
          />
        </div>

        {/* Category Filter Tabs */}
        <div className="grid grid-cols-4 gap-1.5">
          {(
            [
              { id: 'all', label: 'همه (۱۲)' },
              { id: 'finance', label: 'مالی و بازار' },
              { id: 'measurement', label: 'زمین و مقیاس' },
              { id: 'daily', label: 'زندگی و سفر' },
            ] as const
          ).map((cat) => (
            <button
              key={cat.id}
              type="button"
              onClick={() => setHubCategory(cat.id)}
              className={`h-9 rounded-xl text-[11px] font-extrabold transition-all ${
                hubCategory === cat.id
                  ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] shadow-2xs'
                  : 'bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] text-[#505A53] dark:text-[#9CA3AF]'
              }`}
            >
              {cat.label}
            </button>
          ))}
        </div>

        {/* 2-Column Grid of Tools */}
        <div className="grid grid-cols-2 gap-3">
          {visibleTools.map((tool) => {
            const Icon = tool.icon;
            return (
              <button
                key={tool.id}
                type="button"
                onClick={() => onSelectTool(tool.id)}
                className="rounded-[22px] p-4 bg-white dark:bg-[#141816] hover:bg-[#FAF9FE] dark:hover:bg-[#1F1F2B] active:scale-[0.98] border border-black/[0.05] dark:border-white/[0.08] shadow-[0_6px_18px_-8px_rgba(18,15,29,0.05)] flex flex-col justify-between gap-3 text-right transition-all"
              >
                <div className="w-full flex items-center justify-between">
                  <div
                    className={`w-11 h-11 rounded-[15px] ${tool.iconColorClass} flex items-center justify-center`}
                  >
                    <Icon className="w-5.5 h-5.5" strokeWidth={2.1} />
                  </div>
                  <ChevronLeft className="w-4 h-4 text-[#B8B4C7] dark:text-[#52525E]" />
                </div>

                <div>
                  <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    {tool.shortTitleFa}
                  </div>
                  <div className="text-[11px] font-medium text-[#505A53] dark:text-[#8E8E99] mt-0.5 line-clamp-2 leading-snug">
                    {tool.subtitleFa}
                  </div>
                </div>
              </button>
            );
          })}
        </div>
      </div>
    );
  }

  const currentToolMeta = AFGHAN_DAILY_TOOLS.find((t) => t.id === activeTool);

  // Helper for 3-Way Calendar Math (Shamsi <-> Gregorian <-> Qamari)
  const computeSynchronizedDates = (sY: number, sM: number, sD: number) => {
    const dayOfYear =
      (sM <= 6 ? (sM - 1) * 31 : 6 * 31 + (sM - 7) * 30) + sD;
    // Nowruz 1405 is March 21, 2026
    const gregDate = new Date(sY + 621, 2, 20 + dayOfYear);
    const gY = gregDate.getFullYear();
    const gM = gregDate.getMonth() + 1;
    const gD = gregDate.getDate();

    // Anchor: 28 Aqrab 1405 = Nov 19, 2026 = 9 Jumada al-Thani 1448
    const anchorGreg = new Date(2026, 10, 19);
    const diffDaysFromToday = Math.round(
      (gregDate.getTime() - anchorGreg.getTime()) / (1000 * 60 * 60 * 24)
    );
    const totalQamariDays = 1448 * 354.367 + 157 + diffDaysFromToday;
    const qY = Math.floor(totalQamariDays / 354.367);
    const remQDays = Math.max(0, Math.round(totalQamariDays - qY * 354.367));
    const qM = Math.min(12, Math.max(1, Math.floor(remQDays / 29.53) + 1));
    const qD = Math.min(
      30,
      Math.max(1, Math.round(remQDays - (qM - 1) * 29.53) + 1)
    );

    const weekdaysFa = [
      'یک‌شنبه',
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنج‌شنبه',
      'جمعه',
      'شنبه',
    ];
    const weekdayFa = weekdaysFa[gregDate.getDay()];

    return { gY, gM, gD, qY, qM, qD, weekdayFa, diffDaysFromToday };
  };

  const handleGregorianChange = (newGY: number, newGM: number, newGD: number) => {
    const targetGreg = new Date(newGY, newGM - 1, newGD);
    const approxSY = newGY - 621;
    const nowruzGreg = new Date(approxSY + 621, 2, 21);
    let diff =
      Math.round(
        (targetGreg.getTime() - nowruzGreg.getTime()) / (1000 * 60 * 60 * 24)
      ) + 1;
    let finalSY = approxSY;
    if (diff < 1) {
      finalSY -= 1;
      diff += 365;
    }
    let finalSM = 1;
    let finalSD = diff;
    if (diff <= 186) {
      finalSM = Math.floor((diff - 1) / 31) + 1;
      finalSD = ((diff - 1) % 31) + 1;
    } else {
      const rem = diff - 186;
      finalSM = Math.min(12, 6 + Math.floor((rem - 1) / 30) + 1);
      finalSD = ((rem - 1) % 30) + 1;
    }
    setShamsiYear(finalSY);
    setShamsiMonth(finalSM);
    setShamsiDay(Math.max(1, Math.min(31, finalSD)));
  };

  const handleQamariChange = (newQY: number, newQM: number, newQD: number) => {
    const targetQDays =
      newQY * 354.367 + Math.round((newQM - 1) * 29.53) + newQD;
    const anchorQDays = 1448 * 354.367 + 157;
    const diffDays = Math.round(targetQDays - anchorQDays);
    const targetGreg = new Date(2026, 10, 19 + diffDays);
    handleGregorianChange(
      targetGreg.getFullYear(),
      targetGreg.getMonth() + 1,
      targetGreg.getDate()
    );
  };

  return (
    <div className="pt-2 pb-8 space-y-4">
      {/* Top Bar Matching Reference Screenshots (`→` on right, `صفحه اصلی ابزارها` in center) */}
      <div className="flex items-center justify-between">
        <button
          type="button"
          onClick={() => onSelectTool('all_tools')}
          className="w-10 h-10 rounded-full bg-white dark:bg-[#141816] border border-black/[0.06] dark:border-white/[0.08] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform shadow-2xs"
          aria-label="بازگشت به صفحه ابزارها"
        >
          <ArrowRight className="w-5 h-5" />
        </button>

        <span className="text-[14px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
          صفحه اصلی ابزارها
        </span>

        <div className="w-10" />
      </div>

      {/* Horizontal Quick-Jump Tool Switcher Bar (Effortless 1-Tap Switching) */}
      <div className="flex items-center gap-1.5 overflow-x-auto no-scrollbar pb-0.5">
        {AFGHAN_DAILY_TOOLS.map((t) => {
          const isCurrent = t.id === activeTool;
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => onSelectTool(t.id)}
              className={`h-8 px-3 rounded-full text-[11px] font-extrabold whitespace-nowrap shrink-0 transition-all ${
                isCurrent
                  ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] shadow-2xs'
                  : 'bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] text-[#505A53] dark:text-[#9CA3AF]'
              }`}
            >
              {t.shortTitleFa}
            </button>
          );
        })}
      </div>

      {/* Editorial Title & Clear Explanatory Description (Right-Aligned) */}
      {currentToolMeta && (
        <div className="px-0.5 space-y-1">
          <h1 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
            {currentToolMeta.titleFa}
          </h1>
          <p className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9CA3AF] leading-relaxed">
            {currentToolMeta.descriptionFa}
          </p>
        </div>
      )}

      {/* =================================================================== */}
      {/* 1. FX EXCHANGE (`مشاهده نرخ اسعار` — Matches Images 1 & 2)         */}
      {/* =================================================================== */}
      {activeTool === 'fx_exchange' &&
        (() => {
          const market =
            AFGHAN_MARKETS[fxMarketId] || AFGHAN_MARKETS.sarai_shahzada;
          const liveCurrencies = BASE_CURRENCIES.map((c) => ({
            ...c,
            buyAFN: +(c.buyAFN + market.spreadOffset).toFixed(2),
            sellAFN: +(c.sellAFN + market.spreadOffset).toFixed(2),
          }));

          const getRateToAFN = (code: string, mode: 'buy' | 'sell') => {
            if (code === 'AFN') return 1;
            const found = liveCurrencies.find((c) => c.code === code);
            if (!found) return 1;
            const raw = mode === 'buy' ? found.buyAFN : found.sellAFN;
            return raw / found.unit;
          };

          const inputVal = parseFloat(toEnglishDigits(fxAmount)) || 0;
          const fromRateAFN = getRateToAFN(fxFromCode, fxTradeType);
          const toRateAFN = getRateToAFN(fxToCode, fxTradeType);
          const convertedVal =
            toRateAFN > 0 ? (inputVal * fromRateAFN) / toRateAFN : 0;
          const oneUnitRate =
            toRateAFN > 0 ? fromRateAFN / toRateAFN : fromRateAFN;

          return (
            <div className="space-y-3.5">
              {/* 2-Tab Pill Switcher (`نرخ‌ها` | `مبدل`) */}
              <div className="grid grid-cols-2 gap-1.5 p-1.5 rounded-[20px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08]">
                <button
                  type="button"
                  onClick={() => setFxTab('rates')}
                  className={`h-10 rounded-[15px] text-[13px] font-extrabold transition-all ${
                    fxTab === 'rates'
                      ? 'bg-[#F2F1F6] dark:bg-[#252530] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                      : 'text-[#505A53] dark:text-[#8E8E99]'
                  }`}
                >
                  نرخ‌ها
                </button>
                <button
                  type="button"
                  onClick={() => setFxTab('converter')}
                  className={`h-10 rounded-[15px] text-[13px] font-extrabold transition-all ${
                    fxTab === 'converter'
                      ? 'bg-[#F2F1F6] dark:bg-[#252530] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                      : 'text-[#505A53] dark:text-[#8E8E99]'
                  }`}
                >
                  مبدل
                </button>
              </div>

              {fxTab === 'rates' ? (
                <>
                  {/* Market Selector & Refresh Card (Image 1) */}
                  <div className="rounded-[24px] p-4 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3.5">
                    <div className="flex items-center gap-3">
                      <div className="w-12 h-12 rounded-[16px] bg-[#1E1E26] text-white flex items-center justify-center shrink-0">
                        <Store className="w-5.5 h-5.5" />
                      </div>
                      <div className="flex-1">
                        <select
                          aria-label="انتخاب بازار صرافی"
                          value={fxMarketId}
                          onChange={(e) => setFxMarketId(e.target.value)}
                          className="w-full h-12 px-3.5 rounded-[16px] bg-[#ECEEEB] dark:bg-[#1C221F] border border-black/[0.07] dark:border-white/[0.08] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                        >
                          {Object.values(AFGHAN_MARKETS).map((m) => (
                            <option
                              key={m.id}
                              value={m.id}
                              className="bg-white dark:bg-[#141816]"
                            >
                              {m.nameEn} — {m.nameFa}
                            </option>
                          ))}
                        </select>
                      </div>
                    </div>

                    <div className="pt-3 border-t border-black/[0.05] dark:border-white/[0.06] flex items-center justify-between">
                      <span className="h-8.5 px-3.5 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[11.5px] font-bold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center gap-1.5">
                        <Clock className="w-3.5 h-3.5 text-[#505A53]" />
                        <span>{fxUpdatedJustNow ? 'به‌روز شد ✓' : 'همین حالا'}</span>
                      </span>

                      <button
                        type="button"
                        onClick={() => {
                          setFxUpdatedJustNow(true);
                          setTimeout(() => setFxUpdatedJustNow(false), 1800);
                        }}
                        className="h-8.5 px-4 rounded-full bg-[#1E1E26] dark:bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] text-[11.5px] font-extrabold inline-flex items-center gap-1.5 active:scale-95 transition-transform"
                      >
                        <RefreshCw className="w-3.5 h-3.5" />
                        <span>به‌روزرسانی</span>
                      </button>
                    </div>
                  </div>

                  {/* Currency Buy/Sell Cards (Image 1) */}
                  <div className="space-y-2.5">
                    {liveCurrencies.map((cur) => (
                      <button
                        key={cur.code}
                        type="button"
                        onClick={() => {
                          setFxFromCode(cur.code);
                          setFxToCode('AFN');
                          setFxAmount(String(cur.unit));
                          setFxTab('converter');
                        }}
                        className="w-full rounded-[22px] p-3.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] grid grid-cols-3 gap-2.5 items-center text-right hover:border-[#215928]/40 dark:hover:border-[#A8E66B]/40 transition-all"
                      >
                        {/* Right: Currency Badge & Name */}
                        <div className="space-y-1">
                          <span
                            dir="ltr"
                            className="inline-block px-2.5 py-1 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                          >
                            {cur.code} {cur.unit}
                          </span>
                          <div className="text-[11px] font-bold text-[#505A53] dark:text-[#9CA3AF] truncate">
                            {cur.nameFa}
                          </div>
                        </div>

                        {/* Middle: Buy Box (خرید — Green) */}
                        <div className="rounded-[16px] p-2.5 bg-[#ECFDF5] dark:bg-[#10B981]/12 text-center">
                          <div className="text-[10.5px] font-bold text-[#047857] dark:text-[#34D399]">
                            خرید
                          </div>
                          <div className="text-[14px] font-black font-mono-tabular text-[#059669] dark:text-[#34D399] mt-0.5">
                            {cur.buyAFN.toFixed(2)}{' '}
                            <span className="text-[10px]">افغانی</span>
                          </div>
                        </div>

                        {/* Left: Sell Box (فروش — Coral) */}
                        <div className="rounded-[16px] p-2.5 bg-[#FEF2F2] dark:bg-[#F43F5E]/12 text-center">
                          <div className="text-[10.5px] font-bold text-[#B91C1C] dark:text-[#FB7185]">
                            فروش
                          </div>
                          <div className="text-[14px] font-black font-mono-tabular text-[#DC2626] dark:text-[#FB7185] mt-0.5">
                            {cur.sellAFN.toFixed(2)}{' '}
                            <span className="text-[10px]">افغانی</span>
                          </div>
                        </div>
                      </button>
                    ))}
                  </div>
                </>
              ) : (
                /* TAB 2: CONVERTER (`مبدل` — Matches Image 2) */
                <div className="space-y-3.5">
                  {/* Active Market Banner */}
                  <div className="rounded-[22px] p-3.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <div className="w-10 h-10 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]">
                        <Store className="w-5 h-5" />
                      </div>
                      <div>
                        <div className="text-[10.5px] font-bold text-[#505A53]">
                          بازار فعلی
                        </div>
                        <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                          {market.nameEn} · {market.nameFa}
                        </div>
                      </div>
                    </div>
                  </div>

                  {/* Buy vs Sell Mode Cards (`خرید` vs `فروش` — Image 2) */}
                  <div className="grid grid-cols-2 gap-2.5 p-2 rounded-[22px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08]">
                    <button
                      type="button"
                      onClick={() => setFxTradeType('buy')}
                      className={`p-3 rounded-[16px] text-center border transition-all ${
                        fxTradeType === 'buy'
                          ? 'bg-[#ECFDF5] dark:bg-[#10B981]/15 border-[#10B981]/40 text-[#059669] dark:text-[#34D399]'
                          : 'bg-transparent border-transparent text-[#505A53] dark:text-[#9CA3AF]'
                      }`}
                    >
                      <div className="text-[13.5px] font-black">
                        {fxTradeType === 'buy' ? '✓ خرید' : '○ خرید'}
                      </div>
                      <div className="text-[10.5px] font-medium mt-0.5 opacity-85">
                        صرافی از شما خرید می‌کند
                      </div>
                    </button>

                    <button
                      type="button"
                      onClick={() => setFxTradeType('sell')}
                      className={`p-3 rounded-[16px] text-center border transition-all ${
                        fxTradeType === 'sell'
                          ? 'bg-[#FEF2F2] dark:bg-[#F43F5E]/15 border-[#F43F5E]/40 text-[#DC2626] dark:text-[#FB7185]'
                          : 'bg-transparent border-transparent text-[#505A53] dark:text-[#9CA3AF]'
                      }`}
                    >
                      <div className="text-[13.5px] font-black">
                        {fxTradeType === 'sell' ? '✓ فروش' : '○ فروش'}
                      </div>
                      <div className="text-[10.5px] font-medium mt-0.5 opacity-85">
                        صرافی به شما می‌فروشد
                      </div>
                    </button>
                  </div>

                  {/* Main Converter Card (`مقدار را وارد کنید` + `از / به`) */}
                  <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                    <div className="flex items-center justify-between pb-3.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                      <span className="text-xs font-extrabold text-[#505A53]">
                        مقدار را وارد کنید
                      </span>
                      <input
                        type="text"
                        inputMode="decimal"
                        dir="ltr"
                        aria-label="مقدار ارز"
                        value={fxAmount}
                        onChange={(e) =>
                          setFxAmount(
                            toEnglishDigits(e.target.value)
                              .replace(/[^0-9.]/g, '')
                              .slice(0, 9)
                          )
                        }
                        placeholder="0.00"
                        className="w-40 bg-transparent text-[24px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                      />
                    </div>

                    <div className="grid grid-cols-[1fr_auto_1fr] gap-2.5 items-end">
                      <div>
                        <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                          از
                        </div>
                        <select
                          aria-label="ارز مبدا"
                          value={fxFromCode}
                          onChange={(e) => setFxFromCode(e.target.value)}
                          className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                        >
                          <option value="AFN">AFN — افغانی</option>
                          {liveCurrencies.map((c) => (
                            <option key={c.code} value={c.code}>
                              {c.code} — {c.nameFa}
                            </option>
                          ))}
                        </select>
                      </div>

                      <button
                        type="button"
                        onClick={() => {
                          const prevFrom = fxFromCode;
                          setFxFromCode(fxToCode);
                          setFxToCode(prevFrom);
                        }}
                        aria-label="جابجایی ارزها"
                        className="w-10 h-11 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-90 transition-transform"
                      >
                        <ArrowRightLeft className="w-4 h-4" />
                      </button>

                      <div>
                        <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                          به
                        </div>
                        <select
                          aria-label="ارز مقصد"
                          value={fxToCode}
                          onChange={(e) => setFxToCode(e.target.value)}
                          className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                        >
                          <option value="AFN">AFN — افغانی</option>
                          {liveCurrencies.map((c) => (
                            <option key={c.code} value={c.code}>
                              {c.code} — {c.nameFa}
                            </option>
                          ))}
                        </select>
                      </div>
                    </div>
                  </div>

                  {/* Converted Result Card & Live Rate Banner */}
                  <div className="rounded-[22px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                    <div className="flex items-center justify-between">
                      <span className="text-xs font-extrabold text-[#505A53]">
                        مبلغ نهایی تبدیل‌شده
                      </span>
                      <span
                        dir="ltr"
                        className="text-[22px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                      >
                        {convertedVal.toLocaleString('en-US', {
                          maximumFractionDigits: 2,
                        })}{' '}
                        {fxToCode}
                      </span>
                    </div>

                    <CopyCalculationButton
                      summaryText={`${inputVal} ${fxFromCode} = ${convertedVal.toFixed(2)} ${fxToCode} (${market.nameFa})`}
                      labelFa="کپی نرخ و نتیجه تبدیل اسعار"
                    />
                  </div>

                  <div className="rounded-[18px] py-3 px-4 bg-[#ECFDF5] dark:bg-[#10B981]/15 border border-[#10B981]/30 text-[#059669] dark:text-[#34D399] text-xs font-extrabold flex items-center justify-center gap-2">
                    <TrendingUp className="w-4 h-4" />
                    <span dir="ltr">
                      1 {fxFromCode} = {oneUnitRate.toFixed(4)} {fxToCode}
                    </span>
                    <span>
                      ({fxTradeType === 'buy' ? 'نرخ خرید' : 'نرخ فروش'})
                    </span>
                  </div>
                </div>
              )}

              <ToolGuideAccordion
                title="راهنمای نرخ اسعار در بازارهای صرافی افغانستان"
                items={[
                  'نرخ خرید: نرخی است که صرافی ارز خارجی (مثلاً دالر) را از شما خریداری کرده و به شما افغانی می‌پردازد.',
                  'نرخ فروش: نرخی است که صرافی ارز خارجی را به شما می‌فروشد و از شما افغانی دریافت می‌کند.',
                  'در بازارهای افغانستان نرخ کلدار پاکستان (PKR)، ریال ایران (IRR) و روپیه هند (INR) بر اساس هر ۱,۰۰۰ واحد اعلام می‌شود.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 2. AFGHAN TAX CALCULATOR (`محاسبه مالیات` — Matches Image 3)       */}
      {/* =================================================================== */}
      {activeTool === 'afghan_tax' &&
        (() => {
          const rawVal = parseFloat(toEnglishDigits(taxInputAmount)) || 0;

          const computeTaxFromGross = (gross: number): number => {
            if (gross <= 0) return 0;
            if (taxCategory === 'salary') {
              if (gross <= 5000) return 0;
              if (gross <= 12500) return (gross - 5000) * 0.02;
              if (gross <= 100000) return 150 + (gross - 12500) * 0.1;
              return 8900 + (gross - 100000) * 0.2;
            }
            if (taxCategory === 'contractor') {
              const rate = contractorLicensed ? 0.02 : 0.07;
              return gross * rate;
            }
            if (gross <= 10000) return 0;
            if (gross <= 100000) return (gross - 10000) * 0.1;
            return 9000 + (gross - 100000) * 0.15;
          };

          const computeGrossFromNet = (net: number): number => {
            if (net <= 0) return 0;
            if (taxCategory === 'salary') {
              if (net <= 5000) return net;
              if (net <= 12350) return (net - 100) / 0.98;
              if (net <= 91100) return (net - 1100) / 0.9;
              return (net - 11100) / 0.8;
            }
            if (taxCategory === 'contractor') {
              const rate = contractorLicensed ? 0.02 : 0.07;
              return net / (1 - rate);
            }
            if (net <= 10000) return net;
            if (net <= 91000) return (net - 1000) / 0.9;
            return (net - 6000) / 0.85;
          };

          const grossAFN = taxReverseMode
            ? computeGrossFromNet(rawVal)
            : rawVal;
          const taxAFN = computeTaxFromGross(grossAFN);
          const netAFN = Math.max(0, grossAFN - taxAFN);
          const effectiveRatePct =
            grossAFN > 0 ? (taxAFN / grossAFN) * 100 : 0;

          return (
            <div className="space-y-3.5">
              {/* Main Input Card with 3 Underline Tabs (`معاش` | `پیمانکار` | `اجاره`) */}
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                <div className="grid grid-cols-3 border-b border-black/[0.06] dark:border-white/[0.07]">
                  {(
                    [
                      { id: 'salary', label: 'معاش' },
                      { id: 'contractor', label: 'پیمانکار' },
                      { id: 'rent', label: 'اجاره' },
                    ] as const
                  ).map((tab) => {
                    const active = taxCategory === tab.id;
                    return (
                      <button
                        key={tab.id}
                        type="button"
                        onClick={() => setTaxCategory(tab.id)}
                        className={`pb-3 text-[13.5px] font-black relative transition-colors ${
                          active
                            ? 'text-[#111512] dark:text-[#F3F5F2]'
                            : 'text-[#8E8E99]'
                        }`}
                      >
                        {tab.label}
                        {active && (
                          <span className="absolute bottom-0 inset-x-4 h-0.5 rounded-full bg-[#111512] dark:bg-[#F3F5F2]" />
                        )}
                      </button>
                    );
                  })}
                </div>

                {/* Contractor License Sub-Selector (Article 72) */}
                {taxCategory === 'contractor' && (
                  <div className="grid grid-cols-2 gap-2">
                    <button
                      type="button"
                      onClick={() => setContractorLicensed(true)}
                      className={`h-9.5 rounded-xl text-xs font-extrabold transition-all ${
                        contractorLicensed
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      دارای جواز رسمی (۲٪)
                    </button>
                    <button
                      type="button"
                      onClick={() => setContractorLicensed(false)}
                      className={`h-9.5 rounded-xl text-xs font-extrabold transition-all ${
                        !contractorLicensed
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      بدون جواز (۷٪)
                    </button>
                  </div>
                )}

                {/* Input Field Row */}
                <div className="flex items-center justify-between py-2 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-bold text-[#505A53]">
                    {taxReverseMode
                      ? 'درآمد خالص (بعد از مالیات)'
                      : 'درآمد ناخالص (قبل از مالیات)'}
                  </span>
                  <input
                    type="text"
                    inputMode="decimal"
                    dir="ltr"
                    aria-label="مبلغ درآمد به افغانی"
                    value={taxInputAmount}
                    onChange={(e) =>
                      setTaxInputAmount(
                        toEnglishDigits(e.target.value)
                          .replace(/[^0-9.]/g, '')
                          .slice(0, 9)
                      )
                    }
                    placeholder="موارد ضروری"
                    className="w-36 bg-transparent text-[20px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  />
                </div>

                {/* Preset Quick Amounts */}
                <div className="grid grid-cols-4 gap-1.5">
                  {[5000, 12500, 25000, 100000].map((amt) => (
                    <button
                      key={amt}
                      type="button"
                      onClick={() => setTaxInputAmount(String(amt))}
                      className="h-8 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[11px] font-extrabold font-mono-tabular text-[#505A53] dark:text-[#9CA3AF] hover:text-[#215928] dark:hover:text-[#A8E66B]"
                    >
                      {formatAFN(amt)} ؋
                    </button>
                  ))}
                </div>

                {/* Reverse Mode Toggle (`حالت معکوس` — Matches Image 3) */}
                <div className="flex items-center justify-between pt-1">
                  <div>
                    <div className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      حالت معکوس
                    </div>
                    <div className="text-[11px] text-[#505A53]">
                      محاسبه مبلغ ناخالص از روی مبلغ خالص دریافتی
                    </div>
                  </div>

                  <button
                    type="button"
                    role="switch"
                    aria-checked={taxReverseMode}
                    onClick={() => setTaxReverseMode((v) => !v)}
                    className={`w-12 h-7 rounded-full p-1 transition-colors flex items-center ${
                      taxReverseMode
                        ? 'bg-[#215928] dark:bg-[#A8E66B] justify-start'
                        : 'bg-black/15 dark:bg-white/20 justify-end'
                    }`}
                  >
                    <span className="w-5 h-5 rounded-full bg-white shadow-xs" />
                  </button>
                </div>
              </div>

              {/* 3-Row Breakdown Result Card (Image 3) */}
              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3.5">
                <div className="flex items-center justify-between pb-3 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-[13.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                    درآمد ناخالص
                  </span>
                  <span
                    dir="ltr"
                    className="text-[16px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {grossAFN.toLocaleString('en-US', {
                      minimumFractionDigits: 2,
                      maximumFractionDigits: 2,
                    })}{' '}
                    AFN
                  </span>
                </div>

                <div className="flex items-center justify-between pb-3 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-[13.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                    مقدار مالیات
                  </span>
                  <span
                    dir="ltr"
                    className="text-[16px] font-black font-mono-tabular text-[#F43F5E]"
                  >
                    {taxAFN.toLocaleString('en-US', {
                      minimumFractionDigits: 2,
                      maximumFractionDigits: 2,
                    })}{' '}
                    AFN
                  </span>
                </div>

                <div className="flex items-center justify-between pb-3 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-[13.5px] font-bold text-[#111512] dark:text-[#F3F5F2]">
                    درآمد خالص
                  </span>
                  <span
                    dir="ltr"
                    className="text-[16px] font-black font-mono-tabular text-[#10B981]"
                  >
                    {netAFN.toLocaleString('en-US', {
                      minimumFractionDigits: 2,
                      maximumFractionDigits: 2,
                    })}{' '}
                    AFN
                  </span>
                </div>

                <div className="pt-1 text-center">
                  <span className="text-[17px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    نرخ مؤثر{' '}
                    <span dir="ltr" className="font-mono-tabular">
                      {effectiveRatePct.toFixed(2)}%
                    </span>
                  </span>
                </div>

                <CopyCalculationButton
                  summaryText={`درآمد ناخالص: ${grossAFN.toFixed(0)} AFN | مالیات: ${taxAFN.toFixed(0)} AFN | درآمد خالص: ${netAFN.toFixed(0)} AFN (نرخ مؤثر: ${effectiveRatePct.toFixed(2)}%)`}
                  labelFa="کپی فیش محاسبه مالیات"
                />
              </div>

              <ToolGuideAccordion
                title="عدم مسئولیت و راهنمای قانونی مالیات وزارت مالیه"
                items={[
                  'مالیات معاش (ماهانه): تا ۵,۰۰۰ افغانی معاف (۰٪) · از ۵,۰۰۱ تا ۱۲,۵۰۰ افغانی (۲٪) · از ۱۲,۵۰۱ تا ۱۰۰,۰۰۰ افغانی (۱۰٪ + ۱۵۰ افغانی) · بالای ۱۰۰,۰۰۰ افغانی (۲۰٪ + ۸,۹۰۰ افغانی).',
                  'مالیات موضوعی پیمانکاران (ماده ۷۲): شرکت‌ها و افراد دارای جواز رسمی ۲٪ و بدون جواز ۷٪ مالیات موضوعی دارند.',
                  'مالیات کرایه جایداد: کرایه ماهانه تا ۱۰,۰۰۰ افغانی معاف، از ۱۰,۰۰۰ تا ۱۰۰,۰۰۰ افغانی ۱۰٪ و مازاد بر ۱۰۰,۰۰۰ افغانی ۱۵٪ محاسبه می‌شود.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 3. AFGHAN WEATHER (`هوا` — Matches Image 4 + Full 10-Day Forecast) */}
      {/* =================================================================== */}
      {activeTool === 'afghan_weather' &&
        (() => {
          const q = weatherSearch.trim().toLowerCase();
          const matchedCity =
            AFGHAN_CITIES_WEATHER.find(
              (c) =>
                (q &&
                  (c.nameFa.includes(q) || c.nameEn.toLowerCase().includes(q))) ||
                (!q && c.id === weatherCityId)
            ) || AFGHAN_CITIES_WEATHER[0];

          return (
            <div className="space-y-3.5">
              {/* Search & Province Pills */}
              <div className="relative">
                <Search className="w-4 h-4 text-[#8E8E99] absolute right-4 top-1/2 -translate-y-1/2 pointer-events-none" />
                <input
                  type="text"
                  value={weatherSearch}
                  onChange={(e) => setWeatherSearch(e.target.value)}
                  placeholder="جستجوی شهر (مثلاً کابل، هرات، مزار...)"
                  aria-label="جستجوی ولایت"
                  className="w-full h-11.5 pr-11 pl-4 rounded-[18px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] text-xs font-bold text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#8E8E99] focus:outline-none"
                />
              </div>

              <div className="grid grid-cols-3 gap-1.5">
                {AFGHAN_CITIES_WEATHER.map((c) => {
                  const active = matchedCity.id === c.id;
                  return (
                    <button
                      key={c.id}
                      type="button"
                      onClick={() => {
                        setWeatherCityId(c.id);
                        setWeatherSearch('');
                      }}
                      className={`h-9 rounded-xl text-xs font-extrabold transition-all ${
                        active
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] text-[#505A53] dark:text-[#9CA3AF]'
                      }`}
                    >
                      {c.nameFa}
                    </button>
                  );
                })}
              </div>

              {/* Main Weather Card (Matches Image 4) */}
              <div className="rounded-[26px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                <div className="flex items-start justify-between">
                  <div>
                    <div className="text-[20px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      {matchedCity.nameEn} · {matchedCity.nameFa}
                    </div>
                    <div className="text-[11px] font-medium text-[#8E8E99] mt-0.5">
                      آپدیت شده امروز · طلوع {matchedCity.sunrise} · غروب{' '}
                      {matchedCity.sunset}
                    </div>
                  </div>
                  <div className="w-11 h-11 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]">
                    <Cloud className="w-5.5 h-5.5" />
                  </div>
                </div>

                <div className="flex items-baseline gap-2 py-1">
                  <span
                    dir="ltr"
                    className="text-[52px] font-black font-mono-tabular leading-none text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {matchedCity.temp}°
                  </span>
                  <span className="text-[18px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    {matchedCity.conditionFa}
                  </span>
                </div>

                {/* 4 Full-Width Metric Rows (`دمای محسوس`, `رطوبت`, `باد`, `تابش سولر`) */}
                <div className="space-y-2.5">
                  <div className="p-3.5 rounded-[18px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-xl bg-white dark:bg-[#141816] flex items-center justify-center">
                        <Thermometer className="w-4.5 h-4.5 text-[#111512] dark:text-[#F3F5F2]" />
                      </div>
                      <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        دمای محسوس
                      </span>
                    </div>
                    <span
                      dir="ltr"
                      className="text-[15px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {matchedCity.feelsLike}°
                    </span>
                  </div>

                  <div className="p-3.5 rounded-[18px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-xl bg-white dark:bg-[#141816] flex items-center justify-center">
                        <Droplets className="w-4.5 h-4.5 text-[#111512] dark:text-[#F3F5F2]" />
                      </div>
                      <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        رطوبت
                      </span>
                    </div>
                    <span
                      dir="ltr"
                      className="text-[15px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {matchedCity.humidity}%
                    </span>
                  </div>

                  <div className="p-3.5 rounded-[18px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-xl bg-white dark:bg-[#141816] flex items-center justify-center">
                        <Wind className="w-4.5 h-4.5 text-[#111512] dark:text-[#F3F5F2]" />
                      </div>
                      <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        باد
                      </span>
                    </div>
                    <span
                      dir="ltr"
                      className="text-[15px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {matchedCity.windKmh} km/h
                    </span>
                  </div>

                  <div className="p-3.5 rounded-[18px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-xl bg-white dark:bg-[#141816] flex items-center justify-center">
                        <Sun className="w-4.5 h-4.5 text-[#F59E0B]" />
                      </div>
                      <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        بازدهی انرژی سولر امروز
                      </span>
                    </div>
                    <span className="text-xs font-extrabold text-[#10B981]">
                      {matchedCity.solarHours}
                    </span>
                  </div>
                </div>
              </div>

              {/* Full 10-Day Forecast Section (`پیش‌بینی ۱۰ روزه` — All 10 Days Rendered!) */}
              <div className="space-y-2.5">
                <div className="flex items-center gap-2 px-1">
                  <Calendar className="w-4 h-4 text-[#111512] dark:text-[#F3F5F2]" />
                  <h2 className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    پیش‌بینی ۱۰ روزه
                  </h2>
                </div>

                <div className="grid grid-cols-5 gap-2">
                  {matchedCity.forecast.map((f, idx) => (
                    <div
                      key={idx}
                      className="rounded-[20px] p-2.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] flex flex-col items-center gap-1.5 text-center"
                    >
                      <span className="text-[10.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate max-w-full">
                        {f.dayFa}
                      </span>
                      <div className="w-8.5 h-8.5 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center">
                        {f.type === 'sun' ? (
                          <Sun className="w-4 h-4 text-[#F59E0B]" />
                        ) : f.type === 'rain' ? (
                          <CloudRain className="w-4 h-4 text-[#3B82F6]" />
                        ) : (
                          <Cloud className="w-4 h-4 text-[#505A53]" />
                        )}
                      </div>
                      <div
                        dir="ltr"
                        className="text-[10.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]"
                      >
                        {f.high}° / <span className="text-[#8E8E99]">{f.low}°</span>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <ToolGuideAccordion
                title={`توصیه اقلیمی، زراعتی و سفر برای ولایت ${matchedCity.nameFa}`}
                items={[
                  matchedCity.adviceFa,
                  'دمای محسوس دمایی است که بدن انسان با توجه به سرعت باد و رطوبت هوا واقعاً احساس می‌کند.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 4. AFGHAN CALENDAR CONVERTER (`مبدل تقویم` — Matches Image 5)      */}
      {/* =================================================================== */}
      {activeTool === 'afghan_calendar' &&
        (() => {
          const { gY, gM, gD, qY, qM, qD, weekdayFa, diffDaysFromToday } =
            computeSynchronizedDates(shamsiYear, shamsiMonth, shamsiDay);
          const monthInfo =
            AFGHAN_MONTH_DETAILS[shamsiMonth] || AFGHAN_MONTH_DETAILS[1];

          return (
            <div className="space-y-3.5">
              {/* Top Reset to Today Button (`بازگرداندن به امروز` — Image 5) */}
              <div className="flex items-center justify-between">
                <span className="text-xs font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  {diffDaysFromToday === 0
                    ? 'تاریخ امروز'
                    : diffDaysFromToday > 0
                      ? `${toPersianDigits(diffDaysFromToday)} روز بعد از امروز`
                      : `${toPersianDigits(Math.abs(diffDaysFromToday))} روز قبل از امروز`}
                </span>
                <button
                  type="button"
                  onClick={() => {
                    setShamsiYear(1405);
                    setShamsiMonth(8);
                    setShamsiDay(28);
                  }}
                  className="h-9 px-3.5 rounded-full bg-white dark:bg-[#141816] border border-black/[0.12] dark:border-white/[0.15] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2] inline-flex items-center gap-1.5 active:scale-95 transition-transform"
                >
                  <Calendar className="w-3.5 h-3.5" />
                  <span>بازگرداندن به امروز</span>
                </button>
              </div>

              {/* 1. Hijri Shamsi (هجری شمسی — برجی افغانستان) */}
              <div className="space-y-1.5">
                <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2] px-1">
                  هجری شمسی
                </div>
                <div className="rounded-[22px] p-3.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] grid grid-cols-[68px_1fr_84px] gap-2.5">
                  <select
                    aria-label="روز شمسی"
                    value={shamsiDay}
                    onChange={(e) => setShamsiDay(Number(e.target.value))}
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {Array.from({ length: 31 }, (_, i) => i + 1).map((d) => (
                      <option key={d} value={d}>
                        {d}
                      </option>
                    ))}
                  </select>

                  <select
                    aria-label="ماه شمسی"
                    value={shamsiMonth}
                    onChange={(e) => setShamsiMonth(Number(e.target.value))}
                    className="h-12 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {AFGHAN_SOLAR_MONTHS.map((m, idx) => (
                      <option key={m} value={idx + 1}>
                        ({idx + 1}) {m}
                      </option>
                    ))}
                  </select>

                  <input
                    type="number"
                    aria-label="سال شمسی"
                    value={shamsiYear}
                    onChange={(e) =>
                      setShamsiYear(
                        Math.max(1300, Math.min(1500, Number(e.target.value) || 1405))
                      )
                    }
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  />
                </div>
              </div>

              {/* 2. Gregorian (میلادی) */}
              <div className="space-y-1.5">
                <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2] px-1">
                  میلادی
                </div>
                <div className="rounded-[22px] p-3.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] grid grid-cols-[68px_1fr_84px] gap-2.5">
                  <select
                    aria-label="روز میلادی"
                    value={gD}
                    onChange={(e) =>
                      handleGregorianChange(gY, gM, Number(e.target.value))
                    }
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {Array.from({ length: 31 }, (_, i) => i + 1).map((d) => (
                      <option key={d} value={d}>
                        {d}
                      </option>
                    ))}
                  </select>

                  <select
                    aria-label="ماه میلادی"
                    value={gM}
                    onChange={(e) =>
                      handleGregorianChange(gY, Number(e.target.value), gD)
                    }
                    className="h-12 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {GREGORIAN_MONTHS_FA.map((m, idx) => (
                      <option key={m} value={idx + 1}>
                        ({idx + 1}) {m}
                      </option>
                    ))}
                  </select>

                  <input
                    type="number"
                    aria-label="سال میلادی"
                    value={gY}
                    onChange={(e) =>
                      handleGregorianChange(
                        Math.max(1950, Math.min(2100, Number(e.target.value) || 2026)),
                        gM,
                        gD
                      )
                    }
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  />
                </div>
              </div>

              {/* 3. Hijri Qamari (هجری قمری) */}
              <div className="space-y-1.5">
                <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2] px-1">
                  هجری قمری
                </div>
                <div className="rounded-[22px] p-3.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] grid grid-cols-[68px_1fr_84px] gap-2.5">
                  <select
                    aria-label="روز قمری"
                    value={qD}
                    onChange={(e) =>
                      handleQamariChange(qY, qM, Number(e.target.value))
                    }
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {Array.from({ length: 30 }, (_, i) => i + 1).map((d) => (
                      <option key={d} value={d}>
                        {d}
                      </option>
                    ))}
                  </select>

                  <select
                    aria-label="ماه قمری"
                    value={qM}
                    onChange={(e) =>
                      handleQamariChange(qY, Number(e.target.value), qD)
                    }
                    className="h-12 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  >
                    {HIJRI_QAMARI_MONTHS.map((m, idx) => (
                      <option key={m} value={idx + 1}>
                        ({idx + 1}) {m}
                      </option>
                    ))}
                  </select>

                  <input
                    type="number"
                    aria-label="سال قمری"
                    value={qY}
                    onChange={(e) =>
                      handleQamariChange(
                        Math.max(1380, Math.min(1520, Number(e.target.value) || 1448)),
                        qM,
                        qD
                      )
                    }
                    className="h-12 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  />
                </div>
              </div>

              {/* Full Formatted Date Summary + Occasion Card */}
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                <div className="text-center space-y-1">
                  <div className="text-sm font-black text-[#215928] dark:text-[#A8E66B]">
                    {weekdayFa} · {toPersianDigits(shamsiDay)}{' '}
                    {AFGHAN_SOLAR_MONTHS[shamsiMonth - 1]}{' '}
                    {toPersianDigits(shamsiYear)} ({monthInfo.seasonFa})
                  </div>
                  <div className="text-xs font-bold text-[#111512] dark:text-[#F3F5F2]">
                    برابر با {toPersianDigits(gD)} {GREGORIAN_MONTHS_FA[gM - 1]}{' '}
                    {toPersianDigits(gY)} میلادی و {toPersianDigits(qD)}{' '}
                    {HIJRI_QAMARI_MONTHS[qM - 1]} {toPersianDigits(qY)} قمری
                  </div>
                </div>

                <div className="p-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[11.5px] font-semibold text-[#505A53] dark:text-[#9CA3AF]">
                  <strong className="text-[#111512] dark:text-[#F3F5F2]">
                    ویژگی و مناسبت برج {AFGHAN_SOLAR_MONTHS[shamsiMonth - 1]}:{' '}
                  </strong>
                  {monthInfo.occasionFa}
                </div>

                <CopyCalculationButton
                  summaryText={`${weekdayFa} ${toPersianDigits(shamsiDay)} ${AFGHAN_SOLAR_MONTHS[shamsiMonth - 1]} ${toPersianDigits(shamsiYear)} شمسی | ${gD} ${GREGORIAN_MONTHS_FA[gM - 1]} ${gY} میلادی | ${toPersianDigits(qD)} ${HIJRI_QAMARI_MONTHS[qM - 1]} ${toPersianDigits(qY)} قمری`}
                  labelFa="کپی تاریخ کامل به هر سه تقویم"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای تقویم رسمی و ماه‌های برجی افغانستان"
                items={[
                  'در افغانستان تقویم هجری شمسی با نام ماه‌های برجی (حمل، ثور، جوزا، سرطان، اسد، سنبله، میزان، عقرب، قوس، جدی، دلو و حوت) در تمامی اسناد، تذکره، قباله و قراردادها استفاده می‌شود.',
                  'شما می‌توانید در هر یک از سه تقویم بالا روز، ماه یا سال را تغییر دهید تا دو تقویم دیگر در همان لحظه تبدیل شوند.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 5. AREA & LAND PRICE CONVERTER (`تبدیل مساحت` — Matches Image 6)   */}
      {/* =================================================================== */}
      {activeTool === 'land_jerib' &&
        (() => {
          const unitToSqm: Record<typeof areaFromUnit, number> = {
            sqm: 1,
            beswasa: 5,
            beswa: 100,
            jerib: 2000,
            hectare: 10000,
          };
          const unitNamesFa: Record<typeof areaFromUnit, string> = {
            sqm: 'متر مربع',
            jerib: 'جریب',
            beswa: 'بسوه',
            beswasa: 'بسواسه',
            hectare: 'هکتار',
          };

          const val = parseFloat(toEnglishDigits(areaAmount)) || 0;
          const lenM = parseFloat(toEnglishDigits(landLengthM)) || 0;
          const widM = parseFloat(toEnglishDigits(landWidthM)) || 0;
          const totalSqm =
            areaMode === 'unit'
              ? val * unitToSqm[areaFromUnit]
              : lenM * widM;
          const converted = totalSqm / unitToSqm[areaToUnit];
          const totalBeswa = totalSqm / 100;
          const pricePerBeswa =
            parseFloat(toEnglishDigits(pricePerBeswaAFN)) || 0;
          const totalLandValueAFN = Math.round(totalBeswa * pricePerBeswa);

          return (
            <div className="space-y-3.5">
              {/* 2-Tab Mode Switcher (`تبدیل واحد مساحت` | `محاسبه از روی طول × عرض`) */}
              <div className="grid grid-cols-2 gap-1.5 p-1.5 rounded-[20px] bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08]">
                <button
                  type="button"
                  onClick={() => setAreaMode('unit')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold transition-all ${
                    areaMode === 'unit'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53] dark:text-[#9CA3AF]'
                  }`}
                >
                  تبدیل واحد (جریب و بسوه)
                </button>
                <button
                  type="button"
                  onClick={() => setAreaMode('dimensions')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold transition-all ${
                    areaMode === 'dimensions'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53] dark:text-[#9CA3AF]'
                  }`}
                >
                  طول × عرض زمین (متر)
                </button>
              </div>

              {areaMode === 'unit' ? (
                /* Main Converter Card (`مقدار را وارد کنید` + `از / به` — Image 6) */
                <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                  <div className="flex items-center justify-between pb-3.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                    <span className="text-xs font-extrabold text-[#505A53]">
                      مقدار را وارد کنید
                    </span>
                    <input
                      type="text"
                      inputMode="decimal"
                      dir="ltr"
                      aria-label="مقدار مساحت"
                      value={areaAmount}
                      onChange={(e) =>
                        setAreaAmount(
                          toEnglishDigits(e.target.value)
                            .replace(/[^0-9.]/g, '')
                            .slice(0, 8)
                        )
                      }
                      placeholder="0.00"
                      className="w-36 bg-transparent text-[24px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>

                  <div className="grid grid-cols-[1fr_auto_1fr] gap-2.5 items-end">
                    <div>
                      <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                        از
                      </div>
                      <select
                        aria-label="واحد مساحت مبدا"
                        value={areaFromUnit}
                        onChange={(e) =>
                          setAreaFromUnit(e.target.value as typeof areaFromUnit)
                        }
                        className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                      >
                        <option value="sqm">متر مربع</option>
                        <option value="jerib">جریب (۲,۰۰۰ متر)</option>
                        <option value="beswa">بسوه (۱۰۰ متر)</option>
                        <option value="beswasa">بسواسه (۵ متر)</option>
                        <option value="hectare">هکتار (۵ جریب)</option>
                      </select>
                    </div>

                    <button
                      type="button"
                      onClick={() => {
                        const prev = areaFromUnit;
                        setAreaFromUnit(areaToUnit);
                        setAreaToUnit(prev);
                      }}
                      aria-label="جابجایی واحدهای مساحت"
                      className="w-10 h-11 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-90 transition-transform"
                    >
                      <ArrowDownUp className="w-4 h-4" />
                    </button>

                    <div>
                      <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                        به
                      </div>
                      <select
                        aria-label="واحد مساحت مقصد"
                        value={areaToUnit}
                        onChange={(e) =>
                          setAreaToUnit(e.target.value as typeof areaToUnit)
                        }
                        className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                      >
                        <option value="jerib">جریب</option>
                        <option value="sqm">متر مربع</option>
                        <option value="beswa">بسوه</option>
                        <option value="beswasa">بسواسه</option>
                        <option value="hectare">هکتار</option>
                      </select>
                    </div>
                  </div>
                </div>
              ) : (
                /* Length x Width Dimensions Input Card */
                <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] grid grid-cols-2 gap-3">
                  <div className="p-3.5 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-center">
                    <div className="text-[11px] font-bold text-[#505A53] mb-1">
                      طول زمین (به متر)
                    </div>
                    <input
                      type="text"
                      inputMode="decimal"
                      dir="ltr"
                      value={landLengthM}
                      onChange={(e) =>
                        setLandLengthM(
                          toEnglishDigits(e.target.value)
                            .replace(/[^0-9.]/g, '')
                            .slice(0, 6)
                        )
                      }
                      className="w-full bg-transparent text-[22px] font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>
                  <div className="p-3.5 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-center">
                    <div className="text-[11px] font-bold text-[#505A53] mb-1">
                      عرض زمین (به متر)
                    </div>
                    <input
                      type="text"
                      inputMode="decimal"
                      dir="ltr"
                      value={landWidthM}
                      onChange={(e) =>
                        setLandWidthM(
                          toEnglishDigits(e.target.value)
                            .replace(/[^0-9.]/g, '')
                            .slice(0, 6)
                        )
                      }
                      className="w-full bg-transparent text-[22px] font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>
                </div>
              )}

              {/* Primary Result + Full Breakdown & Land Price Estimator Card */}
              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                <div className="flex items-center justify-between pb-3 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-extrabold text-[#505A53]">
                    نتیجه تبدیل به {unitNamesFa[areaToUnit]}
                  </span>
                  <span className="text-[22px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]">
                    {toPersianDigits(
                      converted.toLocaleString('en-US', {
                        maximumFractionDigits: 3,
                      })
                    )}{' '}
                    {unitNamesFa[areaToUnit]}
                  </span>
                </div>

                {[
                  { label: 'معادل به متر مربع', val: `${formatAFN(Math.round(totalSqm))} متر مربع` },
                  { label: 'معادل به جریب رسمی', val: `${toPersianDigits((totalSqm / 2000).toFixed(2))} جریب` },
                  { label: 'معادل به بسوه', val: `${toPersianDigits(totalBeswa.toFixed(2))} بسوه` },
                  { label: 'معادل به بسواسه', val: `${toPersianDigits(Math.round(totalSqm / 5))} بسواسه` },
                ].map((r) => (
                  <div
                    key={r.label}
                    className="flex items-center justify-between text-xs"
                  >
                    <span className="font-semibold text-[#505A53] dark:text-[#9CA3AF]">
                      {r.label}
                    </span>
                    <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {r.val}
                    </span>
                  </div>
                ))}

                {/* Optional Land Price Valuation Row */}
                <div className="pt-3 border-t border-black/[0.05] dark:border-white/[0.06] space-y-2.5">
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      قیمت فی بسوه زمین (افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      aria-label="قیمت فی بسوه"
                      value={pricePerBeswaAFN}
                      onChange={(e) =>
                        setPricePerBeswaAFN(
                          toEnglishDigits(e.target.value).replace(/\D/g, '').slice(0, 9)
                        )
                      }
                      className="w-28 h-9 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black font-mono-tabular text-center"
                    />
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-black text-[#111512] dark:text-[#F3F5F2]">
                      ارزش کل این زمین
                    </span>
                    <span className="text-base font-black font-mono-tabular text-[#10B981]">
                      {formatAFN(totalLandValueAFN)} افغانی
                    </span>
                  </div>
                </div>

                <CopyCalculationButton
                  summaryText={`مساحت زمین: ${formatAFN(Math.round(totalSqm))} متر مربع (${toPersianDigits((totalSqm / 2000).toFixed(2))} جریب / ${toPersianDigits(totalBeswa.toFixed(1))} بسوه) | ارزش کل: ${formatAFN(totalLandValueAFN)} افغانی`}
                  labelFa="کپی مشخصات و ارزش زمین"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای واحدهای مساحت زمین و قباله در افغانستان"
                items={[
                  'هر ۱ جریب رسمی در افغانستان دقیقاً برابر با ۲۰ بسوه یا ۲,۰۰۰ متر مربع است (زمینی به ابعاد ۴۰ در ۵۰ متر).',
                  'هر ۱ بسوه برابر با ۲۰ بسواسه یا ۱۰۰ متر مربع است (یک نمره زمین رهایشی در کابل و ولایات معمولاً ۳ تا ۵ بسوه می‌باشد).',
                  'هر ۱ بسواسه برابر با ۵ متر مربع و هر ۱ هکتار دقیقاً برابر با ۵ جریب (۱۰,۰۰۰ متر مربع) است.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 6. WEIGHT & COMMODITY PRICE (`تبدیل وزن — سیر کابلی و نرخ بار`)    */}
      {/* =================================================================== */}
      {activeTool === 'afghan_weight' &&
        (() => {
          const unitToKg: Record<typeof weightFromUnit, number> = {
            seer_kabul: 7.066,
            kg: 1,
            charak: 1.7665,
            paw: 0.4416,
            man_herat: 4.0,
            kharwar: 565.28,
          };
          const unitLabelFa: Record<typeof weightFromUnit, string> = {
            seer_kabul: 'سیر کابلی (۷ کیلو)',
            kg: 'کیلوگرام',
            charak: 'چارک (۱.۷۶ کیلو)',
            paw: 'پاو (۴۴۱ گرام)',
            man_herat: 'من هرات (۴ کیلو)',
            kharwar: 'خروار (۸۰ سیر)',
          };

          const val = parseFloat(toEnglishDigits(weightAmount)) || 0;
          const totalKg = val * unitToKg[weightFromUnit];
          const converted = totalKg / unitToKg[weightToUnit];
          const totalSeer = totalKg / 7.066;
          const seerPrice = parseFloat(toEnglishDigits(pricePerSeerAFN)) || 0;
          const totalCommodityPriceAFN = Math.round(totalSeer * seerPrice);

          return (
            <div className="space-y-3.5">
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                <div className="flex items-center justify-between pb-3.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-extrabold text-[#505A53]">
                    مقدار وزن را وارد کنید
                  </span>
                  <input
                    type="text"
                    inputMode="decimal"
                    dir="ltr"
                    aria-label="مقدار وزن"
                    value={weightAmount}
                    onChange={(e) =>
                      setWeightAmount(
                        toEnglishDigits(e.target.value)
                          .replace(/[^0-9.]/g, '')
                          .slice(0, 7)
                      )
                    }
                    className="w-36 bg-transparent text-[24px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                  />
                </div>

                <div className="grid grid-cols-[1fr_auto_1fr] gap-2.5 items-end">
                  <div>
                    <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                      از
                    </div>
                    <select
                      aria-label="واحد وزن مبدا"
                      value={weightFromUnit}
                      onChange={(e) =>
                        setWeightFromUnit(e.target.value as typeof weightFromUnit)
                      }
                      className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    >
                      {Object.entries(unitLabelFa).map(([k, v]) => (
                        <option key={k} value={k}>
                          {v}
                        </option>
                      ))}
                    </select>
                  </div>

                  <button
                    type="button"
                    onClick={() => {
                      const prev = weightFromUnit;
                      setWeightFromUnit(weightToUnit);
                      setWeightToUnit(prev);
                    }}
                    className="w-10 h-11 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]"
                  >
                    <ArrowDownUp className="w-4 h-4" />
                  </button>

                  <div>
                    <div className="text-[11px] font-extrabold text-[#111512] dark:text-[#F3F5F2] mb-1.5">
                      به
                    </div>
                    <select
                      aria-label="واحد وزن مقصد"
                      value={weightToUnit}
                      onChange={(e) =>
                        setWeightToUnit(e.target.value as typeof weightToUnit)
                      }
                      className="w-full h-11 px-3 rounded-[14px] bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    >
                      {Object.entries(unitLabelFa).map(([k, v]) => (
                        <option key={k} value={k}>
                          {v}
                        </option>
                      ))}
                    </select>
                  </div>
                </div>
              </div>

              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                <div className="flex items-center justify-between pb-3 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-extrabold text-[#505A53]">
                    نتیجه تبدیل وزن
                  </span>
                  <span className="text-[22px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]">
                    {toPersianDigits(converted.toFixed(2))}{' '}
                    {unitLabelFa[weightToUnit]}
                  </span>
                </div>

                {[
                  { label: 'معادل به کیلوگرام', val: `${toPersianDigits(totalKg.toFixed(2))} کیلوگرام` },
                  { label: 'معادل به سیر کابلی', val: `${toPersianDigits(totalSeer.toFixed(2))} سیر` },
                  { label: 'معادل به چارک', val: `${toPersianDigits((totalKg / 1.7665).toFixed(2))} چارک` },
                  { label: 'معادل به پاو', val: `${toPersianDigits((totalKg / 0.4416).toFixed(1))} پاو` },
                ].map((r) => (
                  <div
                    key={r.label}
                    className="flex items-center justify-between text-xs"
                  >
                    <span className="font-semibold text-[#505A53] dark:text-[#9CA3AF]">
                      {r.label}
                    </span>
                    <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {r.val}
                    </span>
                  </div>
                ))}

                {/* Commodity Price Calculator Row (`محاسبه قیمت آرد، برنج، گندم یا چوب`) */}
                <div className="pt-3 border-t border-black/[0.05] dark:border-white/[0.06] space-y-2.5">
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      قیمت فی سیر کابلی جنس (افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      aria-label="قیمت فی سیر"
                      value={pricePerSeerAFN}
                      onChange={(e) =>
                        setPricePerSeerAFN(
                          toEnglishDigits(e.target.value).replace(/\D/g, '').slice(0, 7)
                        )
                      }
                      className="w-28 h-9 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black font-mono-tabular text-center"
                    />
                  </div>
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-black text-[#111512] dark:text-[#F3F5F2]">
                      قیمت کل این مقدار بار
                    </span>
                    <span className="text-base font-black font-mono-tabular text-[#10B981]">
                      {formatAFN(totalCommodityPriceAFN)} افغانی
                    </span>
                  </div>
                </div>

                <CopyCalculationButton
                  summaryText={`وزن کل: ${toPersianDigits(totalKg.toFixed(2))} کیلوگرام (${toPersianDigits(totalSeer.toFixed(2))} سیر کابلی) | قیمت کل: ${formatAFN(totalCommodityPriceAFN)} افغانی`}
                  labelFa="کپی وزن و قیمت کل بار"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای واحدهای وزن در بازارهای افغانستان"
                items={[
                  'در کابل و اکثر ولایات، هر ۱ سیر کابلی برابر با ۴ چارک یا ۱۶ پاو (دقیقاً ۷.۰۶۶ کیلوگرام و در عرف بازار ۷ کیلوگرام) است.',
                  'در خرید و فروش آرد، گندم، برنج و چوب سوخت، هر ۸۰ سیر کابلی برابر با ۱ خروار (حدود ۵۶۵ کیلوگرام) محاسبه می‌شود.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 7. GOLD & TOLA CALCULATOR (`محاسبه طلا و توله بازار کابل`)         */}
      {/* =================================================================== */}
      {activeTool === 'gold_jewelry' &&
        (() => {
          const unitGrams = { tola: 11.664, gram: 1, mithqal: 4.608 };
          const pricePerGramAFN = { 21: 5120, 24: 5850, 18: 4390 };
          const qty = parseFloat(toEnglishDigits(goldQty)) || 0;
          const makingFee =
            goldTradeMode === 'buy_new'
              ? parseFloat(toEnglishDigits(goldMakingFeePerGram)) || 0
              : 0;
          const totalGrams = qty * unitGrams[goldUnit];
          const pure24KGrams = (totalGrams * goldKarat) / 24;
          const rawGoldAFN = Math.round(totalGrams * pricePerGramAFN[goldKarat]);
          const totalMakingAFN = Math.round(totalGrams * makingFee);
          const finalJewelryAFN = rawGoldAFN + totalMakingAFN;
          const usdEquiv = finalJewelryAFN / 66.2;

          return (
            <div className="space-y-3.5">
              {/* Buy New vs Sell Scrap Switcher */}
              <div className="grid grid-cols-2 gap-1.5 p-1.5 rounded-[20px] bg-white dark:bg-[#141816] border border-black/[0.05]">
                <button
                  type="button"
                  onClick={() => setGoldTradeMode('buy_new')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold ${
                    goldTradeMode === 'buy_new'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53]'
                  }`}
                >
                  خرید زیورات نو (با مزد)
                </button>
                <button
                  type="button"
                  onClick={() => setGoldTradeMode('sell_scrap')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold ${
                    goldTradeMode === 'sell_scrap'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53]'
                  }`}
                >
                  فروش طلای شکسته (بدون مزد)
                </button>
              </div>

              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                {/* Karat Tabs */}
                <div className="grid grid-cols-3 gap-1.5">
                  {([21, 24, 18] as const).map((k) => (
                    <button
                      key={k}
                      type="button"
                      onClick={() => setGoldKarat(k)}
                      className={`h-10 rounded-xl text-xs font-extrabold transition-all ${
                        goldKarat === k
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      عیار {toPersianDigits(k)} {k === 21 ? '(کابل)' : ''}
                    </button>
                  ))}
                </div>

                {/* Unit & Weight Row */}
                <div className="grid grid-cols-2 gap-2.5">
                  <div>
                    <div className="text-[11px] font-bold text-[#505A53] mb-1">
                      واحد وزن طلا
                    </div>
                    <select
                      aria-label="واحد وزن طلا"
                      value={goldUnit}
                      onChange={(e) =>
                        setGoldUnit(e.target.value as typeof goldUnit)
                      }
                      className="w-full h-11 px-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    >
                      <option value="tola">توله (۱۱.۶۶۴ گرام)</option>
                      <option value="gram">گرام</option>
                      <option value="mithqal">مثقال (۴.۶۰۸ گرام)</option>
                    </select>
                  </div>

                  <div>
                    <div className="text-[11px] font-bold text-[#505A53] mb-1">
                      مقدار وزن
                    </div>
                    <input
                      type="text"
                      inputMode="decimal"
                      dir="ltr"
                      aria-label="مقدار وزن طلا"
                      value={goldQty}
                      onChange={(e) =>
                        setGoldQty(
                          toEnglishDigits(e.target.value)
                            .replace(/[^0-9.]/g, '')
                            .slice(0, 6)
                        )
                      }
                      className="w-full h-11 px-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>
                </div>

                {/* Workmanship Fee Row */}
                {goldTradeMode === 'buy_new' && (
                  <div className="flex items-center justify-between pt-2 border-t border-black/[0.05] dark:border-white/[0.06]">
                    <span className="text-xs font-bold text-[#505A53]">
                      مزد ساخت زرگر (فی گرام به افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      aria-label="مزد ساخت فی گرام"
                      value={goldMakingFeePerGram}
                      onChange={(e) =>
                        setGoldMakingFeePerGram(
                          toEnglishDigits(e.target.value)
                            .replace(/\D/g, '')
                            .slice(0, 5)
                        )
                      }
                      className="w-24 h-9 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black font-mono-tabular text-center text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>
                )}
              </div>

              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                <div className="flex items-center justify-between pb-2.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-bold text-[#505A53]">
                    وزن کل (و معادل طلای خالص ۲۴ عیار)
                  </span>
                  <span className="text-xs font-black font-mono-tabular">
                    {toPersianDigits(totalGrams.toFixed(2))} گرام (
                    {toPersianDigits(pure24KGrams.toFixed(2))} گرام خالص)
                  </span>
                </div>
                <div className="flex items-center justify-between pb-2.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                  <span className="text-xs font-bold text-[#505A53]">
                    ارزش طلای خام (بدون مزد)
                  </span>
                  <span className="text-sm font-black font-mono-tabular">
                    {formatAFN(rawGoldAFN)} افغانی
                  </span>
                </div>
                {goldTradeMode === 'buy_new' && (
                  <div className="flex items-center justify-between pb-2.5 border-b border-black/[0.05] dark:border-white/[0.06]">
                    <span className="text-xs font-bold text-[#505A53]">
                      مجموع مزد ساخت زرگر
                    </span>
                    <span className="text-sm font-black font-mono-tabular text-[#F59E0B]">
                      +{formatAFN(totalMakingAFN)} افغانی
                    </span>
                  </div>
                )}
                <div className="flex items-center justify-between pt-1">
                  <div>
                    <div className="text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      {goldTradeMode === 'buy_new'
                        ? 'قیمت نهایی خرید زیورات'
                        : 'ارزش نقدی فروش طلا'}
                    </div>
                    <div
                      dir="ltr"
                      className="text-[11px] font-bold font-mono-tabular text-[#10B981]"
                    >
                      ≈ ${usdEquiv.toFixed(2)} USD
                    </div>
                  </div>
                  <span className="text-[20px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]">
                    {formatAFN(finalJewelryAFN)} افغانی
                  </span>
                </div>

                <CopyCalculationButton
                  summaryText={`طلا عیار ${toPersianDigits(goldKarat)}: ${toPersianDigits(totalGrams.toFixed(2))} گرام | قیمت کل: ${formatAFN(finalJewelryAFN)} افغانی (معادل $${usdEquiv.toFixed(2)})`}
                  labelFa="کپی فاکتور محاسبه طلا"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای خرید و فروش طلا در بازار زرگری کابل"
                items={[
                  'هر ۱ توله طلا در بازارهای زرگری کابل و هرات برابر با ۱۱.۶۶۴ گرام است و طلای مروج زیورات در افغانستان عیار ۲۱ (طلای سینگاپوری و عربی) می‌باشد.',
                  'هنگام خرید زیورات، مزد ساخت به قیمت طلای خام اضافه می‌شود اما هنگام فروش دوباره، زرگر تنها ارزش طلای خام را محاسبه می‌کند.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 8. BRESHNA ELECTRICITY ESTIMATOR (`محاسبه صرفیه برق برشنا`)        */}
      {/* =================================================================== */}
      {activeTool === 'breshna_estimator' &&
        (() => {
          const prevM = parseFloat(toEnglishDigits(breshnaPrevReading)) || 0;
          const currM = parseFloat(toEnglishDigits(breshnaCurrReading)) || 0;
          const kwh =
            breshnaInputMode === 'kwh'
              ? parseFloat(toEnglishDigits(breshnaKwh)) || 0
              : Math.max(0, currM - prevM);

          const tier1Kwh = Math.min(200, kwh);
          const tier2Kwh = Math.max(0, Math.min(200, kwh - 200));
          const tier3Kwh = Math.max(0, Math.min(300, kwh - 400));
          const tier4Kwh = Math.max(0, kwh - 700);

          const energyAFN =
            breshnaType === 'commercial'
              ? Math.round(kwh * 12.5)
              : Math.round(
                  tier1Kwh * 2.5 +
                    tier2Kwh * 3.75 +
                    tier3Kwh * 6.5 +
                    tier4Kwh * 10.0
                );
          const meterServiceFee = 100;
          const totalBillAFN = energyAFN + meterServiceFee;

          return (
            <div className="space-y-3.5">
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-4">
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={() => setBreshnaType('residential')}
                    className={`h-10 rounded-xl text-xs font-extrabold ${
                      breshnaType === 'residential'
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    مسکونی (خانگی)
                  </button>
                  <button
                    type="button"
                    onClick={() => setBreshnaType('commercial')}
                    className={`h-10 rounded-xl text-xs font-extrabold ${
                      breshnaType === 'commercial'
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    تجارتی (دکان و دفتر)
                  </button>
                </div>

                {/* Input Mode Toggle: Direct kWh vs Meter Readings */}
                <div className="grid grid-cols-2 gap-1.5 p-1 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F]">
                  <button
                    type="button"
                    onClick={() => setBreshnaInputMode('kwh')}
                    className={`h-8 rounded-lg text-[11px] font-extrabold ${
                      breshnaInputMode === 'kwh'
                        ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                        : 'text-[#505A53]'
                    }`}
                  >
                    ورود مستقیم کیلووات
                  </button>
                  <button
                    type="button"
                    onClick={() => setBreshnaInputMode('meter')}
                    className={`h-8 rounded-lg text-[11px] font-extrabold ${
                      breshnaInputMode === 'meter'
                        ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                        : 'text-[#505A53]'
                    }`}
                  >
                    از روی ارقام میتر برق
                  </button>
                </div>

                {breshnaInputMode === 'kwh' ? (
                  <div className="flex items-center justify-between py-2 border-b border-black/[0.05] dark:border-white/[0.06]">
                    <span className="text-xs font-bold text-[#505A53]">
                      مقدار مصرف دوره دوماهه (کیلووات ساعت)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      aria-label="مصرف برق به کیلووات"
                      value={breshnaKwh}
                      onChange={(e) =>
                        setBreshnaKwh(
                          toEnglishDigits(e.target.value)
                            .replace(/\D/g, '')
                            .slice(0, 5)
                        )
                      }
                      className="w-28 bg-transparent text-[22px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                    />
                  </div>
                ) : (
                  <div className="grid grid-cols-2 gap-2.5">
                    <div className="p-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-center">
                      <div className="text-[10.5px] font-bold text-[#505A53]">
                        رقم قبلی میتر
                      </div>
                      <input
                        type="text"
                        inputMode="numeric"
                        dir="ltr"
                        value={breshnaPrevReading}
                        onChange={(e) =>
                          setBreshnaPrevReading(
                            toEnglishDigits(e.target.value)
                              .replace(/\D/g, '')
                              .slice(0, 7)
                          )
                        }
                        className="w-full mt-1 bg-transparent text-lg font-black font-mono-tabular text-center"
                      />
                    </div>
                    <div className="p-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-center">
                      <div className="text-[10.5px] font-bold text-[#505A53]">
                        رقم فعلی میتر
                      </div>
                      <input
                        type="text"
                        inputMode="numeric"
                        dir="ltr"
                        value={breshnaCurrReading}
                        onChange={(e) =>
                          setBreshnaCurrReading(
                            toEnglishDigits(e.target.value)
                              .replace(/\D/g, '')
                              .slice(0, 7)
                          )
                        }
                        className="w-full mt-1 bg-transparent text-lg font-black font-mono-tabular text-center"
                      />
                    </div>
                  </div>
                )}
              </div>

              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                <div className="flex items-center justify-between text-xs">
                  <span className="text-[#505A53] font-bold">مقدار مصرف دوره</span>
                  <span className="font-extrabold">
                    {toPersianDigits(kwh)} کیلووات ساعت
                  </span>
                </div>

                {breshnaType === 'residential' && (
                  <div className="p-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] space-y-1.5 text-[11px]">
                    <div className="flex justify-between">
                      <span className="text-[#505A53]">
                        پله ۱ (تا ۲۰۰ کیلووات × ۲.۵ ؋)
                      </span>
                      <span className="font-bold">
                        {formatAFN(Math.round(tier1Kwh * 2.5))} ؋
                      </span>
                    </div>
                    {tier2Kwh > 0 && (
                      <div className="flex justify-between">
                        <span className="text-[#505A53]">
                          پله ۲ (۲۰۱ تا ۴۰۰ کیلووات × ۳.۷۵ ؋)
                        </span>
                        <span className="font-bold">
                          {formatAFN(Math.round(tier2Kwh * 3.75))} ؋
                        </span>
                      </div>
                    )}
                    {tier3Kwh > 0 && (
                      <div className="flex justify-between">
                        <span className="text-[#505A53]">
                          پله ۳ (۴۰۱ تا ۷۰۰ کیلووات × ۶.۵ ؋)
                        </span>
                        <span className="font-bold">
                          {formatAFN(Math.round(tier3Kwh * 6.5))} ؋
                        </span>
                      </div>
                    )}
                    {tier4Kwh > 0 && (
                      <div className="flex justify-between">
                        <span className="text-[#F43F5E]">
                          پله ۴ (بالای ۷۰۰ کیلووات × ۱۰ ؋)
                        </span>
                        <span className="font-bold text-[#F43F5E]">
                          {formatAFN(Math.round(tier4Kwh * 10))} ؋
                        </span>
                      </div>
                    )}
                  </div>
                )}

                <div className="flex items-center justify-between text-xs">
                  <span className="text-[#505A53] font-bold">حق‌الخدمت میتر و مالیه</span>
                  <span className="font-extrabold">۱۰۰ افغانی</span>
                </div>
                <div className="pt-3 border-t border-black/[0.05] dark:border-white/[0.06] flex items-center justify-between">
                  <span className="text-sm font-black">مبلغ قابل پرداخت بِل برشنا</span>
                  <span className="text-[22px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]">
                    {formatAFN(totalBillAFN)} افغانی
                  </span>
                </div>

                <CopyCalculationButton
                  summaryText={`مصرف برق برشنا: ${toPersianDigits(kwh)} کیلووات | مبلغ قابل پرداخت: ${formatAFN(totalBillAFN)} افغانی`}
                  labelFa="کپی محاسبه بِل برق برشنا"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای تعرفه پلکانی شرکت برشنا (DABS)"
                items={[
                  'تعرفه برق رهایشی در دوره دوماهه به صورت پلکانی محاسبه می‌شود: ۰ تا ۲۰۰ کیلووات (۲.۵ افغانی)، ۲۰۱ تا ۴۰۰ کیلووات (۳.۷۵ افغانی)، ۴۰۱ تا ۷۰۰ کیلووات (۶.۵ افغانی) و مازاد بر ۷۰۰ کیلووات (۱۰ افغانی).',
                  'نگه داشتن مصرف دوماهه زیر ۴۰۰ کیلووات باعث صرفه‌جویی چشمگیر در بِل برق منزل شما می‌شود.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 9. SOLAR & BATTERY PLANNER (`مهندسی سولر و بطری خانه`)             */}
      {/* =================================================================== */}
      {activeTool === 'solar_planner' &&
        (() => {
          const totalWatts =
            solarLights * 15 +
            solarFans * 65 +
            (solarTv ? 110 : 0) +
            (solarFridge ? 220 : 0);
          const dailyWh = totalWatts * solarBackupHours;
          const panelCount = Math.max(
            1,
            Math.ceil((dailyWh * 1.3) / (solarPanelType * 5))
          );
          const batteryAh12V = Math.max(
            100,
            Math.ceil(dailyWh / (12 * 0.7) / 50) * 50
          );
          const controllerAmps = Math.max(
            20,
            Math.ceil(((panelCount * solarPanelType) / 12) * 1.25 / 10) * 10
          );
          const inverterWatts = Math.max(
            1000,
            Math.ceil((totalWatts * 1.5) / 500) * 500
          );

          return (
            <div className="space-y-3.5">
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3.5">
                {/* Panel Size Selector (250W vs 550W) */}
                <div className="grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={() => setSolarPanelType(250)}
                    className={`h-9.5 rounded-xl text-xs font-extrabold ${
                      solarPanelType === 250
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    سولر ۲۵۰ وات (معمولی)
                  </button>
                  <button
                    type="button"
                    onClick={() => setSolarPanelType(550)}
                    className={`h-9.5 rounded-xl text-xs font-extrabold ${
                      solarPanelType === 550
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    سولر ۵۵۰ وات (کلان)
                  </button>
                </div>

                <div className="flex items-center justify-between">
                  <span className="text-xs font-extrabold">
                    تعداد گروپ روشنایی LED (۱۵ وات)
                  </span>
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => setSolarLights((v) => Math.max(1, v - 1))}
                      className="w-8 h-8 rounded-lg bg-[#ECEEEB] dark:bg-[#1C221F] font-black"
                    >
                      -
                    </button>
                    <span className="w-6 text-center font-black font-mono-tabular text-sm">
                      {toPersianDigits(solarLights)}
                    </span>
                    <button
                      type="button"
                      onClick={() => setSolarLights((v) => Math.min(20, v + 1))}
                      className="w-8 h-8 rounded-lg bg-[#ECEEEB] dark:bg-[#1C221F] font-black"
                    >
                      +
                    </button>
                  </div>
                </div>

                <div className="flex items-center justify-between">
                  <span className="text-xs font-extrabold">
                    تعداد پکه سقفی (۶۵ وات)
                  </span>
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => setSolarFans((v) => Math.max(0, v - 1))}
                      className="w-8 h-8 rounded-lg bg-[#ECEEEB] dark:bg-[#1C221F] font-black"
                    >
                      -
                    </button>
                    <span className="w-6 text-center font-black font-mono-tabular text-sm">
                      {toPersianDigits(solarFans)}
                    </span>
                    <button
                      type="button"
                      onClick={() => setSolarFans((v) => Math.min(10, v + 1))}
                      className="w-8 h-8 rounded-lg bg-[#ECEEEB] dark:bg-[#1C221F] font-black"
                    >
                      +
                    </button>
                  </div>
                </div>

                <div className="flex items-center justify-between">
                  <span className="text-xs font-extrabold">
                    ساعات استفاده در شب (پشتیبانی بطری)
                  </span>
                  <div className="flex items-center gap-1.5">
                    {[4, 6, 8, 12].map((hrs) => (
                      <button
                        key={hrs}
                        type="button"
                        onClick={() => setSolarBackupHours(hrs)}
                        className={`h-8 px-2.5 rounded-lg text-xs font-extrabold ${
                          solarBackupHours === hrs
                            ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                            : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                        }`}
                      >
                        {toPersianDigits(hrs)} ساعت
                      </button>
                    ))}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2 pt-1">
                  <button
                    type="button"
                    onClick={() => setSolarTv((v) => !v)}
                    className={`h-10 rounded-xl text-xs font-extrabold ${
                      solarTv
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    {solarTv ? '✓ تلویزیون و رسیور' : '+ تلویزیون و رسیور'}
                  </button>
                  <button
                    type="button"
                    onClick={() => setSolarFridge((v) => !v)}
                    className={`h-10 rounded-xl text-xs font-extrabold ${
                      solarFridge
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                    }`}
                  >
                    {solarFridge ? '✓ یخچال خانگی' : '+ یخچال خانگی'}
                  </button>
                </div>
              </div>

              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-3">
                {[
                  {
                    label: 'مجموع توان مصرفی لحظه‌ای',
                    val: `${toPersianDigits(totalWatts)} وات (${formatAFN(dailyWh)} وات‌ساعت در شب)`,
                  },
                  {
                    label: `تعداد تخته سولر ${toPersianDigits(solarPanelType)} وات`,
                    val: `${toPersianDigits(panelCount)} تخته`,
                  },
                  {
                    label: 'ظرفیت بطری ۱۲ ولت مورد نیاز',
                    val: `${toPersianDigits(batteryAh12V)} آمپرساعت (Ah)`,
                  },
                  {
                    label: 'کنترولر چارج خورشیدی (MPPT)',
                    val: `${toPersianDigits(controllerAmps)} آمپر`,
                  },
                  {
                    label: 'انورتر (تبدیل‌کننده برق) مناسب',
                    val: `${toPersianDigits(inverterWatts)} وات`,
                  },
                ].map((r) => (
                  <div
                    key={r.label}
                    className="flex items-center justify-between text-xs pb-2 border-b last:border-b-0 border-black/[0.04] dark:border-white/[0.06]"
                  >
                    <span className="font-bold text-[#505A53]">{r.label}</span>
                    <span className="text-sm font-black text-[#215928] dark:text-[#A8E66B]">
                      {r.val}
                    </span>
                  </div>
                ))}

                <CopyCalculationButton
                  summaryText={`سیستم سولر خانگی: ${toPersianDigits(panelCount)} تخته سولر ${toPersianDigits(solarPanelType)} وات | بطری: ${toPersianDigits(batteryAh12V)} آمپر | انورتر: ${toPersianDigits(inverterWatts)} وات`}
                  labelFa="کپی مشخصات سیستم سولر برای خرید"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای نصب سیستم سولر خانگی در افغانستان"
                items={[
                  'در ولایات افغانستان تخته‌های سولر باید رو به جنوب با زاویه ۳۰ تا ۴۵ درجه نصب شوند تا در زمستان و تابستان بیشترین نور را جذب کنند.',
                  'برای افزایش عمر بطری‌های لیتیومی و تیزابی، هرگز بیش از ۷۰٪ ظرفیت بطری را در شب تخلیه نکنید.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 10. PRAYER TIMES & VISUAL QIBLA COMPASS (`اوقات شرعی و قبله‌نما`)  */}
      {/* =================================================================== */}
      {activeTool === 'prayer_qibla' &&
        (() => {
          const schedules = {
            kabul: {
              name: 'کابل',
              qiblaDeg: 250.4,
              qiblaFa: '۲۵۰.۴°',
              times: ['۰۵:۱۸', '۰۶:۴۴', '۱۱:۵۲', '۱۵:۲۴', '۱۷:۰۴', '۱۸:۲۸'],
            },
            herat: {
              name: 'هرات',
              qiblaDeg: 241.8,
              qiblaFa: '۲۴۱.۸°',
              times: ['۰۵:۴۶', '۰۷:۱۱', '۱۲:۲۰', '۱۵:۵۴', '۱۷:۳۳', '۱۸:۵۶'],
            },
            mazar: {
              name: 'مزار شریف',
              qiblaDeg: 246.1,
              qiblaFa: '۲۴۶.۱°',
              times: ['۰۵:۲۷', '۰۶:۵۵', '۱۱:۵۹', '۱۵:۲۷', '۱۷:۰۷', '۱۸:۳۳'],
            },
            kandahar: {
              name: 'قندهار',
              qiblaDeg: 251.9,
              qiblaFa: '۲۵۱.۹°',
              times: ['۰۵:۳۱', '۰۶:۵۴', '۱۲:۰۷', '۱۵:۴۵', '۱۷:۲۴', '۱۸:۴۵'],
            },
            jalalabad: {
              name: 'جلال‌آباد',
              qiblaDeg: 251.6,
              qiblaFa: '۲۵۱.۶°',
              times: ['۰۵:۱۳', '۰۶:۳۹', '۱۱:۴۷', '۱۵:۲۰', '۱۷:۰۰', '۱۸:۲۳'],
            },
            bamyan: {
              name: 'بامیان',
              qiblaDeg: 248.7,
              qiblaFa: '۲۴۸.۷°',
              times: ['۰۵:۲۴', '۰۶:۵۰', '۱۱:۵۸', '۱۵:۳۰', '۱۷:۱۰', '۱۸:۳۴'],
            },
          };
          const cur = schedules[prayerCity];
          const labels = [
            'اذان صبح',
            'طلوع آفتاب',
            'اذان ظهر',
            'نماز عصر (فقه حنفی)',
            'اذان مغرب',
            'اذان عشاء',
          ];

          return (
            <div className="space-y-3.5">
              <div className="grid grid-cols-3 gap-1.5">
                {Object.entries(schedules).map(([id, info]) => (
                  <button
                    key={id}
                    type="button"
                    onClick={() => setPrayerCity(id as typeof prayerCity)}
                    className={`h-9.5 rounded-xl text-xs font-extrabold ${
                      prayerCity === id
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-white dark:bg-[#141816] border border-black/[0.05] text-[#505A53]'
                    }`}
                  >
                    {info.name}
                  </button>
                ))}
              </div>

              {/* Visual SVG Qibla Compass Card */}
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] flex items-center justify-between gap-4">
                <div className="space-y-1">
                  <div className="text-xs font-bold text-[#505A53]">
                    جهت قبله در ولایت {cur.name}
                  </div>
                  <div className="text-[20px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    {cur.qiblaFa} جنوب‌غرب
                  </div>
                  <div className="text-[11px] font-semibold text-[#10B981]">
                    انحراف از شمال حقیقی به سمت مکه مکرمه
                  </div>
                </div>

                {/* SVG Compass Dial with Rotating Qibla Pointer */}
                <div className="w-20 h-20 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] border-2 border-[#215928]/35 dark:border-[#A8E66B]/40 flex items-center justify-center relative shrink-0">
                  <span className="absolute top-1 text-[9px] font-black text-[#505A53]">
                    N
                  </span>
                  <span className="absolute bottom-1 text-[9px] font-bold text-[#505A53]">
                    S
                  </span>
                  <span className="absolute right-1.5 text-[9px] font-bold text-[#505A53]">
                    E
                  </span>
                  <span className="absolute left-1.5 text-[9px] font-bold text-[#505A53]">
                    W
                  </span>
                  <svg
                    viewBox="0 0 64 64"
                    className="w-14 h-14 transition-transform duration-500"
                    style={{ transform: `rotate(${cur.qiblaDeg}deg)` }}
                  >
                    <polygon points="32,8 37,32 27,32" fill="#215928" />
                    <polygon
                      points="32,56 37,32 27,32"
                      fill="#9CA3AF"
                      opacity="0.45"
                    />
                    <circle cx="32" cy="32" r="4" fill="#10B981" />
                  </svg>
                </div>
              </div>

              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] dark:border-white/[0.08] space-y-2.5">
                {labels.map((lbl, idx) => (
                  <div
                    key={lbl}
                    className="p-3 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-between"
                  >
                    <span className="text-xs font-extrabold">{lbl}</span>
                    <span className="text-sm font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]">
                      {cur.times[idx]}
                    </span>
                  </div>
                ))}
              </div>

              <ToolGuideAccordion
                title="راهنمای محاسبه اوقات شرعی به افق ولایات"
                items={[
                  'وقت نماز عصر بر اساس فقه حنفی (زمانی که سایه هر شاخص به دو برابر طول آن برسد) محاسبه شده است.',
                  'برای یافتن جهت دقیق قبله با قطب‌نما، شمال قطب‌نما را روی صفر درجه قرار داده و به اندازه زاویه درج‌شده (حدود ۲۵۰ درجه، سمت جنوب‌غرب) بچرخید.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 11. ZAKAT & USHR (`محاسبه زکات مال و عشر زراعتی`)                  */}
      {/* =================================================================== */}
      {activeTool === 'zakat_ushr' &&
        (() => {
          const nisabAFN = 85 * 5120; // 435,200 AFN (85g of 21K gold)
          const cash = parseFloat(toEnglishDigits(zakatCashAFN)) || 0;
          const goldG = parseFloat(toEnglishDigits(zakatGoldGrams)) || 0;
          const debt = parseFloat(toEnglishDigits(zakatDebtAFN)) || 0;
          const netWealthAFN = Math.max(0, cash + goldG * 5120 - debt);
          const isEligible = netWealthAFN >= nisabAFN;
          const zakatPayable = isEligible ? Math.round(netWealthAFN * 0.025) : 0;

          const harvest = parseFloat(toEnglishDigits(ushrHarvestAFN)) || 0;
          const ushrRate = ushrIrrigated ? 0.05 : 0.1;
          const ushrPayable = Math.round(harvest * ushrRate);

          return (
            <div className="space-y-3.5">
              <div className="grid grid-cols-2 gap-1.5 p-1.5 rounded-[20px] bg-white dark:bg-[#141816] border border-black/[0.05]">
                <button
                  type="button"
                  onClick={() => setZakatTab('wealth')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold ${
                    zakatTab === 'wealth'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53]'
                  }`}
                >
                  زکات مال و طلا (۲.۵٪)
                </button>
                <button
                  type="button"
                  onClick={() => setZakatTab('ushr')}
                  className={`h-9.5 rounded-[14px] text-xs font-extrabold ${
                    zakatTab === 'ushr'
                      ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                      : 'text-[#505A53]'
                  }`}
                >
                  عشر محصولات زراعتی
                </button>
              </div>

              {zakatTab === 'wealth' ? (
                <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] space-y-3.5">
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      پول نقد، اسعار و اموال تجارتی (افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      value={zakatCashAFN}
                      onChange={(e) =>
                        setZakatCashAFN(
                          toEnglishDigits(e.target.value)
                            .replace(/\D/g, '')
                            .slice(0, 9)
                        )
                      }
                      className="w-32 h-10 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center"
                    />
                  </div>

                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      وزن طلای پس‌انداز (به گرام)
                    </span>
                    <input
                      type="text"
                      inputMode="decimal"
                      dir="ltr"
                      value={zakatGoldGrams}
                      onChange={(e) =>
                        setZakatGoldGrams(
                          toEnglishDigits(e.target.value)
                            .replace(/[^0-9.]/g, '')
                            .slice(0, 5)
                        )
                      }
                      className="w-32 h-10 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center"
                    />
                  </div>

                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      کسر قرض‌ها و بدهی‌های فعلی (افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      value={zakatDebtAFN}
                      onChange={(e) =>
                        setZakatDebtAFN(
                          toEnglishDigits(e.target.value)
                            .replace(/\D/g, '')
                            .slice(0, 9)
                        )
                      }
                      className="w-32 h-10 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center"
                    />
                  </div>

                  <div className="pt-3 border-t border-black/[0.05] space-y-2.5">
                    <div className="flex items-center justify-between text-xs">
                      <span className="text-[#505A53]">
                        حد نصاب شرعی (معادل ۸۵ گرام طلا)
                      </span>
                      <span className="font-bold">{formatAFN(nisabAFN)} افغانی</span>
                    </div>
                    <div className="flex items-center justify-between text-xs">
                      <span className="text-[#505A53]">خالص دارایی مشمول زکات</span>
                      <span className="font-extrabold">
                        {formatAFN(netWealthAFN)} افغانی
                      </span>
                    </div>
                    <div className="flex items-center justify-between pt-2">
                      <span className="text-sm font-black">مقدار زکات واجب (۲.۵٪)</span>
                      <span className="text-[20px] font-black font-mono-tabular text-[#10B981]">
                        {isEligible
                          ? `${formatAFN(zakatPayable)} افغانی`
                          : 'کمتر از حد نصاب (معاف)'}
                      </span>
                    </div>

                    <CopyCalculationButton
                      summaryText={`خالص دارایی: ${formatAFN(netWealthAFN)} افغانی | زکات شرعی واجب (۲.۵٪): ${formatAFN(zakatPayable)} افغانی`}
                      labelFa="کپی محاسبه زکات شرعی"
                    />
                  </div>
                </div>
              ) : (
                <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] space-y-3.5">
                  <div className="grid grid-cols-2 gap-2">
                    <button
                      type="button"
                      onClick={() => setUshrIrrigated(false)}
                      className={`h-10 rounded-xl text-xs font-extrabold ${
                        !ushrIrrigated
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      للمی / باران و جوی (۱۰٪)
                    </button>
                    <button
                      type="button"
                      onClick={() => setUshrIrrigated(true)}
                      className={`h-10 rounded-xl text-xs font-extrabold ${
                        ushrIrrigated
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      آبیاری با واترپمپ (۵٪)
                    </button>
                  </div>

                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-[#505A53]">
                      ارزش کل حاصلات زراعتی (افغانی)
                    </span>
                    <input
                      type="text"
                      inputMode="numeric"
                      dir="ltr"
                      value={ushrHarvestAFN}
                      onChange={(e) =>
                        setUshrHarvestAFN(
                          toEnglishDigits(e.target.value)
                            .replace(/\D/g, '')
                            .slice(0, 9)
                        )
                      }
                      className="w-32 h-10 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-sm font-black font-mono-tabular text-center"
                    />
                  </div>

                  <div className="pt-3 border-t border-black/[0.05] flex items-center justify-between">
                    <span className="text-sm font-black">عشر شرعی واجب</span>
                    <span className="text-[20px] font-black font-mono-tabular text-[#10B981]">
                      {formatAFN(ushrPayable)} افغانی
                    </span>
                  </div>
                </div>
              )}

              <ToolGuideAccordion
                title="احکام فقهی زکات مال و عشر حاصلات زراعتی"
                items={[
                  'زکات مال زمانی واجب می‌شود که مجموع پول نقد، طلا و اموال تجارتی پس از کسر بدهی‌ها به حد نصاب (معادل ۸۵ گرام طلا) رسیده و یک سال قمری بر آن گذشته باشد.',
                  'در عشر زراعتی، زمین‌هایی که با آب باران، چشمه یا جوی طبیعی آبیاری می‌شوند یک‌دهم (۱۰٪) و زمین‌هایی که با مصرف تیل و واترپمپ آبیاری می‌شوند نیم‌عشر (۵٪) زکات دارند.',
                ]}
              />
            </div>
          );
        })()}

      {/* =================================================================== */}
      {/* 12. AFGHAN HIGHWAYS (`فاصله، تیل و کرایه شاهراه‌ها`)                */}
      {/* =================================================================== */}
      {activeTool === 'afghan_highways' &&
        (() => {
          const routes = [
            {
              name: 'کابل ↔ مزار شریف (از مسیر سالنگ)',
              km: 425,
              time: '۶.۵ تا ۷ ساعت',
              passStatus: 'تونل سالنگ (ارتفاع ۳,۸۷۸ متر) باز است',
              corollaFare: 1200,
              busFare: 600,
            },
            {
              name: 'کابل ↔ هرات (از مسیر قندهار)',
              km: 1060,
              time: '۱۴ تا ۱۶ ساعت',
              passStatus: 'شاهراه حلقوی آسفالت و تردد عادی است',
              corollaFare: 2800,
              busFare: 1500,
            },
            {
              name: 'کابل ↔ قندهار',
              km: 485,
              time: '۶.۵ تا ۷.۵ ساعت',
              passStatus: 'مسیر غزنی - زابل کاملاً باز است',
              corollaFare: 1300,
              busFare: 700,
            },
            {
              name: 'کابل ↔ جلال‌آباد',
              km: 150,
              time: '۲.۵ تا ۳ ساعت',
              passStatus: 'مسیر کوتل ماهیپر باز و تردد روان است',
              corollaFare: 500,
              busFare: 250,
            },
            {
              name: 'کابل ↔ بامیان',
              km: 180,
              time: '۳.۵ ساعت',
              passStatus: 'مسیر کوتل حاجیگک و شیبر باز است',
              corollaFare: 650,
              busFare: 350,
            },
            {
              name: 'کابل ↔ کندز',
              km: 335,
              time: '۵.۵ ساعت',
              passStatus: 'مسیر بغلان - کندز باز است',
              corollaFare: 1000,
              busFare: 500,
            },
          ];
          const cur = routes[routeIdx] || routes[0];
          const fuelPrice =
            parseFloat(toEnglishDigits(fuelPricePerLiter)) || 64;
          const fuelLiters = Math.round((cur.km / 100) * vehicleConsumption);
          const fuelCostAFN = Math.round(fuelLiters * fuelPrice);

          return (
            <div className="space-y-3.5">
              <div className="rounded-[24px] p-4 bg-white dark:bg-[#141816] border border-black/[0.05] space-y-2">
                {routes.map((r, idx) => (
                  <button
                    key={r.name}
                    type="button"
                    onClick={() => setRouteIdx(idx)}
                    className={`w-full p-3.5 rounded-2xl flex items-center justify-between text-right transition-all ${
                      routeIdx === idx
                        ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2]'
                    }`}
                  >
                    <span className="text-xs font-black">{r.name}</span>
                    <span className="text-xs font-bold font-mono-tabular">
                      {toPersianDigits(r.km)} کیلومتر
                    </span>
                  </button>
                ))}
              </div>

              {/* Vehicle Type & Fuel Price Customizer */}
              <div className="rounded-[24px] p-4.5 bg-white dark:bg-[#141816] border border-black/[0.05] space-y-3">
                <div className="text-xs font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  محاسبه تیل موتر شخصی در این مسیر
                </div>
                <div className="grid grid-cols-3 gap-1.5">
                  {[
                    { label: 'کرولا / سراچه', lPer100: 7.5 },
                    { label: 'هایس / فلانکوچ', lPer100: 11.0 },
                    { label: 'لندکروزر / پرادو', lPer100: 14.0 },
                  ].map((v) => (
                    <button
                      key={v.label}
                      type="button"
                      onClick={() => setVehicleConsumption(v.lPer100)}
                      className={`h-9 rounded-xl text-[11px] font-extrabold ${
                        vehicleConsumption === v.lPer100
                          ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53]'
                      }`}
                    >
                      {v.label}
                    </button>
                  ))}
                </div>

                <div className="flex items-center justify-between pt-1">
                  <span className="text-xs font-bold text-[#505A53]">
                    نرخ فی لیتر تیل پترول / دیزل (افغانی)
                  </span>
                  <input
                    type="text"
                    inputMode="numeric"
                    dir="ltr"
                    value={fuelPricePerLiter}
                    onChange={(e) =>
                      setFuelPricePerLiter(
                        toEnglishDigits(e.target.value).replace(/\D/g, '').slice(0, 4)
                      )
                    }
                    className="w-24 h-9 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-xs font-black font-mono-tabular text-center"
                  />
                </div>
              </div>

              <div className="rounded-[24px] p-5 bg-white dark:bg-[#141816] border border-black/[0.05] space-y-3">
                {[
                  { label: 'فاصله و زمان سفر', val: `${toPersianDigits(cur.km)} کیلومتر (${cur.time})` },
                  { label: 'وضعیت شاهراه و کوتل', val: cur.passStatus },
                  { label: 'کرایه چوکی موتر کرولا / سراچه', val: `${formatAFN(cur.corollaFare)} افغانی` },
                  { label: 'کرایه چوکی بس مسافربری VIP', val: `${formatAFN(cur.busFare)} افغانی` },
                  { label: 'مصرف و هزینه تیل موتر شخصی', val: `${toPersianDigits(fuelLiters)} لیتر (${formatAFN(fuelCostAFN)} افغانی)` },
                ].map((row) => (
                  <div
                    key={row.label}
                    className="flex items-center justify-between text-xs pb-2 border-b last:border-b-0 border-black/[0.04]"
                  >
                    <span className="font-bold text-[#505A53]">{row.label}</span>
                    <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                      {row.val}
                    </span>
                  </div>
                ))}

                <CopyCalculationButton
                  summaryText={`مسیر ${cur.name}: ${toPersianDigits(cur.km)} کیلومتر (${cur.time}) | کرایه کرولا: ${formatAFN(cur.corollaFare)} ؋ | تیل موتر شخصی: ${toPersianDigits(fuelLiters)} لیتر (${formatAFN(fuelCostAFN)} ؋)`}
                  labelFa="کپی اطلاعات مسیر و هزینه سفر"
                />
              </div>

              <ToolGuideAccordion
                title="راهنمای سفر در شاهراه‌های افغانستان"
                items={[
                  'کرایه‌های درج‌شده میانگین نرخ ترمینال‌های مسافربری کابل (پایتخت، دشت برچی، سرای شمالی و هده جلال‌آباد) می‌باشد.',
                  'در فصل زمستان پیش از حرکت در مسیر سالنگ و کوتل حاجیگک حتماً زنجیر چرخ، لباس گرم و تیل اضافی همراه داشته باشید.',
                ]}
              />
            </div>
          );
        })()}
    </div>
  );
};
