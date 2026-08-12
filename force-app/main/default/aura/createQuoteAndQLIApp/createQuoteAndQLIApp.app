<aura:application extends="ltng:outApp" implements="ltng:allowGuestAccess" access="GLOBAL">
    <aura:attribute name="recordId" type="String"/> 
    <aura:handler name="init" value="{!this}" action="{!c.myAction}"/>
    <c:createQuoteLineItem></c:createQuoteLineItem>
</aura:application>