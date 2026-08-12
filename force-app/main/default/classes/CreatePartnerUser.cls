/**
* @File Name        : CreatePartnerUser.cls
* @Description      : Invocable method that asynchronously creates a Partner Community User from Account via Flow.
* @Author           : Vamsi
* @Last Modified On : November 7, 2025
* @Modification Log :
*==============================================================================
* Ver | Date             | Author | Modification
*==============================================================================
* 1.0 | November 7, 2025 | Vamsi  | Initial Version
**/

public with sharing class CreatePartnerUser {

    @InvocableMethod(label='Process Account Asynchronously' description='Invokes future method for Account processing')
    public static void invokeAsync(List<Id> accountIds) {
        if (!accountIds.isEmpty()) {
            processAccountAsync(accountIds);
        }
    }

    @future(callout=false)
    private static void processAccountAsync(List<Id> accountIds) {
        try {
			System.debug('accountIds==>'+ accountIds);
            // Fetch the first contact under the account
            List<Contact> contactRecords = [
                SELECT Id, AccountId, Email,LastName 
                FROM Contact 
                WHERE AccountId = :accountIds[0] 
                LIMIT 1
            ];
            
            List<Account> accList = [
                						SELECT Id, Name, OwnerId
                						FROM Account
                						WHERE Id = :accountIds[0]
                						LIMIT 1
            						];
                        
            if (contactRecords.isEmpty()) {
                System.debug('No contacts found for this account.');
                return;
            }

            Contact con = contactRecords[0];

            // Fetch UserRole
            List<UserRole> userRoleList = [
                SELECT Id, DeveloperName 
                FROM UserRole 
                WHERE PortalAccountOwnerId = :accList[0].OwnerId
                LIMIT 1
            ];

            // Fetch Profile
            List<Profile> profileList = [
                SELECT Id, Name 
                FROM Profile 
                WHERE Name = 'Partner Community User Cloned' 
                LIMIT 1
            ];

            if (profileList.isEmpty() || userRoleList.isEmpty()) {
                System.debug('Profile or UserRole not found.');
                return;
            }

            // Prepare new User record
            String email = con.Email;
            if (String.isBlank(email)) {
                System.debug('Contact email is blank.');
                return;
            }

            String alias = email.substring(0, Math.min(email.length(), 8));
            String email1 = contactRecords[0].Email;
			String baseNickname = email.substring(0, email1.indexOf('@'));
			String uniqueSuffix = String.valueOf(Math.mod(Crypto.getRandomInteger(), 10000));
			String nickname = baseNickname + '_' + uniqueSuffix;
            String username = nickname + '@partneruser.com';

            User newUserRecord = new User();
            newUserRecord.Alias = alias;
            newUserRecord.CommunityNickname = nickname;
            newUserRecord.ContactId = con.Id;
            newUserRecord.CurrencyIsoCode = 'INR';
            newUserRecord.Email = email1;
            newUserRecord.EmailEncodingKey = 'UTF-8';
            newUserRecord.LanguageLocaleKey = 'en_US';
            newUserRecord.LastName = con.LastName != null ? con.LastName : 'PartnerUser';
            newUserRecord.LocaleSidKey = 'en_IN';
            newUserRecord.ProfileId = profileList[0].Id;
            newUserRecord.TimeZoneSidKey = 'Asia/Kolkata';
            newUserRecord.UserRoleId = userRoleList[0].Id;
            newUserRecord.Username = username;

            insert newUserRecord;

            System.debug('Partner User created successfully: ' + newUserRecord.Id);

			//Account accRec = new Account();
			//accRec.hasPartnerUser__c = true;
			//accRec.Id = accountIds[0];
			//update accRec;

        } catch (Exception ex) {
            System.debug(' Error while processing Account asynchronously: ' + ex.getMessage() + ' - ' + ex.getStackTraceString());
        }
    }
}