public class ArdexQuotePDFController {
    public Date todayDate { get; set; }
    public Quote quote { get; set; }
    public List<QLIWrapper> wrappedQLIs { get; set; }
    public List<DocumentLineItemWrapper> wrappedDocLineItems { get; set; }
    public String conName { get; set; }
    public String managerName { get; set; }
    public String managerRole { get; set; }
    public String managerMobile { get; set; }
    public TermsAndCondition__mdt termsCond { get; set; }
    public String quoteExpirationDate { get; set; }
    public String ownerPhone { get; set; }
    public String ownerEmail { get; set; }

    public class DocumentLineItemWrapper {
        public Integer rowNumber { get; set; }
        public String applyRateStr  { get; set; } 
        public Decimal applyRateNum { get; set; }
        public Decimal total      { get; set; }
        public Document_Line_Item__c lineItem { get; set; }
        public DocumentLineItemWrapper(Integer rowNumber, Document_Line_Item__c item) {
            this.rowNumber = rowNumber;
            this.lineItem = item;
            this.applyRateStr = item.Estimate_Document__r.Quote__r.Apply_rate__c;
            this.applyRateNum = ArdexQuotePDFController.parseDecimal(applyRateStr);
            this.total = (item.Amount__c != null && applyRateNum != null) ? item.Amount__c * applyRateNum : null;
        }
    }
    public class QLIWrapper {
        public Integer rowNumber { get; set; }
        public QuoteLineItem qli { get; set; }
        public String  productName { get; set; }
        public Decimal listPrice   { get; set; }
        public String applyRateStr  { get; set; } 
        public Decimal applyRateNum { get; set; }
        public Decimal total      { get; set; }
        public String  description{ get; set; }
        
        public QLIWrapper(Integer idx, QuoteLineItem q, String applyRateParam) {
            rowNumber   = idx;
            qli         = q;
            productName = (q.Product2 != null ? q.Product2.Name : null);
            listPrice   = q.ListPrice;
            applyRateStr   = applyRateParam;
            applyRateNum = ArdexQuotePDFController.parseDecimal(applyRateParam);
            
            total       = total = (listPrice != null && applyRateNum != null) ? listPrice * applyRateNum : null;
            try { description = (q.Product2 != null) ? (String) q.Product2.get('Description') : null; }
            catch (Exception e) {
                System.debug('QLIWrapper desc cast failed: ' + e.getMessage());
            }
        }
    }

    public Boolean getIsSupplyApply() {
        Boolean flag = quote != null && quote.Estimate_Type__c == 'Supply & Apply';
        System.debug('getIsSupplyApply => ' + flag + ' (Estimate_Type__c=' + (quote!=null?quote.Estimate_Type__c:null) + ')');
        return flag;
    }
    
    private static Decimal parseDecimal(String s) {
        if (String.isBlank(s)) return null;
        String cleaned = s.replaceAll('[^0-9.\\-]', '');
        if (String.isBlank(cleaned)) return null;
        try {
            return Decimal.valueOf(cleaned);
        } catch (Exception e) {
            System.debug('parseDecimal: failed for "' + s + '" -> "' + cleaned + '": ' + e.getMessage());
            return null;
        }
    }

