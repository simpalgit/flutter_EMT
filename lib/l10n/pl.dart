import 'app_localizations.dart';

class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override String get homeTitle => 'Strona główna';
  @override String get greeting => 'Witamy';
  @override String get settings => 'Ustawienia';
  @override String get language => 'Język';
  @override String get measurementSystem => 'System pomiaru';
  @override String get pressureUnit => 'Jednostka ciśnienia';
  @override String get update => 'Aktualizuj';
  @override String get cancel => 'Anuluj';
  @override String get addTyre => 'Dodaj oponę';
  @override String get save => 'Zapisz';

  // Screen labels
  @override String get vehicleId => 'ID Pojazdu';
  @override String get currentHours => 'Aktualne Godziny';
  @override String get currentKm => 'Aktualne {unit}';
  @override String get trackingMethod => 'Metoda Śledzenia';
  @override String get manufacturer => 'Producent';
  @override String get vehicleType => 'Typ';
  @override String get model => 'Model';
  @override String get tyreSize => 'Rozmiar Opony';
  @override String get removalTread => 'Głębokość Bieżnika Wymiany';
  @override String get vehicleComments => 'Komentarze do Pojazdu';
  @override String get vehicleDiagram => 'Schemat Pojazdu';
  @override String get recommendedPressure => 'Zalecane Ciśnienie';
  @override String get submit => 'Prześlij';
  @override String get createVehicle => 'Utwórz Nowy Pojazd';
  @override String get outsideTread => 'Głębokość Zewnętrzna';
  @override String get insideTread => 'Głębokość Wewnętrzna';
  @override String get averageTread => 'Średni Bieżnik';
  @override String get airPressure => 'Ciśnienie Powietrza';
  @override String get lastRecordedDate => 'Ostatnia Data';
  @override String get lastRecordedHours => 'Ostatnie Godziny';
  @override String get updateHours => 'Aktualizuj Godziny';
  @override String get lastRecordedKm => 'Ostatnie {unit}';
  @override String get updateKm => 'Aktualizuj {unit}';
  @override String get vehicleNumber => 'Numer Pojazdu';
  @override String get editVehicle => 'Edytuj Pojazd';
}