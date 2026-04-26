import 'app_localizations.dart';

class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([super.locale = 'ar']);

  @override String get homeTitle => 'الرئيسية';
  @override String get greeting => 'مرحبا';
  @override String get settings => 'الإعدادات';
  @override String get language => 'اللغة';
  @override String get measurementSystem => 'نظام القياس';
  @override String get pressureUnit => 'وحدة الضغط';
  @override String get update => 'تحديث';
  @override String get cancel => 'إلغاء';
  @override String get addTyre => 'إضافة إطار';
  @override String get save => 'حفظ';

  // Screen labels
  @override String get vehicleId => 'معرف المركبة';
  @override String get currentHours => 'الساعات الحالية';
  @override String get currentKm => '{unit} الحالي';
  @override String get trackingMethod => 'طريقة التتبع';
  @override String get manufacturer => 'الشركة المصنعة';
  @override String get vehicleType => 'النوع';
  @override String get model => 'الطراز';
  @override String get tyreSize => 'حجم الإطار';
  @override String get removalTread => 'عمق مداس الإزالة';
  @override String get vehicleComments => 'تعليقات المركبة';
  @override String get vehicleDiagram => 'مخطط المركبة';
  @override String get recommendedPressure => 'الضغط الموصى به';
  @override String get submit => 'إرسال';
  @override String get createVehicle => 'إنشاء مركبة جديدة';
  @override String get outsideTread => 'عمق المداس الخارجي';
  @override String get insideTread => 'عمق المداس الداخلي';
  @override String get averageTread => 'متوسط المداس';
  @override String get airPressure => 'ضغط الهواء';
  @override String get lastRecordedDate => 'آخر تاريخ مسجل';
  @override String get lastRecordedHours => 'آخر ساعات مسجلة';
  @override String get updateHours => 'تحديث الساعات';
  @override String get lastRecordedKm => 'آخر {unit} مسجل';
  @override String get updateKm => 'تحديث {unit}';
  @override String get vehicleNumber => 'رقم المركبة';
  @override String get editVehicle => 'تعديل المركبة';

  @override String get selectedParentAccountLocation => 'الحساب الرئيسي المحدد والموقع';
  @override String get loadingMasterData => 'جارٍ تحميل البيانات الرئيسية...';
  @override String get creatingVehicle => 'جارٍ إنشاء المركبة...';
  @override String get trackingMethodTitle => 'طريقة التتبع';
  @override String get trackingMethodHours => 'ساعات';
  @override String get trackingMethodDistance => 'مسافة';
  @override String get trackingMethodBoth => 'كلاهما';
  @override String get searchHint => 'بحث...';
  @override String get noDataAvailable => 'لا توجد بيانات متاحة';
  @override String get noTireInstalled => 'لا\nإطار\nمثبت';
  @override String get axleLabel => 'محور';
  @override String get cancelRequestTitle => 'إلغاء الطلب';
  @override String get cancelRequestMessage => 'هل أنت متأكد من الإلغاء؟ ستُفقد البيانات غير المحفوظة.';
  @override String get cancelRequestYes => 'نعم';
  @override String get currentDistance => 'الحالي';
  @override String get enterCurrentDistance => 'أدخل القيمة الحالية';
  @override String get commentsHint => 'اكتب التعليقات هنا. (حد أقصى 200 حرف)';
}