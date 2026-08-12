({
    doInit : function(component, event, helper) {
        let pageRef = component.get("v.pageReference");
        let recordId = pageRef.state.c__recordId;
        component.set("v.recordId", recordId);
    }
})