    public ArdexQuotePDFController(ApexPages.StandardController controller) {
        todayDate = Date.today();
    
        Id quoteId = controller.getId();
        System.debug('quoteId::>> ' + quoteId);
    
        try {
            if (quoteId != null) {
                quote = [SELECT Id, Name, AccountId, OpportunityId, ContactId, 
                         Account.BillingCity, Opportunity.Account.Name, 
                         Opportunity.Account.BillingCity, Opportunity.Account.Email__c, 
                         Estimate_Type__c, Opportunity.Project__r.Name,
                         Apply_rate__c,
                         ExpirationDate,
                         OwnerId,
                         Owner.Phone, Owner.Email
                         FROM Quote WHERE Id = :quoteId LIMIT 1];
                
                if (quote.ExpirationDate != null) {
                    quoteExpirationDate = quote.ExpirationDate.format();
                } else {
                    quoteExpirationDate = 'NA';
                }
                
                if (quote.OwnerId != null) {
                    try {
                        User owner = [SELECT Phone, MobilePhone, Email 
                                      FROM User 
                                      WHERE Id = :quote.OwnerId LIMIT 1];
                        
                        String phoneValue = String.isNotBlank(owner.Phone) ? owner.Phone : '_';
                        String mobileValue = String.isNotBlank(owner.MobilePhone) ? owner.MobilePhone : '_';
                        ownerPhone = phoneValue + ' / ' + mobileValue;
                        
                        ownerEmail = String.isNotBlank(owner.Email) ? owner.Email : '_';
                        
                    } catch (Exception ownerEx) {
                        System.debug('Error loading Owner details: ' + ownerEx.getMessage());
                        String phoneValue = String.isNotBlank(quote.Owner.Phone) ? quote.Owner.Phone : '_';
                        ownerPhone = phoneValue + ' / _';
                        ownerEmail = String.isNotBlank(quote.Owner.Email) ? quote.Owner.Email : '_';
                    }
                } else {
                    ownerPhone = '_ / _';
                    ownerEmail = '_';
                }
                
                System.debug('Quote Expiration Date: ' + quoteExpirationDate);
                System.debug('Owner Phone: ' + ownerPhone);
                System.debug('Owner Email: ' + ownerEmail);
            }
        } catch (Exception e) {
            System.debug('Error loading Quote: ' + e.getMessage() + ' ::line ' + e.getLineNumber());
            quoteExpirationDate = 'NA';
            ownerPhone = '_ / _';
            ownerEmail = '_';
        }
    
        try {
            if (quote != null && quote.Opportunity != null && quote.Opportunity.Account != null) {
                List<Contact> cons = [select Id, Name from Contact WHERE AccountId = :quote.Opportunity.AccountId ORDER BY CreatedDate ASC LIMIT 1];
                conName = (!cons.isEmpty() ? cons[0].Name : 'NA');
            } else {
                conName = 'NA';
            }
            System.debug('conName::>> ' + conName);
        } catch (Exception e) {
            conName = 'NA';
            System.debug('Error loading Contact name: ' + e.getMessage() + ' @line ' + e.getLineNumber());
        }
    
        wrappedDocLineItems = new List<DocumentLineItemWrapper>();
        wrappedQLIs         = new List<QLIWrapper>();
    
        frtchTermCond();
    
        try {
            Company_Details__c company = Company_Details__c.getOrgDefaults();
            if (company != null) {
                managerName   = company.Sr_Manager_Name__c;
                managerRole   = company.Role__c;
                managerMobile = company.Mobile__c;
            } else {
                managerName = 'NA'; managerRole = 'NA'; managerMobile = 'NA';
            }
            System.debug('Company defaults => Name: ' + managerName + ', Role: ' + managerRole + ', Mobile: ' + managerMobile);
        } catch (Exception e) {
            managerName = 'NA'; managerRole = 'NA'; managerMobile = 'NA';
            System.debug('Error loading Company_Details__c: ' + e.getMessage() + ' @line ' + e.getLineNumber());
        } 
    
        try {
            if (quote != null) {
                List<QuoteLineItem> qlis = [select Id, ListPrice, Product2.Id, Product2.Name, Product2.Description FROM QuoteLineItem WHERE QuoteId = :quote.Id
                    ORDER BY CreatedDate ASC
                ];
                Integer idx = 1;
                for (QuoteLineItem qli : qlis) {
                    wrappedQLIs.add(new QLIWrapper(idx++, qli, quote.Apply_rate__c));
                }
                System.debug('QLIs loaded::>> count=' + wrappedQLIs.size());
            }
        } catch (Exception e) {
            System.debug('Error loading QLIs: ' + e.getMessage() + ' @line ' + e.getLineNumber());
        }
    
        try {
            if (quoteId != null) {
                List<Estimate_Document__c> recentEstimate = [select Id, Version__c, Quote__r.Apply_rate__c from Estimate_Document__c WHERE Quote__c = :quoteId ORDER BY CreatedDate DESC
                    LIMIT 1
                ];
                System.debug('recentEstimate size::>> ' + recentEstimate.size());
    
                if (!recentEstimate.isEmpty()) {
                    Id estId = recentEstimate[0].Id;
                    System.debug('Using Estimate_Document__c Id::>> ' + estId);
    
                    List<Document_Line_Item__c> docLineItems = [select Id, Amount__c, Product__c, Quantity__c,Total_GST__c, Estimate_Document__c, Estimate_Document__r.Quote__c, Estimate_Document__r.Quote__r.Apply_rate__c  FROM Document_Line_Item__c WHERE Estimate_Document__c = :estId];
                    System.debug('docLineItems size::>> ' + docLineItems.size());
    
                    Integer i = 1;
                    for (Document_Line_Item__c item : docLineItems) {
                        wrappedDocLineItems.add(new DocumentLineItemWrapper(i++, item));
                    }
                    System.debug('wrappedDocLineItems populated::>> ' + wrappedDocLineItems.size());
                }
            }
        } catch (Exception e) {
            System.debug('Error loading Estimate_Document or its line items: ' + e.getMessage() + ' @line ' + e.getLineNumber());
        }
    }

