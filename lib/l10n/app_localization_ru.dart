import 'app_localizations.dart';

class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([super.locale = 'ru']);

  @override String get homeTitle => 'Главная';
  @override String get greeting => 'Добро пожаловать';
  @override String get settings => 'Настройки';
  @override String get language => 'Язык';
  @override String get measurementSystem => 'Система измерений';
  @override String get pressureUnit => 'Единица давления';
  @override String get update => 'Обновить';
  @override String get cancel => 'Отмена';
  @override String get addTyre => 'Добавить шину';
  @override String get save => 'Сохранить';

  // Screen labels
  @override String get vehicleId => 'ID ТС';
  @override String get currentHours => 'Текущие Часы';
  @override String get currentKm => 'Текущий {unit}';
  @override String get trackingMethod => 'Метод Отслеживания';
  @override String get manufacturer => 'Производитель';
  @override String get vehicleType => 'Тип';
  @override String get model => 'Модель';
  @override String get tyreSize => 'Размер Шины';
  @override String get removalTread => 'Глубина Протектора Замены';
  @override String get vehicleComments => 'Комментарии к ТС';
  @override String get vehicleDiagram => 'Схема ТС';
  @override String get recommendedPressure => 'Рекомендуемое Давление';
  @override String get submit => 'Отправить';
  @override String get createVehicle => 'Создать Новое ТС';
  @override String get outsideTread => 'Внешний Протектор';
  @override String get insideTread => 'Внутренний Протектор';
  @override String get averageTread => 'Средний Протектор';
  @override String get airPressure => 'Давление Воздуха';
  @override String get lastRecordedDate => 'Последняя Дата';
  @override String get lastRecordedHours => 'Последние Часы';
  @override String get updateHours => 'Обновить Часы';
  @override String get lastRecordedKm => 'Последний {unit}';
  @override String get updateKm => 'Обновить {unit}';
  @override String get vehicleNumber => 'Номер ТС';
  @override String get editVehicle => 'Редактировать ТС';
}