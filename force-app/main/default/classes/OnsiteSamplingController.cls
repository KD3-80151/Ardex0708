public with sharing class OnsiteSamplingController {
    public Case cse { get; private set; }
    public String outPutStatus { get; private set; }
    public String contactName { get; private set; }
    public String contactPhone { get; private set; }
    public String outComeVisit { get; private set; }
    public List<ProductRow> productRows { get; private set; }
    public List<String> photoUrls { get; private set; }
    public Boolean hasPhotos { get; private set; }

    public class ProductRow {
        @AuraEnabled public Integer rowNumber { get; set; }
        @AuraEnabled public String  productName { get; set; }
        @AuraEnabled public String  productDesc { get; set; }
        public ProductRow(Integer i, String name, String desc1) {
            rowNumber = i; productName = name; productDesc = desc1;
        }
    }

    private static final Set<String> IMG_EXT = new Set<String>{ 'jpg','jpeg','png','gif','webp','bmp' };

    private static Boolean looksLikeImage(String url) {
        System.debug('looksLikeImage::>>' + url);
     if (String.isBlank(url)) return false;
        String lower = url.toLowerCase();
        System.debug('looksLikeImage lower::>>' + lower);
        for (String ext : IMG_EXT) if (lower.endsWith('.' + ext)) return true;
        return lower.contains('/:i:');
    }

    public OnsiteSamplingController(ApexPages.StandardController std) {
        Id caseId = std.getId();
        if (caseId == null) return;

        cse = [
            select Id, Escalators_Feedback__c, Batch_Number__c, Sample_Demo__r.Invoice_Number__c, Category_of_Complaint__c, Region__c,sales_Channel__c, Department__c,Additional_Inputs__c,Total_Approved_Area__c,
            CaseNumber, Type, Visit_Date_Time__c, Account.Name, Contact.Name, Contact.Phone,RecordType.Name, RecordTypeId,Location_of_the_site__c, Site_details__c,Request_raised_by__c, Request_raised_by__r.Name,
                   Product_Segement__c, Area_of_Application__c, System_Product_Recommendation__c, Additional_Information__c, Sample_Demo__c,Sample_Executed_By__c, Owner.Name,Size_of_Sample_in_Sqm__c,Testing_Category__c,
                   Training_Requested_By__c, Training_Requested_By__r.Name, Substrate_Details__c from Case where RecordTypeId != null and Id = :caseId limit 1
        ];

        contactName = getDisplayContactName(caseId);
        contactPhone = getDisplayContactPhone(caseId);

        productRows = new List<ProductRow>();
        if (cse.Sample_Demo__c != null) {
            List<Sample_Line_Item__c> lines = [select Id, Product__c, Product__r.Name, Product__r.Description FROM Sample_Line_Item__c where Sample_Demo__c = :cse.Sample_Demo__c ORDER BY CreatedDate ASC];
            Integer i = 1;
            for (Sample_Line_Item__c sli : lines) {
                String name = (sli.Product__r != null ? sli.Product__r.Name : '—');
                String desc1 = (sli.Product__r != null ? (String)sli.Product__r.get('Description') : null);
                productRows.add(new ProductRow(i++, name, desc1));
            }
        }

        list<Visit__c> latestVisit = [select Id, Output_Status__c, Outcome__c from Visit__c where Case__c = :caseId ORDER BY CreatedDate DESC limit 1];
        system.debug('latestVisit::>>' + latestVisit);
        if (!latestVisit.isEmpty()) {
            if (latestVisit[0].Output_Status__c != null) outPutStatus = latestVisit[0].Output_Status__c;
            if (latestVisit[0].Outcome__c != null)       outComeVisit = latestVisit[0].Outcome__c;
        }

        photoUrls = new List<String>();
        hasPhotos = false;

        if (cse.AccountId != null && !String.isBlank(cse.CaseNumber)) {
            List<Document__c> docs = [SELECT Id, Name FROM Document__c WHERE Account__c = :cse.AccountId AND Name = :cse.CaseNumber
                LIMIT 1
            ];

            if (!docs.isEmpty()) {
                List<Sub_Document__c> subs = [SELECT Id, File_Url__c FROM Sub_Document__c WHERE Document__c = :docs[0].Id
                    AND File_Url__c != null ORDER BY CreatedDate ASC LIMIT 12];
                for (Sub_Document__c sd : subs) {
                    if (looksLikeImage(sd.File_Url__c)) {
                        photoUrls.add(sd.File_Url__c.trim());
                    }
                }
                hasPhotos = !photoUrls.isEmpty();
                System.debug('photoUrls::>>' + photoUrls + 'countNoOfOmages');
                
            }
        }
    }
    
    @AuraEnabled
	public static String getDisplayContactName(Id caseId) {
        Case cse = [
            SELECT Contact.Name,
                   AccountId,
                   Lead__r.Name,
                   Opportunity__r.AccountId
            FROM Case
            WHERE Id = :caseId
            LIMIT 1
        ];
        if (cse.ContactId != null) {
            return cse.Contact.Name;
        }
        if (cse.AccountId != null) {
            Contact latestAccContact = [
                SELECT Name FROM Contact 
                WHERE AccountId = :cse.AccountId 
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
            return latestAccContact?.Name;
        }
        if (cse.Lead__c != null) {
            return cse.Lead__r.Name;
        }
        if (cse.Opportunity__r != null && cse.Opportunity__r.AccountId != null) {
            Contact latestOppAccContact = [
                SELECT Name FROM Contact
                WHERE AccountId = :cse.Opportunity__r.AccountId
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
            return latestOppAccContact?.Name;
        }
        return '—';
    }
    
    @AuraEnabled
	public static String getDisplayContactPhone(Id caseId) {
        Case cse = [
            SELECT Contact.Phone,
                   AccountId,
                   Lead__r.Phone,
                   Opportunity__r.AccountId
            FROM Case
            WHERE Id = :caseId
            LIMIT 1
        ];
        if (cse.ContactId != null) {
            return cse.Contact.Phone;
        }
        if (cse.AccountId != null) {
            Contact latestAccContact = [
                SELECT Phone FROM Contact 
                WHERE AccountId = :cse.AccountId 
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
            return latestAccContact?.Phone;
        }
        if (cse.Lead__c != null) {
            return cse.Lead__r.Phone;
        }
        if (cse.Opportunity__r != null && cse.Opportunity__r.AccountId != null) {
            Contact latestOppAccContact = [
                SELECT Phone FROM Contact
                WHERE AccountId = :cse.Opportunity__r.AccountId
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
            return latestOppAccContact?.Phone;
        }
        return '—';
    }

    @AuraEnabled
    public static String saveCaseAsPdf(Id caseId) {
        if (caseId == null) throw new AuraHandledException('Invalid Case Id');

        Case c = [select Id, CaseNumber, RecordType.Name, Testing_Category__c from Case WHERE Id = :caseId limit 1];

        String vfName = resolveVfName(c.RecordType != null ? c.RecordType.Name : null, c.Testing_Category__c);
        system.debug('vfname:::>>' + vfName);
        PageReference pg = new PageReference('/apex/' + vfName);
        pg.getParameters().put('id', caseId);
        Blob pdfContent = Test.isRunningTest() ? Blob.valueOf('Test PDF') : pg.getContentAsPDF();

        String baseTitle = ((c.CaseNumber != null) ? c.CaseNumber : 'Case') + '-' + vfName;

        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink l : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :caseId
        ]) {
            docIds.add(l.ContentDocumentId);
        }

        Integer maxV = 0;
        if (!docIds.isEmpty()) {
            for (ContentVersion cv : [SELECT Id, Title FROM ContentVersion WHERE IsLatest = true AND ContentDocumentId IN :docIds AND Title LIKE : (baseTitle + ' V%')
            ]) {
                Integer idx = (cv.Title == null) ? -1 : cv.Title.lastIndexOf(' V');
                if (idx >= 0) {
                    String maybe = cv.Title.substring(idx + 2).trim();
                    try { Integer v = Integer.valueOf(maybe); if (v > maxV) maxV = v; } catch (Exception ignore) {}
                }
            }
        }
        Integer nextV = maxV + 1;

        ContentVersion cvNew = new ContentVersion();
        cvNew.VersionData  = pdfContent;
        cvNew.Title        = baseTitle + ' V' + nextV;
        cvNew.PathOnClient = cvNew.Title + '.pdf';
        insert cvNew;

        Id newDocId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cvNew.Id LIMIT 1].ContentDocumentId;
        insert new ContentDocumentLink(
            ContentDocumentId = newDocId,
            LinkedEntityId    = caseId,
            ShareType         = 'V',
            Visibility        = 'AllUsers'
        );

        return 'PDF saved successfully: ' + cvNew.Title;
        }

        private static String resolveVfName(String rtName, String testingCategory) {
            if (rtName == 'On-site Sampling')     return 'OnsiteSampling';
            if (rtName == 'On-site Training')     return 'OnsiteTraining';
            if (rtName == 'Complaint Handling')   return 'ComplaintHandling';
            if (rtName == 'Project Supervision')  return 'ProjectSupervision';
            if (rtName == 'On-site Testing') {
                if (testingCategory == 'Pull Out Test') return 'OnsitePullout';
                if (testingCategory == 'ESD')           return 'OnsiteESD';
                return 'OnsitePullout';
            }
            return 'OnsiteSampling';
    }
    @InvocableMethod(label='Save Case as PDF')
    public static void saveCaseAsPdf2(List<InputWrapper> wraps) {
        String caseId = wraps[0].caseId;
        if (caseId == null) throw new AuraHandledException('Invalid Case Id');

        Case c = [select Id, CaseNumber, RecordType.Name, Testing_Category__c from Case WHERE Id = :caseId limit 1];

        String vfName = resolveVfName(c.RecordType != null ? c.RecordType.Name : null, c.Testing_Category__c);
        system.debug('vfname:::>>' + vfName);
        PageReference pg = new PageReference('/apex/' + vfName);
        pg.getParameters().put('id', caseId);
        Blob pdfContent = Test.isRunningTest() ? Blob.valueOf('Test PDF') : pg.getContentAsPDF();

        String baseTitle = ((c.CaseNumber != null) ? c.CaseNumber : 'Case') + '-' + vfName;

        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink l : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :caseId
        ]) {
            docIds.add(l.ContentDocumentId);
        }

        Integer maxV = 0;
        if (!docIds.isEmpty()) {
            for (ContentVersion cv : [SELECT Id, Title FROM ContentVersion WHERE IsLatest = true AND ContentDocumentId IN :docIds AND Title LIKE : (baseTitle + ' V%')
            ]) {
                Integer idx = (cv.Title == null) ? -1 : cv.Title.lastIndexOf(' V');
                if (idx >= 0) {
                    String maybe = cv.Title.substring(idx + 2).trim();
                    try { Integer v = Integer.valueOf(maybe); if (v > maxV) maxV = v; } catch (Exception ignore) {}
                }
            }
        }
        Integer nextV = maxV + 1;

        ContentVersion cvNew = new ContentVersion();
        cvNew.VersionData  = pdfContent;
        cvNew.Title        = baseTitle + ' V' + nextV;
        cvNew.PathOnClient = cvNew.Title + '.pdf';
        insert cvNew;

        Id newDocId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cvNew.Id LIMIT 1].ContentDocumentId;
        insert new ContentDocumentLink(
            ContentDocumentId = newDocId,
            LinkedEntityId    = caseId,
            ShareType         = 'V',
            Visibility        = 'AllUsers'
        );

        // return 'PDF saved successfully: ' + cvNew.Title;
        }
        public class InputWrapper{
            @InvocableVariable
            public String caseId;
        }

    //     private static String resolveVfName(String rtName, String testingCategory) {
    //         if (rtName == 'On-site Sampling')     return 'OnsiteSampling';
    //         if (rtName == 'On-site Training')     return 'OnsiteTraining';
    //         if (rtName == 'Complaint Handling')   return 'ComplaintHandling';
    //         if (rtName == 'Project Supervision')  return 'ProjectSupervision';
    //         if (rtName == 'On-site Testing') {
    //             if (testingCategory == 'Pull Out Test') return 'OnsitePullout';
    //             if (testingCategory == 'ESD')           return 'OnsiteESD';
    //             return 'OnsitePullout';
    //         }
    //         return 'OnsiteSampling';
    // }

    @AuraEnabled
    public static String sendCaseToCustomer(Id caseId) {
        if (caseId == null) {
            throw new AuraHandledException('Case Id is required.');
        }
        
        Case c = [
            SELECT Id, CaseNumber, AccountId, Account.Name, Sample_Demo__c,
                Sample_Demo__r.OwnerId, RecordType.Name, Testing_Category__c
            FROM Case
            WHERE Id = :caseId
            LIMIT 1
        ];
        
        System.debug('sendCaseToCustomer: c.Id=' + c.Id + ', CaseNumber=' + c.CaseNumber);
        
        // Validate Sample_Demo__c exists
        if (c.Sample_Demo__c == null) {
            throw new AuraHandledException('No Sample Demo record is associated with this Case.');
        }
        
        // Get all contacts related to the Account with email addresses
        List<String> toEmails = new List<String>();
        if (c.AccountId != null) {
            List<Contact> conList = [
                SELECT Id, Email 
                FROM Contact 
                WHERE AccountId = :c.AccountId 
                AND Email != null
                ORDER BY CreatedDate DESC
            ];
            
            for (Contact con : conList) {
                if (String.isNotBlank(con.Email)) {
                    toEmails.add(con.Email);
                }
            }
        }
        
        System.debug('toEmails::>> ' + toEmails);
        
        if (toEmails.isEmpty()) {
            throw new AuraHandledException('No Contact Email addresses found for the related Account.');
        }
        
        // Get the correct VF page based on record type and testing category
        String vfPageName = getVFPageName(c.RecordType.Name, c.Testing_Category__c);
        
        if (String.isBlank(vfPageName)) {
            throw new AuraHandledException('Unable to determine the correct PDF template for this Case type.');
        }
        
        // Generate PDF
        PageReference pdfPage = new PageReference('/apex/' + vfPageName);
        pdfPage.getParameters().put('id', caseId);
        System.debug('Email PDF from page::>> ' + pdfPage.getUrl());
        
        Blob pdfContent = Test.isRunningTest()
            ? Blob.valueOf('Test PDF')
            : pdfPage.getContentAsPDF();
        
        Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
        efa.setFileName('Case_' + c.CaseNumber + '.pdf');
        efa.setBody(pdfContent);
        efa.setContentType('application/pdf');
        
        String accountName = (c.Account != null && c.Account.Name != null)
            ? c.Account.Name : 'Customer';
        String greetingName = accountName.escapeHtml4();
        String caseNumber = (c.CaseNumber != null ? c.CaseNumber.escapeHtml4() : 'Case');
        String userName = (UserInfo.getFirstName() + ' ' + UserInfo.getLastName()).escapeHtml4();
        
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(toEmails);
        mail.setSubject('Case Information - ' + c.CaseNumber);
        mail.setSaveAsActivity(true);
        mail.setWhatId(c.Id);
        
        String htmlBody =
            '<p>Dear ' + greetingName + ',</p>' +
            '<p>Please find attached information for Case <strong>' + caseNumber + '</strong>.</p>' +
            '<p>If you have any questions or need further assistance, just reply to this email.</p>' +
            '<p>Best regards,<br/>' + userName + '</p>';
        
        mail.setHtmlBody(htmlBody);
        mail.setPlainTextBody(
            'Dear ' + accountName + ',\n\n' +
            'Please find attached information for Case ' + c.CaseNumber + '.\n' +
            'If you have any questions or need further assistance, just reply to this email.\n\n' +
            'Best regards,\n' + UserInfo.getFirstName() + ' ' + UserInfo.getLastName()
        );
        mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });
        
        
        Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
        if (results != null && results.size() > 0 && results[0].isSuccess()) {
            System.debug('Email sent SUCCESS.');
            return 'Email sent to ' + String.join(toEmails, ', ');
        }
        
        String err = (results != null && results.size() > 0 && results[0].getErrors().size() > 0)
            ? results[0].getErrors()[0].getMessage()
            : 'Unknown error';
        System.debug('Email send FAILED: ' + err);
        throw new AuraHandledException('Failed to send email: ' + err);
    }

    @AuraEnabled(cacheable=true)
    public static Boolean checkSampleDemoOwnership(Id caseId) {
        if (caseId == null) {
            return false;
        }
        
        try {
            Case c = [
                SELECT Id, Sample_Demo__c, Sample_Demo__r.OwnerId
                FROM Case
                WHERE Id = :caseId
                LIMIT 1
            ];
            
            // Check if Sample_Demo__c exists and current user is the owner
            if (c.Sample_Demo__c != null && c.Sample_Demo__r.OwnerId == UserInfo.getUserId()) {
                return true;
            }
            
            return false;
        } catch (Exception e) {
            System.debug('Error checking ownership: ' + e.getMessage());
            return false;
        }
    }

    // Helper method to determine VF page name (same logic as JS pageFor method)
    private static String getVFPageName(String rtName, String testingCat) {
        if (rtName == 'On-site Training') return 'OnsiteTraining';
        if (rtName == 'Complaint Handling') return 'ComplaintHandling';
        if (rtName == 'Project Supervision') return 'ProjectSupervision';
        if (rtName == 'On-site Testing') {
            if (testingCat == 'Pull Out Test') return 'OnsitePullout';
            if (testingCat == 'ESD') return 'OnsiteESD';
            return '';
        }
        return 'OnsiteSampling';
    }
}