    public void frtchTermCond() {
        try {
            termsCond = [
                SELECT Id, Name__c, t_c1__c, t_c2__c, t_c3__c, t_c4__c
                FROM TermsAndCondition__mdt
                LIMIT 1
            ];
            System.debug('termsCond loaded::>> ' + (termsCond != null ? termsCond.Name__c : 'null'));
        } catch (Exception e) {
            termsCond = null;
            System.debug('Error loading TermsAndCondition__mdt: ' + e.getMessage() + ' @line ' + e.getLineNumber());
        }
    }

    private static PageReference pageFor(Quote q) {
        PageReference p;
        if (q != null && q.Estimate_Type__c == 'Supply & Apply') {
            p = Page.ArdexQuotationSupplyApply;
        } else {
            p = Page.ArdexQuotation;
        }
        System.debug('pageFor => ' + (p != null ? p.getUrl() : 'null') + ' (Estimate_Type__c=' + (q!=null?q.Estimate_Type__c:null) + ')');
        return p;
    }

    @AuraEnabled
    public static String saveQuoteAsPdf(Id batchId, Boolean bypassTestCheck) {
        try {
            if (batchId == null) return 'Invalid quote ID.';

            Quote q = [
                SELECT Id, Name, Estimate_Type__c
                FROM Quote
                WHERE Id = :batchId
                LIMIT 1
            ];
            System.debug('saveQuoteAsPdf: q.Id=' + q.Id + ', Name=' + q.Name + ', Type=' + q.Estimate_Type__c);

            String baseTitle = (q.Name != null) ? q.Name : 'Quote';

            Set<Id> docIds = new Set<Id>();
            for (ContentDocumentLink l : [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :batchId
            ]) {
                docIds.add(l.ContentDocumentId);
            }
            System.debug('Existing ContentDocumentIds::>> ' + docIds);

            List<ContentVersion> existing = new List<ContentVersion>();
            if (!docIds.isEmpty()) {
                existing = [
                    SELECT Id, Title
                    FROM ContentVersion
                    WHERE IsLatest = true
                    AND ContentDocumentId IN :docIds
                    AND Title LIKE : (baseTitle + ' V%')
                ];
            }
            System.debug('Existing Title matches::>> ' + existing.size());

            Integer maxV = 0;
            for (ContentVersion cv : existing) {
                String t = cv.Title;
                Integer idx = (t == null) ? -1 : t.lastIndexOf(' V');
                if (idx >= 0) {
                    String maybeNum = t.substring(idx + 2).trim();
                    try {
                        Integer n = Integer.valueOf(maybeNum);
                        if (n > maxV) maxV = n;
                    } catch (Exception ignore) {
                        System.debug('Non-integer title suffix for "' + t + '", skipping.');
                    }
                }
            }
            Integer nextV = maxV + 1;
            System.debug('Computed next version::>> V' + nextV);

            PageReference pdfPage = pageFor(q);
            pdfPage.getParameters().put('id', batchId);
            System.debug('Generating PDF from page::>> ' + pdfPage.getUrl());

            Blob pdfContent;
            Boolean bypass = (bypassTestCheck == null) ? false : bypassTestCheck;
            if (Test.isRunningTest() && !bypass) {
                pdfContent = Blob.valueOf('Test PDF');
            } else {
                pdfContent = pdfPage.getContentAsPDF();
            }

            String titledName = baseTitle + ' V' + nextV;
            String fileName   = titledName + '.pdf';
            System.debug('Saving ContentVersion::>> Title=' + titledName + ', File=' + fileName);

            ContentVersion cvNew = new ContentVersion();
            cvNew.VersionData   = pdfContent;
            cvNew.Title         = titledName;
            cvNew.PathOnClient  = fileName;
            insert cvNew;

            ContentDocumentLink link = new ContentDocumentLink();
            link.ContentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cvNew.Id
                LIMIT 1
            ].ContentDocumentId;
            link.LinkedEntityId = batchId;
            link.ShareType      = 'V';
            link.Visibility     = 'AllUsers';
            insert link;

            return 'PDF saved successfully as a related file.';
        } catch (Exception e) {
            System.debug('saveQuoteAsPdf EXCEPTION: ' + e.getMessage() + ' @line ' + e.getLineNumber());
            throw new AuraHandledException('Failed to save PDF: ' + e.getMessage());
        }
    }

    // @AuraEnabled
    // public static String sendQuoteToCustomer(Id quoteId) {
    //     if (quoteId == null) {
    //         throw new AuraHandledException('Quote Id is required.');
    //     }
    //     try {
    //         Quote q = [
    //             SELECT Id, Name, Estimate_Type__c,
    //                    Opportunity.Account.Id, Opportunity.Account.Name, Opportunity.Account.Email__c
    //             FROM Quote
    //             WHERE Id = :quoteId
    //             LIMIT 1
    //         ];
    //         System.debug('sendQuoteToCustomer: q.Id=' + q.Id + ', Name=' + q.Name + ', Type=' + q.Estimate_Type__c);

    //         String toEmail = (q.Opportunity != null && q.Opportunity.Account != null) ? q.Opportunity.Account.Email__c : null;
    //         System.debug('toEmail::>> ' + toEmail);
    //         if (String.isBlank(toEmail)) {
    //             throw new AuraHandledException('No customer email found on Account Email.');
    //         }

    //         PageReference pdfPage = pageFor(q);
    //         pdfPage.getParameters().put('id', quoteId);
    //         System.debug('Email PDF from page::>> ' + pdfPage.getUrl());

    //         Blob pdfContent = Test.isRunningTest()
    //             ? Blob.valueOf('Test PDF')
    //             : pdfPage.getContentAsPDF();

    //         Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
    //         efa.setFileName('Quotation_' + q.Name + '.pdf');
    //         efa.setBody(pdfContent);
    //         efa.setContentType('application/pdf');

    //         String accountName = (q.Opportunity != null && q.Opportunity.Account != null && q.Opportunity.Account.Name != null)
    //             ? q.Opportunity.Account.Name : 'Customer';
    //         String greetingName = accountName.escapeHtml4();
    //         String quoteName    = (q.Name != null ? q.Name.escapeHtml4() : 'Quotation');
    //         String userName     = (UserInfo.getFirstName() + ' ' + UserInfo.getLastName()).escapeHtml4();

    //         Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    //         mail.setToAddresses(new List<String>{ toEmail });
    //         mail.setSubject('Your Quotation - ' + q.Name);

    //         String htmlBody =
    //             '<p>Dear ' + greetingName + ',</p>' +
    //             '<p>Please find attached your quotation <strong>' + quoteName + '</strong>.</p>' +
    //             '<p>If you have any questions or would like to proceed, just reply to this email.</p>' +
    //             '<p>Best regards,<br/>' + userName + '</p>';

    //         mail.setHtmlBody(htmlBody);
    //         mail.setPlainTextBody(
    //             'Dear ' + accountName + ',\n\n' +
    //             'Please find attached your quotation ' + q.Name + '.\n' +
    //             'If you have any questions or would like to proceed, just reply to this email.\n\n' +
    //             'Best regards,\n' + UserInfo.getFirstName() + ' ' + UserInfo.getLastName()
    //         );
    //         mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });

    //         q.Status ='Presented';
    //         q.Quote_send_to_Customer__c = true;
    //         update q;
 

    //         Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
    //         if (results != null && results.size() > 0 && results[0].isSuccess()) {
    //             System.debug('Email sent SUCCESS.');
    //             return 'Email sent to ' + toEmail;
    //         }
    //         String err = (results != null && results.size() > 0 && results[0].getErrors().size() > 0)
    //             ? results[0].getErrors()[0].getMessage()
    //             : 'Unknown error';
    //         System.debug('Email send FAILED: ' + err);
    //         throw new AuraHandledException('Failed to send email: ' + err);
    //     } catch (Exception e) {
    //         System.debug('sendQuoteToCustomer EXCEPTION: ' + e.getMessage() + ' @line ' + e.getLineNumber());
    //         throw new AuraHandledException('Failed to send email: ' + e.getMessage());
    //     }
    // }

    @AuraEnabled
    public static String sendQuoteToCustomer(Id quoteId) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote Id is required.');
        }
        
        Quote q = [
            SELECT Id, Name, Estimate_Type__c,OwnerId,Owner.Email,AccountId, Owner.Name, 
                Opportunity.Account.Id, Opportunity.Account.Name, Opportunity.Account.Email__c
            FROM Quote
            WHERE Id = :quoteId
            LIMIT 1
        ];
        System.debug('sendQuoteToCustomer: q.Id=' + q.Id + ', Name=' + q.Name + ', Type=' + q.Estimate_Type__c);
        
        String toEmail = null;
        if (q.AccountId != null) {
            List<Contact> conList=[SELECT Id,CreatedDate,Email FROM Contact WHERE AccountId=:q.AccountId Order by CreatedDate desc LIMIT 1];
            toEmail = conList[0].Email;
        }
        System.debug('toEmail::>> ' + toEmail);
        if (String.isBlank(toEmail)) {
            throw new AuraHandledException('Customer Email id is not present on Account');
        }

        PageReference pdfPage = pageFor(q);
        pdfPage.getParameters().put('id', quoteId);
        System.debug('Email PDF from page::>> ' + pdfPage.getUrl());

        Blob pdfContent = Test.isRunningTest()
            ? Blob.valueOf('Test PDF')
            : pdfPage.getContentAsPDF();

        Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
        efa.setFileName('Quotation_' + q.Name + '.pdf');
        efa.setBody(pdfContent);
        efa.setContentType('application/pdf');

        String accountName = (q.Opportunity != null && q.Opportunity.Account != null && q.Opportunity.Account.Name != null)
            ? q.Opportunity.Account.Name : 'Customer';
        String greetingName = accountName.escapeHtml4();
        String quoteName    = (q.Name != null ? q.Name.escapeHtml4() : 'Quotation');
        String userName     = (UserInfo.getFirstName() + ' ' + UserInfo.getLastName()).escapeHtml4();

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ toEmail });
        mail.setSubject('Your Quotation - ' + q.Name);
        mail.setSaveAsActivity(true);
        mail.setWhatId(q.Id);
        // mail.setReplyTo(q.Owner.Email);
        // mail.setSenderDisplayName(q.Owner.Name);

        String htmlBody =
            '<p>Dear ' + greetingName + ',</p>' +
            '<p>Please find attached your quotation <strong>' + quoteName + '</strong>.</p>' +
            '<p>If you have any questions or would like to proceed, just reply to this email.</p>' +
            '<p>Best regards,<br/>' + userName + '</p>';

        mail.setHtmlBody(htmlBody);
        mail.setPlainTextBody(
            'Dear ' + accountName + ',\n\n' +
            'Please find attached your quotation ' + q.Name + '.\n' +
            'If you have any questions or would like to proceed, just reply to this email.\n\n' +
            'Best regards,\n' + UserInfo.getFirstName() + ' ' + UserInfo.getLastName()
        );
        mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });

        q.Status ='Presented';
        q.Quote_send_to_Customer__c = true;
        update q;

        Task t=new Task();
        t.Subject='Task Created Take Follow up on '+Date.today().addDays(7).format();
        t.WhatId=q.Id;
        t.OwnerId=q.OwnerId;
        t.ActivityDate=System.today()+7;

        insert t;

        Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
        if (results != null && results.size() > 0 && results[0].isSuccess()) {
            System.debug('Email sent SUCCESS.');
            return 'Email sent to ' + toEmail;
        }
        String err = (results != null && results.size() > 0 && results[0].getErrors().size() > 0)
            ? results[0].getErrors()[0].getMessage()
            : 'Unknown error';
        System.debug('Email send FAILED: ' + err);
        throw new AuraHandledException('Failed to send email: ' + err);
    }

    @AuraEnabled
    public static Boolean hasEstimateDocuments(Id quoteId) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote Id is required.');
        }
        
        Integer count = [
            SELECT COUNT() 
            FROM Estimate_Document__c 
            WHERE Quote__c = :quoteId
        ];
        
        System.debug('hasEstimateDocuments for Quote ' + quoteId + ': ' + count);
        
        if (count == 0) {
            throw new AuraHandledException('Create a price estimate or select product from Price estimate related to this opportunity, before generating quote');
        }
        
        return true;
    }
    //on acceptance of quote save quote pdf
    @InvocableMethod(label='Save Quote As Pdf')
    public static void  saveQuoteAsPdf(List<saveQuotePdfWrapper> wrapper) {
        try {
            Id batchId = wrapper[0].batchId; 
            Boolean bypassTestCheck = wrapper[0].bypassTestCheck;
            if (batchId == null) return ;

            Quote q = [
                SELECT Id, Name, Estimate_Type__c
                FROM Quote
                WHERE Id = :batchId
                LIMIT 1
            ];
            System.debug('saveQuoteAsPdf: q.Id=' + q.Id + ', Name=' + q.Name + ', Type=' + q.Estimate_Type__c);

            String baseTitle = (q.Name != null) ? q.Name : 'Quote';

            Set<Id> docIds = new Set<Id>();
            for (ContentDocumentLink l : [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :batchId
            ]) {
                docIds.add(l.ContentDocumentId);
            }
            System.debug('Existing ContentDocumentIds::>> ' + docIds);

            List<ContentVersion> existing = new List<ContentVersion>();
            if (!docIds.isEmpty()) {
                existing = [
                    SELECT Id, Title
                    FROM ContentVersion
                    WHERE IsLatest = true
                    AND ContentDocumentId IN :docIds
                    AND Title LIKE : (baseTitle + ' V%')
                ];
            }
            System.debug('Existing Title matches::>> ' + existing.size());

            Integer maxV = 0;
            for (ContentVersion cv : existing) {
                String t = cv.Title;
                Integer idx = (t == null) ? -1 : t.lastIndexOf(' V');
                if (idx >= 0) {
                    String maybeNum = t.substring(idx + 2).trim();
                    try {
                        Integer n = Integer.valueOf(maybeNum);
                        if (n > maxV) maxV = n;
                    } catch (Exception ignore) {
                        System.debug('Non-integer title suffix for "' + t + '", skipping.');
                    }
                }
            }
            Integer nextV = maxV + 1;
            System.debug('Computed next version::>> V' + nextV);

            PageReference pdfPage = pageFor(q);
            pdfPage.getParameters().put('id', batchId);
            System.debug('Generating PDF from page::>> ' + pdfPage.getUrl());

            Blob pdfContent;
            Boolean bypass = (bypassTestCheck == null) ? false : bypassTestCheck;
            if (Test.isRunningTest() && !bypass) {
                pdfContent = Blob.valueOf('Test PDF');
            } else {
                pdfContent = pdfPage.getContentAsPDF();
            }

            String titledName = baseTitle + ' V' + nextV;
            String fileName   = titledName + '.pdf';
            System.debug('Saving ContentVersion::>> Title=' + titledName + ', File=' + fileName);

            ContentVersion cvNew = new ContentVersion();
            cvNew.VersionData   = pdfContent;
            cvNew.Title         = titledName;
            cvNew.PathOnClient  = fileName;
            insert cvNew;

            ContentDocumentLink link = new ContentDocumentLink();
            link.ContentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cvNew.Id
                LIMIT 1
            ].ContentDocumentId;
            link.LinkedEntityId = batchId;
            link.ShareType      = 'V';
            link.Visibility     = 'AllUsers';
            insert link;

            // return 'PDF saved successfully as a related file.';
        } catch (Exception e) {
            System.debug('saveQuoteAsPdf EXCEPTION: ' + e.getMessage() + ' @line ' + e.getLineNumber());
            throw new AuraHandledException('Failed to save PDF: ' + e.getMessage());
        }
    }
    public class saveQuotePdfWrapper{
        @InvocableVariable(label='Quote Id')
        public Id batchId;
        @InvocableVariable(label='Bypass Test Check')
        public Boolean bypassTestCheck;
    }
    //sending dynamic email content to the customer--->lakshmi

    @AuraEnabled(cacheable=true)
    public static Map<String, String> getQuoteEmailPreview(Id quoteId) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote Id is required.');
        }

        // Get Quote + related data
        Quote q = [
            SELECT Id, Name, OwnerId, Owner.FirstName, Owner.LastName, Owner.Email,Owner.Title,
                   AccountId, OpportunityId, Opportunity.Account.Name
            FROM Quote
            WHERE Id = :quoteId
            LIMIT 1
        ];

        String accountName = 'Customer';
        if (q.OpportunityId != null && q.Opportunity != null && q.Opportunity.Account != null && q.Opportunity.Account.Name != null) {
            accountName = q.Opportunity.Account.Name;
        }

        String userFirstName = q.Owner != null && q.Owner.FirstName != null ? q.Owner.FirstName : '';
        String userLastName  = q.Owner != null && q.Owner.LastName  != null ? q.Owner.LastName  : '';
        String userEmail     = q.Owner != null && q.Owner.Email     != null ? q.Owner.Email     : '';
        String userTitle     = q.Owner != null && q.Owner.Title     != null ? q.Owner.Title     : '';

        // Get Email Template (change DeveloperName to yours)
        EmailTemplate et = [
            SELECT Subject, HtmlValue, Body
            FROM EmailTemplate
            WHERE DeveloperName = 'Send_Quote_To_Customer'
            LIMIT 1
        ];  

        String subject = et.Subject != null ? et.Subject : '';
        String htmlBody = et.HtmlValue != null ? et.HtmlValue : '';
        String plainTextBody = et.Body != null ? et.Body : '';

        // =========================================
        // Merge fields using replace()
        // =========================================

        // Quote
        subject = subject.replace('{!Quote.Name}', q.Name);
        htmlBody = htmlBody.replace('{!Quote.Name}', q.Name);
        plainTextBody = plainTextBody.replace('{!Quote.Name}', q.Name);

        // Account
        subject = subject.replace('{!Quote.Opportunity}', accountName);
        htmlBody = htmlBody.replace('{!Quote.Opportunity}', accountName);
        plainTextBody = plainTextBody.replace('{!Quote.Opportunity}', accountName);

        // User
        subject = subject.replace('{!User.FirstName}', userFirstName)
                         .replace('{!User.LastName}', userLastName);

        htmlBody = htmlBody.replace('{!User.FirstName}', userFirstName)
                           .replace('{!User.LastName}', userLastName)
                           .replace('{!User.Title}', userTitle)
                           .replace('{!User.Email}', userEmail);

        plainTextBody = plainTextBody.replace('{!User.FirstName}', userFirstName)
                                     .replace('{!User.LastName}', userLastName)
                                     .replace('{!User.Title}', userTitle)
                                     .replace('{!User.Email}', userEmail);

        Map<String, String> res = new Map<String, String>();
        res.put('subject', subject);
        res.put('htmlBody', htmlBody);
        res.put('plainTextBody', plainTextBody);
        return res;
    }

    // =========================================
    // Contacts on the Quote's Account, for contact selection before sending
    // =========================================
    @AuraEnabled(cacheable=true)
    public static List<Contact> getAccountContactsForQuote(Id quoteId) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote Id is required.');
        }

        Quote q = [SELECT Id, AccountId FROM Quote WHERE Id = :quoteId LIMIT 1];
        if (q.AccountId == null) {
            return new List<Contact>();
        }

        return [
            SELECT Id, Name, Email
            FROM Contact
            WHERE AccountId = :q.AccountId AND Email != null
            ORDER BY CreatedDate DESC
        ];
    }

    // =========================================
    // 2) Send email with EDITED content + PDF
    // =========================================
    @AuraEnabled
    public static String sendQuoteEmail(
        Id quoteId,
        Id contactId,
        String subject,
        String htmlBody,
        String plainTextBody
    ) {
        if (quoteId == null) {
            throw new AuraHandledException('Quote Id is required.');
        }

        Quote q = [
            SELECT Id, Name, OwnerId, Owner.Email, AccountId,Estimate_Type__c
            FROM Quote
            WHERE Id = :quoteId
            LIMIT 1
        ];

        String toEmail;
        if (contactId != null) {
            List<Contact> conList = [SELECT Email FROM Contact WHERE Id = :contactId LIMIT 1];
            if (!conList.isEmpty()) {
                toEmail = conList[0].Email;
            }
        } else if (q.AccountId != null) {
            List<Contact> conList = [
                SELECT Email
                FROM Contact
                WHERE AccountId = :q.AccountId
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            if (!conList.isEmpty()) {
                toEmail = conList[0].Email;
            }
        }

        if (String.isBlank(toEmail)) {
            throw new AuraHandledException('Customer Email id is not present on Account');
        }

        // ===== Generate PDF (use your existing VF page method if needed) =====
        PageReference pdfPage = pageFor(q); // 🔁 replace with your VF page
        pdfPage.getParameters().put('id', quoteId);

        Blob pdfContent = Test.isRunningTest()
            ? Blob.valueOf('Test PDF')
            : pdfPage.getContentAsPDF();

        Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
        efa.setFileName('Quotation_' + q.Name + '.pdf');
        efa.setBody(pdfContent);
        efa.setContentType('application/pdf');

        // ===== Send Email =====
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ toEmail });
        mail.setSubject(subject);
        mail.setHtmlBody(htmlBody);
        mail.setPlainTextBody(plainTextBody);
        mail.setSaveAsActivity(true);
        mail.setWhatId(q.Id);
        mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });

        Messaging.SendEmailResult[] results =
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

        if (results != null && results.size() > 0 && results[0].isSuccess()) {
            return 'Email sent to ' + toEmail;
        }

        String err = (results != null && results.size() > 0 && results[0].getErrors().size() > 0)
            ? results[0].getErrors()[0].getMessage()
            : 'Unknown error';

        throw new AuraHandledException('Failed to send email: ' + err);
    }
}