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
}