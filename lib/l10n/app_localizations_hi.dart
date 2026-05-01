// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get homeTitle => 'मुखपृष्ठ';

  @override
  String get greeting => 'स्वागत है!';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get language => 'भाषा';

  @override
  String get measurementSystem => 'मापन प्रणाली';

  @override
  String get pressureUnit => 'दबाव इकाई';

  @override
  String get update => 'अपडेट करें';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get addTyre => 'टायर जोड़ें';

  @override
  String get save => 'सेव करें';

  // Screen labels
  @override String get vehicleId => 'वाहन ID';
  @override String get currentHours => 'वर्तमान घंटे';
  @override String get currentKm => 'वर्तमान {unit}';
  @override String get trackingMethod => 'ट्रैकिंग विधि';
  @override String get manufacturer => 'निर्माता';
  @override String get vehicleType => 'प्रकार';
  @override String get model => 'मॉडल';
  @override String get tyreSize => 'टायर का आकार';
  @override String get removalTread => 'निष्कासन ट्रेड';
  @override String get vehicleComments => 'वाहन टिप्पणियाँ';
  @override String get vehicleDiagram => 'वाहन आरेख';
  @override String get recommendedPressure => 'अनुशंसित दबाव';
  @override String get submit => 'जमा करें';
  @override String get createVehicle => 'नया वाहन बनाएं';
  @override String get outsideTread => 'बाहरी ट्रेड गहराई';
  @override String get insideTread => 'आंतरिक ट्रेड गहराई';
  @override String get averageTread => 'औसत ट्रेड';
  @override String get airPressure => 'वायु दाब';
  @override String get lastRecordedDate => 'अंतिम दर्ज तारीख';
  @override String get lastRecordedHours => 'अंतिम दर्ज घंटे';
  @override String get updateHours => 'घंटे अपडेट करें';
  @override String get lastRecordedKm => 'अंतिम दर्ज {unit}';
  @override String get updateKm => '{unit} अपडेट करें';
  @override String get vehicleNumber => 'वाहन संख्या';
  @override String get editVehicle => 'वाहन संपादित करें';

  @override String get selectedParentAccountLocation => 'चुना हुआ पेरेंट अकाउंट और स्थान';
  @override String get loadingMasterData => 'मास्टर डेटा लोड हो रहा है...';
  @override String get creatingVehicle => 'वाहन बन रहा है...';
  @override String get trackingMethodTitle => 'ट्रैकिंग विधि';
  @override String get trackingMethodHours => 'घंटे';
  @override String get trackingMethodDistance => 'दूरी';
  @override String get trackingMethodBoth => 'दोनों';
  @override String get searchHint => 'खोजें...';
  @override String get noDataAvailable => 'कोई डेटा उपलब्ध नहीं';
  @override String get noTireInstalled => 'कोई\nटायर\nनहीं';
  @override String get axleLabel => 'एक्सल';
  @override String get cancelRequestTitle => 'रद्द करें';
  @override String get cancelRequestMessage => 'क्या आप वाकई रद्द करना चाहते हैं? असहेजा डेटा खो जाएगा।';
  @override String get cancelRequestYes => 'हाँ';
  @override String get currentDistance => 'वर्तमान';
  @override String get enterCurrentDistance => 'वर्तमान दर्ज करें';
  @override String get commentsHint => 'यहाँ टिप्पणी लिखें। (अधिकतम 200 अक्षर)';
}