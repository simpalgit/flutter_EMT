import 'dart:async';
import 'package:emtrack/l10n/pl.dart';
import 'package:emtrack/l10n/sa.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_language_es.dart';
import 'app_localization_it.dart';
import 'app_localization_pt.dart';
import 'app_localization_ru.dart';
import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'cn.dart';
import 'de.dart';
import 'fr.dart';


abstract class AppLocalizations {
  AppLocalizations(this.localeName);
  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
  _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  // 🔥 ALL LANGUAGES
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('es'),
    Locale('de'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
    Locale('ru'),
    Locale('zh'),
    Locale('ar'),
    Locale('pl'),
  ];

  String get homeTitle;
  String get greeting;
  String get settings;
  String get language;
  String get measurementSystem;
  String get pressureUnit;
  String get update;
  String get cancel;
  String get addTyre;
  String get save;

  // Screen labels
  String get vehicleId;
  String get currentHours;
  String get currentKm;
  String get trackingMethod;
  String get manufacturer;
  String get vehicleType;
  String get model;
  String get tyreSize;
  String get removalTread;
  String get vehicleComments;
  String get vehicleDiagram;
  String get recommendedPressure;
  String get submit;
  String get createVehicle;
  String get outsideTread;
  String get insideTread;
  String get averageTread;
  String get airPressure;
  String get lastRecordedDate;
  String get lastRecordedHours;
  String get updateHours;
  String get lastRecordedKm;
  String get updateKm;
  String get vehicleNumber;
  String get editVehicle;

  // CreateVehicle screen - previously hardcoded strings
  String get selectedParentAccountLocation;
  String get loadingMasterData;
  String get creatingVehicle;
  String get trackingMethodTitle;
  String get trackingMethodHours;
  String get trackingMethodDistance;
  String get trackingMethodBoth;
  String get searchHint;
  String get noDataAvailable;
  String get noTireInstalled;
  String get axleLabel;
  String get cancelRequestTitle;
  String get cancelRequestMessage;
  String get cancelRequestYes;
  String get currentDistance;
  String get enterCurrentDistance;
  String get commentsHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(
        lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => [
    'en','hi','es','de','fr','it','pt','ru','zh','ar','pl'
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  switch (locale.languageCode) {
    case 'en': return AppLocalizationsEn();
    case 'hi': return AppLocalizationsHi();
    case 'es': return AppLocalizationsEs();
    case 'de': return AppLocalizationsDe();
    case 'fr': return AppLocalizationsFr();
    case 'it': return AppLocalizationsIt();
    case 'pt': return AppLocalizationsPt();
    case 'ru': return AppLocalizationsRu();
    case 'zh': return AppLocalizationsZh();
    case 'ar': return AppLocalizationsAr();
    case 'pl': return AppLocalizationsPl();
    default: return AppLocalizationsEn();
  }
}