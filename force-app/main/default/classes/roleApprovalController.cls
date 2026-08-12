/**
* @File Name : roleApprovalController.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : May 15, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | May 15, 2025 |   | Initial Version
**/

public class roleApprovalController {

	
    public class InputWrapper {
        @InvocableVariable(label='Owner Role' required=true)
        public Id ownerRoleId;

        @InvocableVariable(label='Role Name' required=true)
        public String roleName;
    }


	 @InvocableMethod(label='get next Approver')
    public static List<OutputWrapper> submitRateCard1(List<InputWrapper> inputs) {
        List<OutputWrapper> outputList = new List<OutputWrapper>();

        for (InputWrapper input : inputs) {
            OutputWrapper result = new OutputWrapper();
            result.nextApproverId = RateCardApprovalHandler.getBusinessHeadApproverId(input.ownerRoleId, input.roleName);
            outputList.add(result);
        }

        return outputList;
    }

	public class OutputWrapper {
		@InvocableVariable(label='Next Approver Id')
		public Id nextApproverId;
	}


    


	
}