/**
* @File Name : CreatePriceBookEntrys.cls
* @Description :
* @Author : Vamsi Krishna
* @Last Modified By :
* @Last Modified On : May 12, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 12, 2025 |   | Initial Version
**/

public class CreatePriceBookEntrys {
	

	public class InputWrapper {
        @InvocableVariable(label='Product Id' required=true)
        public Id productId;
        
         @InvocableVariable(label='PriceBook Id' required=true)
        public Id PriceBookId;
    }

	public class OutputWrapper {
        @InvocableVariable(label='Status Message' required=true)
        public String message;
    }

	 @InvocableMethod(label='Create PriceBook Entries')
    public static  List<OutputWrapper> submitRateCard(List<InputWrapper> inputs) {
		List<OutputWrapper> results = new List<OutputWrapper>();
        for (InputWrapper input : inputs) {
            OutputWrapper result = CreatePriceBookEntrys.createPriceBookEntries(input.productId,input.PriceBookId);
			 results.add(result);
        }
		return results;
    }


	public static OutputWrapper createPriceBookEntries(Id productId,Id PriceBookId){
        OutputWrapper out = new OutputWrapper();
        out.message = 'Successfully created Price Book Entries';
		System.debug('productId==>'+productId);

        try {
            List<PricebookEntry> newlyInsertedPriceBooks = new List<PricebookEntry>();

            if(productId != null){
                List<PricebookEntry> existingPriceBookEntry = [
                    SELECT Id, Product2Id, Pricebook2Id, IsActive, UnitPrice,
                           MD_Approval_Threshold__c, Sales_Head_Approval_Threshold__c,
                           Division_Head_Approval_Thr__c, Regional_Head_Approval_Threshold__c,
                           CurrencyIsoCode
                    FROM PricebookEntry 
                    WHERE Product2Id = :productId AND Pricebook2Id = :PriceBookId
                ];

                if (existingPriceBookEntry.isEmpty()) {
                    out.message = 'No existing PriceBookEntry found for the Product Id';
                  
                }

				Set<String> existingCurrencyCodes = new Set<String>();
				for (PricebookEntry pe : existingPriceBookEntry) {
					existingCurrencyCodes.add(pe.CurrencyIsoCode);
				}

				PricebookEntry baseEntry = existingPriceBookEntry[0];

					

                List<CurrencyType> currencyTypes = [
                    SELECT Id, IsoCode, ConversionRate 
                    FROM CurrencyType 
                    WHERE IsoCode NOT IN :existingCurrencyCodes
                ];
				System.debug('Filtered currencyTypes (excluding already existing): ' + currencyTypes);

                for(CurrencyType ct : currencyTypes){
                    PricebookEntry newPE = new PricebookEntry();
                    newPE.Product2Id = existingPriceBookEntry[0].Product2Id;
                    newPE.Pricebook2Id = existingPriceBookEntry[0].Pricebook2Id;
                    newPE.IsActive = true;
                    newPE.UnitPrice = existingPriceBookEntry[0].UnitPrice * ct.ConversionRate;
                    newPE.CurrencyIsoCode = ct.IsoCode;

                    if (existingPriceBookEntry[0].MD_Approval_Threshold__c != null) {
                        newPE.MD_Approval_Threshold__c = existingPriceBookEntry[0].MD_Approval_Threshold__c * ct.ConversionRate;
                    }
                    if (existingPriceBookEntry[0].Sales_Head_Approval_Threshold__c != null) {
                        newPE.Sales_Head_Approval_Threshold__c = existingPriceBookEntry[0].Sales_Head_Approval_Threshold__c * ct.ConversionRate;
                    }
                    if (existingPriceBookEntry[0].Division_Head_Approval_Thr__c != null) {
                        newPE.Division_Head_Approval_Thr__c = existingPriceBookEntry[0].Division_Head_Approval_Thr__c * ct.ConversionRate;
                    }
                    if (existingPriceBookEntry[0].Regional_Head_Approval_Threshold__c != null) {
                        newPE.Regional_Head_Approval_Threshold__c = existingPriceBookEntry[0].Regional_Head_Approval_Threshold__c * ct.ConversionRate;
                    }

                    newlyInsertedPriceBooks.add(newPE);
                }

                if (!newlyInsertedPriceBooks.isEmpty()) {
					System.debug('newlyInsertedPriceBooks==>'+newlyInsertedPriceBooks);
                    insert newlyInsertedPriceBooks;
                }
				System.debug('out==>'+out);
                

            } else {
                out.message = 'Invalid Product Id';
                return out;
            }
			return out;

        } catch (Exception e) {
            out.message = 'Error: ' + e.getMessage();
          return out;
        }
    }

	@AuraEnabled
	public static List<PricebookEntry> getData(String productId){
		try{
			System.debug('productId==>'+productId);
			List<PricebookEntry> existingPriceBookEntry;
            Boolean isSAdminOrMD=CreatePriceBookEntrys.isAdminOrMD();
			if(productId != null){
                if(isSAdminOrMD==true){
                    existingPriceBookEntry = [select Id,Product2Id,Pricebook2Id,IsActive,UnitPrice,MD_Approval_Threshold__c,Sales_Head_Approval_Threshold__c,Division_Head_Approval_Thr__c,Regional_Head_Approval_Threshold__c,CurrencyIsoCode,Pricebook2.Name from PricebookEntry Where Product2Id =: productId];
                    return existingPriceBookEntry;
                }
                else{
                  existingPriceBookEntry = [select Id,Product2Id,Pricebook2Id,IsActive,UnitPrice,MD_Approval_Threshold__c,Sales_Head_Approval_Threshold__c,Division_Head_Approval_Thr__c,Regional_Head_Approval_Threshold__c,CurrencyIsoCode,Pricebook2.Name from PricebookEntry Where Product2Id =: productId AND Pricebook2.Name='Standard Price Book'];
                  return existingPriceBookEntry;  
                }
			}
			return existingPriceBookEntry;
		}catch(Exception e) {
            System.debug('Error: ' + e.getMessage());
            throw new AuraHandledException('Error: ' + e.getMessage());
        }

	}

    @AuraEnabled
    public static Boolean isAdminOrMD(){
       try{
        String userProfileName = [SELECT Id, Name, ProfileId, Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;        
        if(userProfileName=='Managing Director' || userProfileName=='System Administrator'|| userProfileName=='MuleSoft'){
            return true;
        }
            return false;
       }
       catch(Exception e){
        System.debug('Error: ' + e.getMessage());
        return false;
       }
    }

}