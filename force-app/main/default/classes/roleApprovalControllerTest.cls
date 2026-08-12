@isTest
public class roleApprovalControllerTest {

    @isTest
    static void testSubmitRateCard1() {
        roleApprovalController.InputWrapper input = new roleApprovalController.InputWrapper();
        input.ownerRoleId = UserInfo.getUserId();
        input.roleName = 'Sales Manager';

        List<roleApprovalController.InputWrapper> inputList = new List<roleApprovalController.InputWrapper>{ input };

        Test.startTest();
        List<roleApprovalController.OutputWrapper> results = roleApprovalController.submitRateCard1(inputList);
        Test.stopTest();
    }
}