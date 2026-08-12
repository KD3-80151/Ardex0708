/**
* @File Name : sendEmailToApprovalPersons.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 10, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 10, 2025 |   | Initial Version
**/

public class sendEmailToApprovalPersons {


    public class Input {
        @InvocableVariable(required=true)
        public Id accountId;

        @InvocableVariable(required=true)
        public Id userId;
    }


    @InvocableMethod(label='Assign Account Owner' description='Assigns the Account owner to the provided User Id')
    public static void assignOwner(List<Input> inputList) {
        

        for (Input inp : inputList) {
          
            try {
				AccountApprovalHandler.sendApprovalEmail(inp.accountId,inp.userId,'Channel_Partner_Approval2');
            } catch (Exception e) {
                
            }
           
        }

        
    }
	
}