/**
 * ReportVisibilityService
 * -----------------------------------------------------------------------------
 * Row-level visibility for the Sales & Receivables (Finance) reports, based on
 * the SFDC role hierarchy + the User.Manager field.
 *
 *   • System Administrator profile          -> sees ALL data
 *   • Managing Director role                 -> sees ALL data
 *   • Finance tree (Finance / Branch Acct…)  -> sees ALL data
 *   • Sales Head tree                        -> SCOPED:
 *         userIds    = self + every subordinate down the Manager-field chain
 *         accountIds = Accounts where an in-scope user is Owner OR Account Team Member
 *   • Marketing Head / SCM Logistic Head /
 *     National Head - CTS trees / no role    -> NO ACCESS (blocked)
 *
 * Account-scoped reports filter to accountIds; the salesperson / employee reports
 * (attributed by Opportunity Owner) filter to userIds. seesAll -> no filter (null).
 */
public with sharing class ReportVisibilityService {

    public static final String NO_ACCESS_MSG = 'You do not have access to this report.';
    private static final Set<String> ALL_DATA_TREES = new Set<String>{ 'Managing Director', 'Finance' };
    private static final String SALES_TREE = 'Sales Head';

    public class Scope {
        @AuraEnabled public Boolean hasAccess;
        @AuraEnabled public Boolean seesAll;
        @AuraEnabled public String tree;        // the top tree the user belongs to
        public Set<Id> accountIds;              // null when seesAll
        public Set<Id> userIds;                 // null when seesAll
    }

    private static Scope cached;

    /** Scope for the running user (cached per transaction). */
    public static Scope getScope() {
        if (cached == null) { cached = build(UserInfo.getUserId()); }
        return cached;
    }

    /** For the app shell: can the running user open the reports at all? */
    @AuraEnabled(cacheable=true)
    public static Boolean canAccess() {
        return getScope().hasAccess;
    }

    /** Account-scoped reports: null = no filter (sees all); throws if no access. */
    public static Set<Id> accountScopeOrThrow() {
        Scope s = getScope();
        if (!s.hasAccess) { throw noAccess(); }
        return s.seesAll ? null : s.accountIds;
    }

    /** Salesperson / employee reports: null = no filter; throws if no access. */
    public static Set<Id> userScopeOrThrow() {
        Scope s = getScope();
        if (!s.hasAccess) { throw noAccess(); }
        return s.seesAll ? null : s.userIds;
    }

    private static AuraHandledException noAccess() {
        AuraHandledException e = new AuraHandledException(NO_ACCESS_MSG);
        e.setMessage(NO_ACCESS_MSG);
        return e;
    }

    // ---------------------------------------------------------------- internals

    @TestVisible
    private static Scope build(Id uid) {
        Scope s = new Scope();
        s.hasAccess = false;
        s.seesAll = false;

        User u = [SELECT Id, UserRoleId, Profile.Name FROM User WHERE Id = :uid LIMIT 1];

        if (u.Profile != null && u.Profile.Name == 'System Administrator') {
            s.hasAccess = true; s.seesAll = true; s.tree = 'System Administrator';
            return s;
        }

        s.tree = topTree(u.UserRoleId);
        if (s.tree == null) { return s; }                        // no role -> no access

        if (ALL_DATA_TREES.contains(s.tree)) {
            s.hasAccess = true; s.seesAll = true;
            return s;
        }
        if (s.tree == SALES_TREE) {
            s.hasAccess = true; s.seesAll = false;
            Set<Id> users = descendants(uid);
            s.userIds = users;
            s.accountIds = accountsFor(users);
            return s;
        }
        // Marketing Head / SCM Logistic Head / National Head - CTS -> blocked
        return s;
    }

    /** The role directly under Managing Director that this role rolls up to. */
    @TestVisible
    private static String topTree(Id roleId) {
        if (roleId == null) { return null; }
        Map<Id, UserRole> roles = new Map<Id, UserRole>([
            SELECT Id, Name, ParentRoleId FROM UserRole
        ]);
        Id mdId = null;
        for (UserRole r : roles.values()) {
            if (r.Name == 'Managing Director') { mdId = r.Id; break; }
        }
        UserRole cur = roles.get(roleId);
        if (cur == null) { return null; }
        if (cur.Id == mdId) { return 'Managing Director'; }
        Integer guard = 0;
        while (cur != null && cur.ParentRoleId != null && cur.ParentRoleId != mdId && guard++ < 20) {
            cur = roles.get(cur.ParentRoleId);
        }
        return (cur == null) ? null : cur.Name;
    }

    /** self + every active user below via the Manager field (all levels). */
    @TestVisible
    private static Set<Id> descendants(Id uid) {
        Set<Id> all = new Set<Id>{ uid };
        Set<Id> frontier = new Set<Id>{ uid };
        Integer guard = 0;
        while (!frontier.isEmpty() && guard++ < 20) {
            List<User> kids = [SELECT Id FROM User WHERE ManagerId IN :frontier AND IsActive = true];
            Set<Id> next = new Set<Id>();
            for (User k : kids) {
                if (!all.contains(k.Id)) { all.add(k.Id); next.add(k.Id); }
            }
            frontier = next;
        }
        return all;
    }

    /** Accounts owned by, or team-membered by, any in-scope user. */
    @TestVisible
    private static Set<Id> accountsFor(Set<Id> users) {
        Set<Id> accs = new Set<Id>();
        if (users == null || users.isEmpty()) { return accs; }
        for (Account a : [SELECT Id FROM Account WHERE OwnerId IN :users]) { accs.add(a.Id); }
        for (AccountTeamMember m : [SELECT AccountId FROM AccountTeamMember WHERE UserId IN :users]) {
            accs.add(m.AccountId);
        }
        return accs;
    }
}