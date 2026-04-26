// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get homeTitle => 'Home';

  @override
  String get greeting => 'Welcome';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get measurementSystem => 'Measurement System';

  @override
  String get pressureUnit => 'Pressure Unit';

  @override
  String get update => 'Update';

  @override
  String get cancel => 'Cancel';

  @override
  String get addTyre => 'Add Tyre';

  @override
  String get save => 'Save';

  // Screen labels
  @override String get vehicleId => 'Vehicle ID';
  @override String get currentHours => 'Current Hours';
  @override String get currentKm => 'Current {unit}';
  @override String get trackingMethod => 'Tracking Method';
  @override String get manufacturer => 'Manufacturer';
  @override String get vehicleType => 'Type';
  @override String get model => 'Model';
  @override String get tyreSize => 'Tyre Size';
  @override String get removalTread => 'Removal Tread';
  @override String get vehicleComments => 'Vehicle Comments';
  @override String get vehicleDiagram => 'Vehicle Diagram';
  @override String get recommendedPressure => 'Recommended Pressure';
  @override String get submit => 'Submit';
  @override String get createVehicle => 'Create New Vehicle';
  @override String get outsideTread => 'Outside Tread Depth';
  @override String get insideTread => 'Inside Tread Depth';
  @override String get averageTread => 'Average Tread';
  @override String get airPressure => 'Air Pressure';
  @override String get lastRecordedDate => 'Last Recorded Date';
  @override String get lastRecordedHours => 'Last Recorded Hours';
  @override String get updateHours => 'Update Hours';
  @override String get lastRecordedKm => 'Last Recorded {unit}';
  @override String get updateKm => 'Update {unit}';
  @override String get vehicleNumber => 'Vehicle Number';
  @override String get editVehicle => 'Edit Vehicle';

  @override String get selectedParentAccountLocation => 'Selected parent account & Location';
  @override String get loadingMasterData => 'Loading master data...';
  @override String get creatingVehicle => 'Creating vehicle...';
  @override String get trackingMethodTitle => 'Tracking Method';
  @override String get trackingMethodHours => 'Hours';
  @override String get trackingMethodDistance => 'Distance';
  @override String get trackingMethodBoth => 'Both';
  @override String get searchHint => 'Search...';
  @override String get noDataAvailable => 'No data available';
  @override String get noTireInstalled => 'No\nTire\nInstalled';
  @override String get axleLabel => 'Axle';
  @override String get cancelRequestTitle => 'Cancel Request';
  @override String get cancelRequestMessage => 'Are you sure you want to cancel? You will\n lose unsaved data.';
  @override String get cancelRequestYes => 'Yes';
  @override String get currentDistance => 'Current';
  @override String get enterCurrentDistance => 'Enter current';
  @override String get commentsHint => 'Comments go here. (Max 200 characters)';
}