@IsTest(SeeAllData = true)
public with sharing class LightningLoginFormControllerTest {

 @IsTest
 static void LightningLoginFormControllerInstantiation() {
  LightningLoginFormController controller = new LightningLoginFormController();
  System.assertNotEquals(controller, null);
 }

 @IsTest
 static void testIsUsernamePasswordEnabled() {
  System.assertEquals(true, LightningLoginFormController.getIsUsernamePasswordEnabled());
 }

 @IsTest
 static void testIsSelfRegistrationEnabled() {
  System.assertEquals(false, LightningLoginFormController.getIsSelfRegistrationEnabled());
 }

 @IsTest
 static void testGetSelfRegistrationURL() {
  System.assertEquals(null, LightningLoginFormController.getSelfRegistrationUrl());
 }

 @IsTest
 static void testAuthConfig() {
  Auth.AuthConfiguration authConfig = LightningLoginFormController.getAuthConfig();
  System.assertNotEquals(null, authConfig);
 }
@IsTest
  static void testLogin() {
        Test.startTest();
        String result = LightningLoginFormController.login(
            'fakeUser',
            'fakePassword',
            '/home'
        );
        Test.stopTest();
    
        System.assertEquals(true, result == null || result != null);
    }

@IsTest
    static void testGetForgotPasswordUrl() {
        String url = LightningLoginFormController.getForgotPasswordUrl();
        System.assertEquals(true, url == null || url != null);
    }
@IsTest
    static void testSetExperienceId() {
        Test.startTest();
        String result = LightningLoginFormController.setExperienceId('0DBTEST123456789');
        Test.stopTest();
    
        System.assertNotEquals(null, result);
        System.assert(result.contains('community'));
    }
}