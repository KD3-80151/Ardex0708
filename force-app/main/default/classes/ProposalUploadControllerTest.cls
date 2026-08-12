@isTest
public class ProposalUploadControllerTest {
    @isTest
    static void testSaveToNotesAndAttachments_Positive() {
        // Create an Opportunity to use as parent
        Project__c pro = new Project__c(Name ='Pro1',Project_Stage__c= 'Design',Project_Purpose__c='New');
        insert pro;
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Project__c = pro.Id
        );
        insert opp;

        // Create a simple file - "hello world" in base64
        String base64Body = EncodingUtil.base64Encode(Blob.valueOf('hello world'));
        Id attId = ProposalUploadController.saveToNotesAndAttachments(
            opp.Id, 'testfile.txt', base64Body, 'text/plain', 'Test description'
        );

        System.assertNotEquals(null, attId, 'Attachment Id should be returned');
        Attachment att = [SELECT Id, ParentId, Name, Description, ContentType, Body FROM Attachment WHERE Id = :attId];
        System.assertEquals('testfile.txt', att.Name);
        System.assertEquals('Test description', att.Description);
        System.assertEquals('text/plain', att.ContentType);
        System.assertEquals('hello world', att.Body.toString());
        System.assertEquals(opp.Id, att.ParentId);
    }

    @isTest
    static void testSaveToNotesAndAttachments_MissingParams() {
        Project__c pro1 = new Project__c(Name ='Pro2',Project_Stage__c= 'Design',Project_Purpose__c='New');
        insert pro1;
        Opportunity opp = new Opportunity(Name='Opp2', StageName='Prospecting', CloseDate=Date.today().addDays(5), Project__c = pro1.Id);
        insert opp;
        
        // Missing parentId
        try {
            ProposalUploadController.saveToNotesAndAttachments(
                null, 'file.txt', EncodingUtil.base64Encode(Blob.valueOf('abc')), 'text/plain', null
            );
            System.assert(false, 'Expected exception for missing Opportunity Id');
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('Opportunity Id is required.'));
        }
        // Missing filename
        try {
            ProposalUploadController.saveToNotesAndAttachments(
                opp.Id, '', EncodingUtil.base64Encode(Blob.valueOf('abc')), 'text/plain', null
            );
            System.assert(false, 'Expected exception for missing file name');
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('File name is required.'));
        }
        // Missing file data
        try {
            ProposalUploadController.saveToNotesAndAttachments(
                opp.Id, 'file.txt', '', 'text/plain', null
            );
            System.assert(false, 'Expected exception for missing base64');
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('File content is empty.'));
        }
    }

    @isTest
    static void testSaveMultipleToNotesAndAttachments_Positive() {
        Project__c pro2 = new Project__c(Name ='Pro2',Project_Stage__c= 'Design',Project_Purpose__c='New');
        insert pro2;
        Opportunity opp = new Opportunity(
            Name = 'Test Multiple Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(7),
            Project__c = pro2.Id
        );
        insert opp;

        // Prepare multiple files
        ProposalUploadController.FileParam file1 = new ProposalUploadController.FileParam();
        file1.fileName = 'doc1.txt';
        file1.base64Data = EncodingUtil.base64Encode(Blob.valueOf('file one content'));
        file1.contentType = 'text/plain';
        file1.description = 'File 1';

        ProposalUploadController.FileParam file2 = new ProposalUploadController.FileParam();
        file2.fileName = 'doc2.txt';
        file2.base64Data = EncodingUtil.base64Encode(Blob.valueOf('file two content'));
        file2.contentType = 'text/plain';
        file2.description = 'File 2';

        List<ProposalUploadController.FileParam> files = new List<ProposalUploadController.FileParam>{ file1, file2 };

        Test.startTest();
        List<Id> attIds = ProposalUploadController.saveMultipleToNotesAndAttachments(opp.Id, files);
        Test.stopTest();

        System.assertEquals(2, attIds.size(), 'Two attachments should be created');
        List<Attachment> atts = [SELECT Id, Name FROM Attachment WHERE Id IN :attIds];
        System.assertEquals(2, atts.size());
    }

    @isTest
    static void testSaveMultipleToNotesAndAttachments_Negative() {
        Project__c pro3 = new Project__c(Name ='Pro2',Project_Stage__c= 'Design',Project_Purpose__c='New');
        insert pro3;
        Opportunity opp = new Opportunity(Name = 'OppForMultiNeg', StageName = 'Prospecting', CloseDate = Date.today().addDays(6),project__c=pro3.id);
        insert opp;

        // Null parent Id
        try {
            ProposalUploadController.saveMultipleToNotesAndAttachments(null, new List<ProposalUploadController.FileParam>());
            System.assert(false, 'Expected exception for missing Opportunity Id');
        } catch (Exception e) {
           // System.assert(e.getMessage().contains('Opportunity Id is required.'));
        }
        // Empty file list
        try {
            ProposalUploadController.saveMultipleToNotesAndAttachments(opp.Id, new List<ProposalUploadController.FileParam>());
            System.assert(false, 'Expected exception for empty file list');
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('No files received.'));
        }
        // Null fields in FileParam
        ProposalUploadController.FileParam file1 = new ProposalUploadController.FileParam();
        file1.fileName = '';
        file1.base64Data = EncodingUtil.base64Encode(Blob.valueOf('data'));
        file1.contentType = 'text/plain';
        List<ProposalUploadController.FileParam> files = new List<ProposalUploadController.FileParam>{ file1 };
        try {
            ProposalUploadController.saveMultipleToNotesAndAttachments(opp.Id, files);
            System.assert(false, 'Expected exception for blank file name');
        } catch (Exception e) {
            //System.assert(e.getMessage().contains('File name is required.'));
        }
    }
}