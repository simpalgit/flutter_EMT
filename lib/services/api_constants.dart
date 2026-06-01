  class ApiConstants {
    static const String baseUrl =
        "https://emtrackotrapi-staging.azurewebsites.net";

    // ================= AUTH =================
    static const String login = "/Auth/Login";
    static const String logout = "/Auth/LogOut";
    static const String installTire = "/Inspection/InstallTire";

    // UserManagement
    static const String deleteUser = '/UserManagement/DeleteUser';
    static const String getAllUserList = '/api/UserProfile/GetAllUsers';

    static const List<String> languages = [
      'English (US/Canada)', 'English(uk/Australia)',
      'Español', 'Deutsche', 'Italiano', 'français',
      '中文', 'русский', 'português', 'polski', 'Arabic', 'serbian'
    ];

    static const List<String> measurements = [
      'Metric', 'Imperial'
    ];

    static const List<String> pressureUnits = [
      'PSI', 'KPA', 'BAR'
    ];

    // MasterData
    static const String getMasterDataMobile = '/api/MasterData/GetMasterDataMobile';
    static const String getLanguageList = '/api/MasterData/GetLanguageFileContent';

    // ================= TYRE =================
    static const String createTyre = "/api/Tire";
    static const String getTyreById = "/api/Tire/GetById/";
    static const String getTyresByAccount = "/api/Tire/GetTiresByAccount";

    // ================= VEHICLE =================
    static const String createVehicle = "/api/Vehicle/Create";

    static String getVehicleByUser(
        int parentAccountId, {
          int pageNumber = 0,
          int timeStamp = 0,
        }) {
      return "/api/Vehicle/GetVehicleByUser/$parentAccountId/$pageNumber?timeStamp=$timeStamp";
    }

    static String getVehicleByAccount(int parentAccountId) {
      return "/api/ParentAccount/GetDetailsByAccount/$parentAccountId";
    }

    //=================== MASTER DATA GET All COUNTRY==============
    static const String getAllCountryName = "/api/MasterData/GetCountryList";
    // ================= USER =================
    static const String updatePreferences = "/api/UserPreferences/Update";
    // Web portal ke saath match: jab account/location change ho toh yeh call hota hai
    static const String updateLastAccessed = "/UserPreferences/UpdateLastAccessed";
    //================= Master DATA =============
    static const String masterData = "/api/MasterData/GetMasterDataMobile";
    //================= Master DATA =============
    static const String grandParentAccountGetAll =
        "/api/GrandParentAccount/GetAll";

    //=========================User Management==========================
    static const String createUser = "/UserManagement/CreateUser";
    static const String createUserProfile = "/api/UserProfile/CreateUserProfile";
    static const String createUserPreference =
        "/api/UserPreferences/CreateUserPreference";

    static const String assignRole = "/Role/AssignRole";

    // Reset Password
    static const String sendPasswordToken =
        "/UserManagement/SendPasswordResetCode";

    static const String resetPassword = "/UserManagement/PasswordResetWToken";

    // Grant Parent
    static const String createGrandParentAccount =
        "/api/GrandParentAccount/Create";
    static const String updateGrandParentAccount =
        "/api/ParentAccount/UpdateGrandParentAccount";

    // Assign grandparent
    static const String getParentAccountList =
        "/api/ParentAccount/GetAccountList";
    static const String getGrandparentAccountList =
        "/api/GrandParentAccount/GetAll";

    static const getCountryList = "/api/MasterData/GetCountryList/";
    static const getRoleList = "/Role/GetRoles";

    // get All user

    static const getUserProfile = "/api/UserProfile";
  }