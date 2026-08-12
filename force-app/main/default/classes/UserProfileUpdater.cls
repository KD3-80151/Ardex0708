public class UserProfileUpdater {

    
    public static void updateUserProfiles() {
        //  mapping  Role → Profile
        Map<String, String> roleToProfileMap = new Map<String, String>{
            'Cluster Head - CTS'=>'Cluster Head - CTS',
             'National Head - Specifications'=>'Specifications',   
            'Branding Manager' => 'Marketing',
            'Digital Marketing' => 'Marketing',
            'Marketing Manager' => 'Marketing',
            'Product Manager' => 'Marketing',
            'Marketing Store Specialist' => 'Marketing',
            'Product Specialist' => 'Marketing',
            'Sales Head' => 'Sales Head',
            'Plant SCM Logistic' => 'Plant SCM Logistic',
            'Finance' => 'Finance',
            'National Head - CTS' => 'National Head',
            'Division Head' => 'Divisional Head',
            'Customer Service Representative' => 'CSR',
            'Branch Accountant Head' => 'Branch Accountant Head',
            'Branch Accountant' => 'Branch Accountant Head',
            'Technical Service Consultant Manager' => 'Service Consultant',
            'Regional Head - CTS' => 'Service Consultant',
            'Technincal Service Consultant' => 'Service Consultant',
            'National Head - Specification' => 'Specification',
            'Cluster Head - Specification' => 'Specification',
            'Specification Consultant Manager' => 'Specification',
            'Sepecification Consultant' => 'Specification',
            'National Key Account Manager' => 'Key Account',
            'Regional Key Account Manager' => 'Key Account',
            'Key Account Manager' => 'Key Account',
            'Key Account Consultant' => 'Key Account',
            'Regional Head' => 'Solution Consultant',
            'Cluster Head' => 'Solution Consultant',
            'Solution Consultant Manager' => 'Solution Consultant',
            'Solution Consultant' => 'Solution Consultant',
             'Managing Director'   =>'Managing Director',
             'Service Consultant'=>'Service Consultant',
             'Service Consultant Manager'=>'Service Consultant Manager',
             'Specification Consultant'=>'Specification Consultant',
             'Divisional Head'=>'Divisional Head'
        };

        //  Profiles 
        Map<String, Id> profileNameToId = new Map<String, Id>();
        for (Profile p : [SELECT Id, Name FROM Profile]) {
            profileNameToId.put(p.Name, p.Id);
        }

        //  Users
        List<User> usersToUpdate = new List<User>();
        for (User u : [
            SELECT Id, Name, Email, ProfileId, UserRole.Name
            FROM User
            WHERE UserRole.Name != null
        ]) {
            String roleName = u.UserRole.Name;

            if (roleToProfileMap.containsKey(roleName)) {
                String targetProfileName = roleToProfileMap.get(roleName);

                if (profileNameToId.containsKey(targetProfileName)) {
                    Id targetProfileId = profileNameToId.get(targetProfileName);

                    if (u.ProfileId != targetProfileId && u.Id != UserInfo.getUserId()) {
                        u.ProfileId = targetProfileId;
                        usersToUpdate.add(u);
                    }
                }
            }
        }

        //Update
        if (!usersToUpdate.isEmpty()) {
            update usersToUpdate;
            System.debug(' Updated users: ' + usersToUpdate.size());
        } else {
            System.debug('No users to update.');
        }
    }
}