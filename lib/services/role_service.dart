/// EMTrack Role Permission Service
/// Role Matrix ke exactly anusar banaya gaya hai.
///
/// Roles:
///   EMTSUADMIN  — EMTrack Admin        (sabse zyada access, For All)
///   EMTADMIN    — Goodyear Admin       (For All, except vehicle/tire/rim admin settings)
///   EMTCADMIN   — Client Admin         (Owned Parent Account scope)
///   EMTUSER     — Client User          (Owned Parent Account scope, no admin)
///   EMTVO       — Client View Only     (sirf View & Inspect, koi Create/Edit/Delete nahi)
///   EMTAUSER    — Super User           (Client Admin jaisa — Owned Parent Account scope)

class RoleService {
  // ─── Role Constants ───────────────────────────────────────────────────────
  static const String emtSuAdmin  = 'EMTSUADMIN'; // EMTrack Admin
  static const String emtAdmin    = 'EMTADMIN';   // Goodyear Admin
  static const String emtCAdmin   = 'EMTCADMIN';  // Client Admin
  static const String emtUser     = 'EMTUSER';    // Client User
  static const String emtVo       = 'EMTVO';      // Client View Only
  static const String emtAUser    = 'EMTAUSER';   // Super User

  // ─── Admin-level roles (can manage users/accounts at system level) ────────
  static const List<String> _adminRoles = [emtSuAdmin, emtAdmin];

  // ─── Roles that can manage within their own Parent Account ───────────────
  static const List<String> _clientAdminRoles = [emtCAdmin, emtAUser];

  // ─── Roles with full CRUD on owned scope ─────────────────────────────────
  static const List<String> _fullCrudRoles = [
    emtSuAdmin, emtAdmin, emtCAdmin, emtUser, emtAUser
  ];

  // ═════════════════════════════════════════════════════════════════════════
  // ROLE CHECKS
  // ═════════════════════════════════════════════════════════════════════════

  /// Check karo ki role valid hai ya nahi
  static bool isValidRole(String role) =>
      [emtSuAdmin, emtAdmin, emtCAdmin, emtUser, emtVo, emtAUser].contains(role);

  /// EMTrack Admin (highest privilege)
  static bool isEmtSuAdmin(String role) => role == emtSuAdmin;

  /// Goodyear Admin
  static bool isEmtAdmin(String role) => role == emtAdmin;

  /// Client Admin
  static bool isClientAdmin(String role) => role == emtCAdmin;

  /// Super User (EMTAUSER)
  static bool isSuperUser(String role) => role == emtAUser;

  /// Client User
  static bool isClientUser(String role) => role == emtUser;

  /// View Only
  static bool isViewOnly(String role) => role == emtVo;

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Roles MODULE ─────────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Kya role create kar sakta hai?
  /// EMTSUADMIN: For All | EMTADMIN, EMTCADMIN: limited | Others: No
  static bool canCreateRole(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  /// Kya role assign kar sakta hai?
  static bool canAssignRole(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  /// Kya role edit kar sakta hai?
  static bool canEditRole(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  /// Kya role delete kar sakta hai?
  static bool canDeleteRole(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  /// Kya User Management section dikhai de?
  static bool canAccessUserManagement(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Parent Account MODULE ────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Kya Parent Account create kar sakta hai?
  /// EMTSUADMIN, EMTADMIN: For All | EMTCADMIN, EMTAUSER: Owned | Others: No
  static bool canCreateParentAccount(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canEditParentAccount(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canAssignParentAccount(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canDeleteParentAccount(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Location MODULE ───────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  static bool canCreateLocation(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canEditLocation(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canAssignLocation(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  static bool canDeleteLocation(String role) =>
      _adminRoles.contains(role) || _clientAdminRoles.contains(role);

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Vehicle (Manufacturer / Type / Axle Config) MODULE ───────────
  // Only EMTSUADMIN has access — others have NO access to vehicle admin settings
  // ═════════════════════════════════════════════════════════════════════════

  static bool canManageVehicleAdminSettings(String role) =>
      role == emtSuAdmin;

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Tire (Manufacturer / Type / Compound / Thread Depth) MODULE ──
  // Only EMTSUADMIN has access — others have NO access to tire admin settings
  // ═════════════════════════════════════════════════════════════════════════

  static bool canManageTireAdminSettings(String role) =>
      role == emtSuAdmin;

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Rim (Manufacturer / Size / Type / Valve) MODULE ──────────────
  // Only EMTSUADMIN has access — others have NO access to rim admin settings
  // ═════════════════════════════════════════════════════════════════════════

  static bool canManageRimAdminSettings(String role) =>
      role == emtSuAdmin;

  // ═════════════════════════════════════════════════════════════════════════
  // ── Admin – Inspection Removal Reason MODULE ──────────────────────────────
  // Only EMTSUADMIN has access
  // ═════════════════════════════════════════════════════════════════════════

  static bool canManageInspectionRemovalReasons(String role) =>
      role == emtSuAdmin;

  // ═════════════════════════════════════════════════════════════════════════
  // ── CREATE MODULE ─────────────────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Kya Tire create kar sakta hai?
  /// EMTSUADMIN, EMTADMIN: For All | EMTCADMIN, EMTUSER, EMTAUSER: Owned | EMTVO: No
  static bool canCreateTire(String role) =>
      _fullCrudRoles.contains(role);

  /// Kya Vehicle create kar sakta hai?
  static bool canCreateVehicle(String role) =>
      _fullCrudRoles.contains(role);

  /// Kya Rim create kar sakta hai?
  static bool canCreateRim(String role) =>
      _fullCrudRoles.contains(role);

  // ═════════════════════════════════════════════════════════════════════════
  // ── MANAGE MODULE ─────────────────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Tire inspect karna
  /// EMTVO: Owned | Others: Owned or All
  static bool canInspectTire(String role) =>
      role != ''; // Sab kar sakte hain (EMTVO bhi, sirf owned scope mein)

  /// Tire view karna
  static bool canViewTire(String role) =>
      role != ''; // Sab dekh sakte hain

  /// Tire edit karna
  /// EMTVO: No | Others: Yes
  static bool canEditTire(String role) =>
      role != emtVo;

  /// Tire clone karna
  static bool canCloneTire(String role) =>
      _fullCrudRoles.contains(role);

  /// Tire transfer karna
  static bool canTransferTire(String role) =>
      _fullCrudRoles.contains(role);

  /// Tire delete karna
  static bool canDeleteTire(String role) =>
      _fullCrudRoles.contains(role);

  /// Vehicle inspect karna
  static bool canInspectVehicle(String role) =>
      role != ''; // Sab kar sakte hain

  /// Vehicle view karna
  static bool canViewVehicle(String role) =>
      role != ''; // Sab dekh sakte hain

  /// Vehicle edit karna
  /// EMTVO: No | Others: Yes
  static bool canEditVehicle(String role) =>
      role != emtVo;

  /// Vehicle clone karna
  static bool canCloneVehicle(String role) =>
      _fullCrudRoles.contains(role);

  /// Vehicle transfer karna
  static bool canTransferVehicle(String role) =>
      _fullCrudRoles.contains(role);

  /// Vehicle delete karna
  static bool canDeleteVehicle(String role) =>
      _fullCrudRoles.contains(role);

  /// Rim view karna
  static bool canViewRim(String role) =>
      role != ''; // Sab dekh sakte hain

  /// Rim edit karna
  static bool canEditRim(String role) =>
      role != emtVo;

  /// Rim delete karna
  static bool canDeleteRim(String role) =>
      _fullCrudRoles.contains(role);

  // ═════════════════════════════════════════════════════════════════════════
  // ── REPORTS MODULE ────────────────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Reports dekhna (Sab dekh sakte hain apne scope mein)
  static bool canViewReports(String role) =>
      role != ''; // Sab

  // ═════════════════════════════════════════════════════════════════════════
  // ── GRANDPARENT / SYSTEM LEVEL ────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Grandparent Account manage karna — sirf EMTSUADMIN
  static bool canManageGrandparentAccount(String role) =>
      role == emtSuAdmin;

  // ═════════════════════════════════════════════════════════════════════════
  // ── ROLE ASSIGNMENT RULES ─────────────────────────────────────────────────
  // Role Matrix ke anusar:
  // - EMTCADMIN sirf Client User / Client View Only assign kar sakta hai
  // - EMTSUADMIN sab roles assign kar sakta hai
  // - EMTADMIN sab roles assign kar sakta hai
  // - EMTAUSER sirf Client User / Client View Only assign kar sakta hai
  // ═════════════════════════════════════════════════════════════════════════

  /// Jo roles ek particular role assign kar sakta hai unki list
  static List<String> assignableRoles(String currentRole) {
    switch (currentRole) {
      case emtSuAdmin:
        return [emtAdmin, emtCAdmin, emtUser, emtVo, emtAUser, emtSuAdmin];
      case emtAdmin:
        return [emtCAdmin, emtUser, emtVo, emtAUser];
      case emtCAdmin:
      case emtAUser:
        return [emtUser, emtVo]; // Sirf Client User & View Only
      default:
        return []; // EMTUSER, EMTVO — koi role assign nahi kar sakte
    }
  }

  // ═════════════════════════════════════════════════════════════════════════
  // ── DISPLAY HELPERS ───────────────────────────────────────────────────────
  // ═════════════════════════════════════════════════════════════════════════

  /// Role ka human-readable naam
  static String roleDisplayName(String role) {
    switch (role) {
      case emtSuAdmin:  return 'EMTrack Admin';
      case emtAdmin:    return 'Goodyear Admin';
      case emtCAdmin:   return 'Client Admin';
      case emtUser:     return 'Client User';
      case emtVo:       return 'View Only';
      case emtAUser:    return 'Super User';
      default:          return role;
    }
  }
}
